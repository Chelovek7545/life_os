import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:csv/csv.dart' as csv;
import 'package:excel_community/excel_community.dart' as excel;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:notes_api/notes_api.dart';

Map<String, List<List<String>>> decodeCanvasWorkbook(Uint8List bytes) {
  final workbook = excel.Excel.decodeBytes(bytes);
  return {
    for (final entry in workbook.tables.entries)
      entry.key: [
        for (final row in entry.value.rows)
          [for (final cell in row) cell?.displayText ?? ''],
      ],
  };
}

Map<String, List<List<String>>> decodeCanvasCsv(Uint8List bytes) {
  String text;
  if (bytes.length >= 2 &&
      ((bytes[0] == 255 && bytes[1] == 254) ||
          (bytes[0] == 254 && bytes[1] == 255))) {
    if (bytes.length.isOdd) throw const FormatException('Invalid UTF-16 CSV');
    final littleEndian = bytes[0] == 255;
    text = String.fromCharCodes([
      for (var index = 2; index < bytes.length; index += 2)
        littleEndian
            ? bytes[index] | bytes[index + 1] << 8
            : bytes[index] << 8 | bytes[index + 1],
    ]);
  } else {
    text = utf8.decode(bytes);
  }
  text = text.replaceFirst(RegExp('^\uFEFF'), '');
  var codec = csv.Csv();
  final directive = RegExp(r'^sep=(.)\r?\n').firstMatch(text);
  if (directive != null) {
    codec = csv.Csv(fieldDelimiter: directive.group(1)!, autoDetect: false);
    text = text.substring(directive.end);
  }
  return {
    'CSV': [
      for (final row in codec.decode(text))
        [for (final value in row) value?.toString() ?? ''],
    ],
  };
}

Future<bool> canPreviewCanvasAttachment(String name, Uint8List bytes) async {
  try {
    final kind = canvasAttachmentKind(name);
    if (kind == null) return false;
    if (kind == CanvasAttachmentKind.image) {
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final frame = await codec.getNextFrame();
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
    } else {
      await compute(
        name.toLowerCase().endsWith('.csv')
            ? decodeCanvasCsv
            : decodeCanvasWorkbook,
        bytes,
      );
    }
    return true;
  } catch (_) {
    return false;
  }
}

String _columnLabel(int index) {
  var value = index + 1;
  var result = '';
  while (value > 0) {
    result = String.fromCharCode(65 + (value - 1) % 26) + result;
    value = (value - 1) ~/ 26;
  }
  return result;
}

class _SheetData {
  _SheetData(List<List<String>> values)
    : rows = List.unmodifiable(
        values.map((row) => List<String>.unmodifiable(row)),
      ),
      columns = List.unmodifiable(
        List.generate(
          values.fold<int>(1, (width, row) => math.max(width, row.length)),
          _columnLabel,
        ),
      );
  final List<List<String>> rows;
  final List<String> columns;
}

class _WorkbookData {
  _WorkbookData(Map<String, List<List<String>>> values)
    : sheets = Map.unmodifiable(
        values.map((name, rows) => MapEntry(name, _SheetData(rows))),
      ) {
    estimatedBytes = sheets.entries.fold<int>(
      0,
      (total, entry) =>
          total +
          64 +
          entry.key.length * 2 +
          entry.value.columns.length * 40 +
          entry.value.rows.fold<int>(
            0,
            (size, row) =>
                size +
                32 +
                row.fold<int>(0, (size, value) => size + 40 + value.length * 2),
          ),
    );
  }
  final Map<String, _SheetData> sheets;
  late final int estimatedBytes;
}

_WorkbookData _decodeWorkbookData(Uint8List bytes) =>
    _WorkbookData(decodeCanvasWorkbook(bytes));
_WorkbookData _decodeCsvData(Uint8List bytes) =>
    _WorkbookData(decodeCanvasCsv(bytes));

