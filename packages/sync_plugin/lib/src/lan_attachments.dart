part of 'lan_sync_service.dart';

Set<SyncSection> _decodeSections(Object? value) {
  if (value is! List || value.length > SyncSection.values.length) {
    throw const FormatException('Invalid sync categories.');
  }
  return value.map((name) => SyncSection.values.byName(name as String)).toSet();
}

class _AttachmentTransfer {
  _AttachmentTransfer(this.store);

  static const maxEntries = 10000;
  final SyncAttachmentStore store;
  Future<Map<String, SyncAttachment>>? _manifest;
  String? _readKey;
  Uint8List? _readBytes;
  SyncAttachment? _upload;
  BytesBuilder? _uploaded;
  bool _writing = false;

  Future<Map<String, SyncAttachment>> manifest() => _manifest ??= () async {
    final entries = await store.list();
    if (entries.length > maxEntries) {
      throw const FormatException('Too many Canvas attachments.');
    }
    return {for (final entry in entries) entry.key: entry};
  }();

  Future<Uint8List> chunk(String key, int offset) async {
    final entry = (await manifest())[key];
    if (entry == null || !_validOffset(entry, offset)) {
      throw const FormatException('Invalid attachment request.');
    }
    final bytes = _readKey == key ? _readBytes! : await store.read(entry);
    if (_readKey != key && !entry.matches(bytes)) {
      throw const FormatException('Attachment changed during sync.');
    }
    final end = min(offset + SyncAttachment.chunkBytes, bytes.length);
    _readKey = end == bytes.length ? null : key;
    _readBytes = _readKey == null ? null : bytes;
    return Uint8List.sublistView(bytes, offset, end);
  }

  static bool _validOffset(SyncAttachment entry, int offset) =>
      offset >= 0 && (offset < entry.size || (offset == 0 && entry.size == 0));

  Future<void> receive(
    SyncAttachment entry,
    int offset,
    Uint8List bytes,
  ) async {
    if (_writing ||
        !_validOffset(entry, offset) ||
        bytes.length != min(SyncAttachment.chunkBytes, entry.size - offset) ||
        (_upload != null &&
            (_upload!.key != entry.key || _upload!.size != entry.size)) ||
        offset != (_uploaded?.length ?? 0)) {
      throw const FormatException('Invalid attachment chunk.');
    }
    _upload = entry;
    final buffer = _uploaded ??= BytesBuilder(copy: false);
    buffer.add(bytes);
    if (buffer.length == entry.size) {
      _writing = true;
      try {
        final content = buffer.takeBytes();
        if (!entry.matches(content)) {
          throw const FormatException('Attachment checksum mismatch.');
        }
        await store.save(entry, content);
      } finally {
        _upload = null;
        _uploaded = null;
        _writing = false;
      }
    }
  }
}

Uint8List _decodeAttachmentChunk(Object? value) {
  if (value is! String ||
      value.length > ((SyncAttachment.chunkBytes + 2) ~/ 3) * 4) {
    throw const FormatException('Invalid attachment chunk.');
  }
  return base64Decode(value);
}

Future<({int total, Future<void> Function(Future<void> Function(int)) send})>
_planAttachments(_RemoteStore remote, _AttachmentTransfer local) async {
  final ours = await local.manifest();
  final raw = (await remote._call('/v1/attachments', {}))['entries'] as List;
  if (raw.length > _AttachmentTransfer.maxEntries) {
    throw const FormatException('Too many Canvas attachments.');
  }
  final theirs = raw.map(
    (json) => SyncAttachment.fromJson(json as Map<String, dynamic>),
  );
  final theirEntries = {for (final entry in theirs) entry.key: entry};
  final uploads = ours.values
      .where((entry) => !theirEntries.containsKey(entry.key))
      .toList();
  final downloads = theirEntries.values
      .where((entry) => !ours.containsKey(entry.key))
      .toList();
  return (
    total: uploads.length + downloads.length,
    send: (onProgress) =>
        _exchangeAttachments(remote, local, uploads, downloads, onProgress),
  );
}

Future<void> _exchangeAttachments(
  _RemoteStore remote,
  _AttachmentTransfer local,
  List<SyncAttachment> uploads,
  List<SyncAttachment> downloads,
  Future<void> Function(int) onProgress,
) async {
  var done = 0;
  for (final entry in uploads) {
    var offset = 0;
    do {
      final bytes = await local.chunk(entry.key, offset);
      await remote._call('/v1/attachments/push', {
        'entry': entry.toJson(),
        'offset': offset,
        'bytes': base64Encode(bytes),
      });
      offset += bytes.length;
    } while (offset < entry.size);
    await onProgress(++done);
  }
  for (final entry in downloads) {
    var offset = 0;
    do {
      final response = await remote._call('/v1/attachments/pull', {
        'key': entry.key,
        'offset': offset,
      });
      final bytes = _decodeAttachmentChunk(response['bytes']);
      remote.outgoing?.check();
      await local.receive(entry, offset, bytes);
      offset += bytes.length;
    } while (offset < entry.size);
    await onProgress(++done);
  }
}