Future<Object?> _readAttachmentData(
  String path,
  Future<Uint8List> Function(String) read,
) async {
  final kind = canvasAttachmentKind(path);
  if (kind == null) return null;
  final bytes = await read(path);
  if (kind == CanvasAttachmentKind.spreadsheet) {
    return compute(
      path.toLowerCase().endsWith('.csv')
          ? _decodeCsvData
          : _decodeWorkbookData,
      bytes,
    );
  }
  return bytes;
}

typedef _AttachmentCacheKey = ({
  String path,
  Future<Uint8List> Function(String) read,
  DateTime? modifiedAt,
});

class CanvasAttachmentCache {
  CanvasAttachmentCache({
    this.maxBytes = 32 * 1024 * 1024,
    this.maxEntries = 24,
  }) : assert(maxBytes > 0),
       assert(maxEntries > 0);
  final int maxBytes;
  final int maxEntries;
  final _entries = <_AttachmentCacheKey, ({Object content, int bytes})>{};
  final _pending = <_AttachmentCacheKey, Future<Object?>>{};
  var _bytes = 0;
  var _generation = 0;
  var _disposed = false;
  int get generation => _generation;

  Future<Object?> load(
    String path,
    Future<Uint8List> Function(String) read, {
    DateTime? modifiedAt,
  }) {
    if (_disposed) throw StateError('Attachment cache is closed');
    final key = (path: path, read: read, modifiedAt: modifiedAt);
    final cached = _entries.remove(key);
    if (cached != null) {
      _entries[key] = cached;
      return Future.value(cached.content);
    }
    if (_pending[key] case final pending?) return pending;
    final operation = _readAttachmentData(path, read);
    _pending[key] = operation;
    operation.then(
      (content) {
        if (!identical(_pending[key], operation)) return;
        _pending.remove(key);
        if (_disposed || content == null) return;
        final bytes = content is Uint8List
            ? content.length
            : (content as _WorkbookData).estimatedBytes;
        if (bytes > maxBytes) return;
        while (_entries.isNotEmpty &&
            (_entries.length >= maxEntries || _bytes + bytes > maxBytes)) {
          _bytes -= _entries.remove(_entries.keys.first)!.bytes;
        }
        _entries[key] = (content: content, bytes: bytes);
        _bytes += bytes;
      },
      onError: (Object _, StackTrace _) {
        if (identical(_pending[key], operation)) _pending.remove(key);
      },
    );
    return operation;
  }

  void invalidate(String path) {
    _generation++;
    for (final key in _entries.keys.where((key) => key.path == path).toList()) {
      _bytes -= _entries.remove(key)!.bytes;
    }
    _pending.removeWhere((key, _) => key.path == path);
  }

  void clear() {
    _generation++;
    _entries.clear();
    _pending.clear();
    _bytes = 0;
  }

  void dispose() {
    clear();
    _disposed = true;
  }
}

class InvalidCanvasData extends StatelessWidget {
  const InvalidCanvasData({super.key, this.onRetry, this.path});
  final VoidCallback? onRetry;
  final String? path;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 240,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.insert_drive_file_outlined,
                size: 28,
                color: AppColors.onSurfaceVariant,
              ),
              const SizedBox(height: 8),
              Text(
                context.l10n.invalidCanvasData,
                textAlign: TextAlign.center,
                style: AppTypography.bodySm,
              ),
              if (path != null) ...[
                const SizedBox(height: 8),
                Text(
                  path!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
              if (onRetry != null)
                TextButton(
                  onPressed: onRetry,
                  child: Text(context.l10n.refreshNotes),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class CanvasAttachmentPreview extends StatefulWidget {
  const CanvasAttachmentPreview({
    super.key,
    required this.path,
    required this.read,
    this.interactive = false,
    this.linked = false,
    this.scrollableTable = false,
    this.cache,
    this.modifiedAt,
    this.changes,
  });

  final String path;
  final Future<Uint8List> Function(String) read;
  final bool interactive;
  final bool linked;
  final bool scrollableTable;
  final CanvasAttachmentCache? cache;
  final DateTime? modifiedAt;
  final Stream<void>? changes;

  @override
  State<CanvasAttachmentPreview> createState() =>
      _CanvasAttachmentPreviewState();
}

class _CanvasAttachmentPreviewState extends State<CanvasAttachmentPreview> {
  late Future<Object?> _content = _load();
  int? _cacheGeneration;
  StreamSubscription<void>? _changes;

  @override
  void initState() {
    super.initState();
    _watchChanges();
  }

  void _watchChanges() {
    _changes = widget.changes?.listen((_) {
      final current = _content;
      unawaited(
        current.then<void>(
          (_) {},
          onError: (Object _, StackTrace _) {
            if (mounted && identical(current, _content)) {
              setState(() => _content = _load());
            }
          },
        ),
      );
    });
  }

  @override
  void dispose() {
    unawaited(_changes?.cancel());
    super.dispose();
  }

  Future<Object?> _load() async {
    _cacheGeneration = widget.cache?.generation;
    final kind = canvasAttachmentKind(widget.path);
    if (widget.linked || kind == null) {
      return null;
    }
    return widget.cache?.load(
          widget.path,
          widget.read,
          modifiedAt: widget.modifiedAt,
        ) ??
        _readAttachmentData(widget.path, widget.read);
  }

  @override
  void didUpdateWidget(CanvasAttachmentPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.changes != widget.changes) {
      unawaited(_changes?.cancel());
      _watchChanges();
    }
    if (oldWidget.path != widget.path ||
        oldWidget.linked != widget.linked ||
        oldWidget.read != widget.read ||
        oldWidget.cache != widget.cache ||
        oldWidget.modifiedAt != widget.modifiedAt ||
        _cacheGeneration != widget.cache?.generation) {
      _content = _load();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Object?>(
    future: _content,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(
          child: SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      }
      final content = snapshot.data;
      if (snapshot.hasError || content == null) {
        return InvalidCanvasData(
          path: widget.linked ? widget.path : null,
          onRetry: widget.interactive && !widget.linked
              ? () => setState(() {
                  widget.cache?.invalidate(widget.path);
                  _content = _load();
                })
              : null,
        );
      }
      if (content is Uint8List) {
        final picture = Image.memory(
          content,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => const InvalidCanvasData(),
        );
        return widget.interactive ? InteractiveViewer(child: picture) : picture;
      }
      return _WorkbookPreview(
        workbook: content as _WorkbookData,
        interactive: widget.interactive || widget.scrollableTable,
        canvasGestures: widget.scrollableTable && !widget.interactive,
      );
    },
  );
}

class _WorkbookPreview extends StatefulWidget {
  const _WorkbookPreview({
    required this.workbook,
    required this.interactive,
    required this.canvasGestures,
  });
  final _WorkbookData workbook;
  final bool interactive;
  final bool canvasGestures;

  @override
  State<_WorkbookPreview> createState() => _WorkbookPreviewState();
}

class _WorkbookPreviewState extends State<_WorkbookPreview> {
  String? _selected;
  final _vertical = ScrollController();
  final _horizontal = ScrollController();

  @override
  void dispose() {
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  void _selectSheet(String sheet) {
    setState(() => _selected = sheet);
    if (_vertical.hasClients) _vertical.jumpTo(0);
    if (_horizontal.hasClients) _horizontal.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final sheets = widget.workbook.sheets;
    if (sheets.isEmpty) {
      return Center(child: Text(context.l10n.emptySpreadsheet));
    }
    final name = sheets.containsKey(_selected) ? _selected! : sheets.keys.first;
    final sheet = sheets[name]!;
    final rows = sheet.rows;
    final columns = sheet.columns.length;
    final shownColumns = widget.interactive ? columns : math.min(columns, 5);
    final shownRows = widget.interactive
        ? rows.length
        : math.min(rows.length, 7);
    const rowHeight = 30.0;
    Widget cell(String value, {bool header = false, double width = 112}) =>
        Container(
          width: width,
          height: rowHeight,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: header
                ? AppColors.surfaceContainerHigh
                : AppColors.surfaceContainerLow,
            border: Border(
              right: BorderSide(color: AppColors.borderGlass),
              bottom: BorderSide(color: AppColors.borderGlass),
            ),
          ),
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: header ? FontWeight.w600 : FontWeight.w400,
              color: header ? AppColors.onSurfaceVariant : AppColors.onSurface,
            ),
          ),
        );

    final table = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 34,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final sheet in sheets.keys)
                  TextButton(
                    onPressed: widget.interactive
                        ? () => _selectSheet(sheet)
                        : null,
                    style: TextButton.styleFrom(
                      foregroundColor: sheet == name
                          ? AppColors.primary
                          : AppColors.onSurfaceVariant,
                      disabledForegroundColor: sheet == name
                          ? AppColors.primary
                          : AppColors.onSurfaceVariant,
                    ),
                    child: Text(
                      sheet,
                      style: AppTypography.bodySm.copyWith(fontSize: 11),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Scrollbar(
            controller: _horizontal,
            thumbVisibility: widget.interactive,
            interactive: widget.interactive,
            scrollbarOrientation: ScrollbarOrientation.bottom,
            notificationPredicate: (notification) =>
                notification.metrics.axis == Axis.horizontal,
            child: SingleChildScrollView(
              controller: _horizontal,
              primary: false,
              scrollDirection: Axis.horizontal,
              physics: widget.interactive
                  ? null
                  : const NeverScrollableScrollPhysics(),
              child: SizedBox(
                width: 40 + shownColumns * 112,
                child: Column(
                  children: [
                    Row(
                      children: [
                        cell('', header: true, width: 40),
                        for (var col = 0; col < shownColumns; col++)
                          cell(sheet.columns[col], header: true),
                      ],
                    ),
                    Expanded(
                      child: Scrollbar(
                        controller: _vertical,
                        thumbVisibility: widget.interactive,
                        interactive: widget.interactive,
                        notificationPredicate: (notification) =>
                            notification.metrics.axis == Axis.vertical,
                        child: ListView.builder(
                          controller: _vertical,
                          primary: false,
                          padding: EdgeInsets.zero,
                          itemExtent: rowHeight,
                          physics: widget.interactive
                              ? null
                              : const NeverScrollableScrollPhysics(),
                          itemCount: shownRows,
                          itemBuilder: (_, index) => Row(
                            children: [
                              cell('${index + 1}', header: true, width: 40),
                              for (var col = 0; col < shownColumns; col++)
                                cell(
                                  col < rows[index].length
                                      ? rows[index][col]
                                      : '',
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
    final behavior = ScrollConfiguration.of(context);
    return ScrollConfiguration(
      behavior: behavior.copyWith(
        scrollbars: false,
        dragDevices: widget.canvasGestures
            ? behavior.dragDevices.difference({PointerDeviceKind.trackpad})
            : null,
      ),
      child: table,
    );
  }
}

Future<void> showCanvasAttachment(
  BuildContext context, {
  required String name,
  required String path,
  required Future<Uint8List> Function(String) read,
  bool linked = false,
  CanvasAttachmentCache? cache,
  DateTime? modifiedAt,
}) => showDialog<void>(
  context: context,
  builder: (context) => Dialog(
    backgroundColor: AppColors.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
      side: BorderSide(color: AppColors.borderGlass),
    ),
    child: SizedBox(
      width: 1000,
      height: MediaQuery.sizeOf(context).height * .85,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.close,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: CanvasAttachmentPreview(
              path: path,
              read: read,
              interactive: true,
              linked: linked,
              cache: cache,
              modifiedAt: modifiedAt,
            ),
          ),
        ],
      ),
    ),
  ),
);
