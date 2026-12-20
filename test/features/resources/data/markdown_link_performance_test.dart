import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;

class _CountingFiles extends LocalVaultFiles {
  final reads = <String, int>{};
  var listings = 0;
  final listedPaths = <String>[];
  var activeReads = 0;
  var maxActiveReads = 0;
  @override
  Future<String?> read(String path) async {
    reads.update(
      p.normalize(path).toLowerCase(),
      (value) => value + 1,
      ifAbsent: () => 1,
    );
    activeReads++;
    if (activeReads > maxActiveReads) maxActiveReads = activeReads;
    try {
      return await super.read(path);
    } finally {
      activeReads--;
    }
  }

  @override
  Future<List<VaultEntry>> list(String path) {
    listings++;
    listedPaths.add(path);
    return super.list(path);
  }

  void reset() {
    reads.clear();
    listings = 0;
    listedPaths.clear();
    maxActiveReads = 0;
  }
}

class _BlockingLibraryFiles extends _CountingFiles {
  _BlockingLibraryFiles(this.blockedPath);
  final String blockedPath;
  var entered = Completer<void>();
  var release = Completer<void>();
  bool armed = true;
  void Function()? onExternalReplace;
  void blockAgain() {
    entered = Completer<void>();
    release = Completer<void>();
    armed = true;
  }

  @override
  Future<String?> read(String path) async {
    if (armed && p.equals(path, blockedPath)) {
      armed = false;
      entered.complete();
      await release.future;
    }
    return super.read(path);
  }

  @override
  Future<bool> replace(
    String path,
    String content, {
    required String? expected,
  }) async {
    final result = await super.replace(path, content, expected: expected);
    if (result && p.equals(path, blockedPath)) {
      final callback = onExternalReplace;
      onExternalReplace = null;
      callback?.call();
    }
    return result;
  }
}

void main() {
  late Directory root;
  late ObsidianVault vault;
  late _CountingFiles files;
  final watchers = <String, StreamController<FileSystemEvent>>{};
  late String notes;
  String note(String name) => p.join(notes, '$name.md');
  Future<void> modify(String path, String content) async {
    await File(path).writeAsString(content);
    watchers[p.dirname(path)]!.add(FileSystemModifyEvent(path, false, true));
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('pulse_link_performance_');
    notes = p.join(root.path, 'Pulse', 'Notes');
    await Directory(notes).create(recursive: true);
    await Future.wait([
      for (var index = 0; index < 250; index++)
        File(note('Unrelated-$index')).writeAsString('# Unrelated note $index'),
      File(note('Reference')).writeAsString('[Image](../Attachments/old.png)'),
    ]);
    files = _CountingFiles();
    vault = ObsidianVault(
      files: files,
      watchDirectory: (directory) => watchers
          .putIfAbsent(
            directory.path,
            () => StreamController<FileSystemEvent>.broadcast(sync: true),
          )
          .stream,
    );
    await vault.openVault(root.path);
    files.reset();
  });
  tearDown(() async {
    await vault.dispose();
    for (final watcher in watchers.values) {
      await watcher.close();
    }
    watchers.clear();
    await root.delete(recursive: true);
  });

  test(
    'background library loading permits edits, creates and moves and merges the current managed state',
    () async {
      final external = await Directory(p.join(root.path, 'Knowledge')).create();
      final outside = File(p.join(external.path, 'Outside.md'));
      await outside.writeAsString('[Source](../Pulse/Notes/Reference.md)');
      final destination = await Directory(p.join(notes, 'Moved')).create();
      await vault.dispose();
      final blocking = _BlockingLibraryFiles(outside.path);
      vault = ObsidianVault(
        files: blocking,
        watchDirectory: (_) => const Stream.empty(),
      );
      await vault.openVault(root.path, scanLibrary: false);
      final loading = vault.loadObsidianLibrary();
      expect(identical(loading, vault.loadObsidianLibrary()), isTrue);
      try {
        await blocking.entered.future.timeout(const Duration(seconds: 5));
        await vault
            .writeContent(note('Unrelated-0'), 'Edited while loading')
            .timeout(const Duration(seconds: 5));
        final created = await vault
            .createNote('Created while loading', '[Source](Reference.md)')
            .timeout(const Duration(seconds: 5));
        final moved = await vault
            .moveMarkdownNote(note('Reference'), destination.path)
            .timeout(const Duration(seconds: 5));
        final renamed = await vault
            .renameMarkdownNote(note('Unrelated-0'), 'Renamed')
            .timeout(const Duration(seconds: 5));
        expect(
          await vault.readContent(moved),
          '[Image](../../Attachments/old.png)',
        );
        expect(await vault.readContent(renamed), 'Edited while loading');
        expect(
          await vault.readContent(created.absolutePath),
          '[Source](Moved/Reference.md)',
        );
        expect(vault.state.isLoading, isTrue);
        expect(vault.graphMarkdownState.isLoading, isFalse);
        expect(await File(note('Reference')).exists(), isFalse);
        blocking.release.complete();
        await loading.timeout(const Duration(seconds: 10));
        expect(vault.state.isLoading, isFalse);
        expect(
          vault.state.notes.any((n) => p.equals(n.absolutePath, moved)),
          isTrue,
        );
        expect(
          vault.state.notes.any(
            (n) =>
                p.equals(n.absolutePath, renamed) &&
                n.content == 'Edited while loading',
          ),
          isTrue,
        );
        expect(
          vault.state.notes.any(
            (n) => p.equals(n.absolutePath, created.absolutePath),
          ),
          isTrue,
        );
        expect(
          await outside.readAsString(),
          '[Source](../Pulse/Notes/Moved/Reference.md)',
        );
        blocking.blockAgain();
        await vault.refresh().timeout(const Duration(seconds: 5));
        final refreshing = vault.loadObsidianLibrary();
        try {
          await blocking.entered.future.timeout(const Duration(seconds: 5));
          expect(
            vault.state.notes.any((note) => note.title == 'Outside'),
            isTrue,
          );
          await vault
              .writeContent(renamed, 'Edited during refresh')
              .timeout(const Duration(seconds: 5));
          expect(await vault.readContent(renamed), 'Edited during refresh');
        } finally {
          if (!blocking.release.isCompleted) blocking.release.complete();
          await refreshing.timeout(const Duration(seconds: 10));
        }
        expect(await vault.readContent(renamed), 'Edited during refresh');
      } finally {
        if (!blocking.release.isCompleted) blocking.release.complete();
        await loading;
      }
    },
  );

  test(
    'changing the vault cancels an in-flight catalog without blocking or publishing stale data',
    () async {
      final external = await Directory(p.join(root.path, 'Knowledge')).create();
      final outside = File(p.join(external.path, 'Outside.md'));
      await outside.writeAsString('Old vault');
      final next = await Directory(
        p.join(root.path, 'NextVault', 'Pulse', 'Notes'),
      ).create(recursive: true);
      await File(p.join(next.path, 'New.md')).writeAsString('New vault');
      await vault.dispose();
      final blocking = _BlockingLibraryFiles(outside.path);
      vault = ObsidianVault(
        files: blocking,
        watchDirectory: (_) => const Stream.empty(),
      );
      await vault.openVault(root.path, scanLibrary: false);
      final loading = vault.loadObsidianLibrary();
      try {
        await blocking.entered.future.timeout(const Duration(seconds: 5));
        final nextRoot = p.dirname(p.dirname(next.path));
        await vault
            .openVault(nextRoot, scanLibrary: false)
            .timeout(const Duration(seconds: 5));
        blocking.release.complete();
        await loading.timeout(const Duration(seconds: 5));
        expect(vault.state.vaultPath, nextRoot);
        expect(vault.state.notes.single.title, 'New');
        expect(vault.state.isLoading, isFalse);
      } finally {
        if (!blocking.release.isCompleted) blocking.release.complete();
        await loading;
      }
    },
  );

  test(
    'a move queued during backlink replay is preserved by journal checkpointing',
    () async {
      final external = await Directory(p.join(root.path, 'Knowledge')).create();
      final outside = File(p.join(external.path, 'Outside.md'));
      await outside.writeAsString('[Source](../Pulse/Notes/Reference.md)');
      final first = await Directory(p.join(notes, 'First')).create();
      final second = await Directory(p.join(notes, 'Second')).create();
      await vault.dispose();
      final blocking = _BlockingLibraryFiles(outside.path);
      vault = ObsidianVault(
        files: blocking,
        watchDirectory: (_) => const Stream.empty(),
      );
      await vault.openVault(root.path, scanLibrary: false);
      final loading = vault.loadObsidianLibrary();
      Future<String>? movingAgain;
      try {
        await blocking.entered.future.timeout(const Duration(seconds: 5));
        final moved = await vault.moveMarkdownNote(
          note('Reference'),
          first.path,
        );
        blocking.onExternalReplace = () {
          movingAgain = vault.moveMarkdownNote(moved, second.path);
        };
        blocking.release.complete();
        await loading.timeout(const Duration(seconds: 10));
        expect(movingAgain, isNotNull);
        final destination = await movingAgain!;
        expect(await File(destination).exists(), isTrue);
        expect(
          await outside.readAsString(),
          '[Source](../Pulse/Notes/Second/Reference.md)',
        );
      } finally {
        if (!blocking.release.isCompleted) blocking.release.complete();
        await loading;
      }
    },
  );

  test(
    'lazy Obsidian does not scan external folders and persists deferred backlinks across restart',
    () async {
      final external = await Directory(p.join(root.path, 'Knowledge')).create();
      final destination = await Directory(p.join(notes, 'Moved')).create();
      final outside = File(p.join(external.path, 'Outside.md'));
      await outside.writeAsString('[Source](../Pulse/Notes/Reference.md)');
      files.reset();
      await vault.openVault(root.path, scanLibrary: false);
      expect(files.reads[outside.path.toLowerCase()], isNull);
      expect(
        files.listedPaths.any((path) => p.equals(path, external.path)),
        isFalse,
      );
      expect(vault.state.notes.any((note) => note.title == 'Outside'), isFalse);
      await vault.refresh();
      expect(files.reads[outside.path.toLowerCase()], isNull);
      final moved = await vault.moveMarkdownNote(
        note('Reference'),
        destination.path,
      );
      expect(files.reads[outside.path.toLowerCase()], isNull);
      expect(
        await File(moved).readAsString(),
        '[Image](../../Attachments/old.png)',
      );
      expect(
        await outside.readAsString(),
        '[Source](../Pulse/Notes/Reference.md)',
      );
      await vault.dispose();
      vault = ObsidianVault(
        files: files,
        watchDirectory: (_) => const Stream.empty(),
      );
      await vault.openVault(root.path, scanLibrary: false);
      await vault.loadObsidianLibrary();
      expect(vault.state.notes.any((note) => note.title == 'Outside'), isTrue);
      expect(
        await outside.readAsString(),
        '[Source](../Pulse/Notes/Moved/Reference.md)',
      );
      expect(
        await File(moved).readAsString(),
        '[Image](../../Attachments/old.png)',
      );
      files.reset();
      await vault.loadObsidianLibrary();
      expect(files.reads, isEmpty);
      expect(files.listings, 0);
    },
  );

  test(
    'the first note move after opening the vault never cold-reads unrelated Obsidian notes',
    () async {
      final external = await Directory(p.join(root.path, 'Obsidian')).create();
      final destination = await Directory(p.join(notes, 'Moved')).create();
      final externalReference = File(p.join(external.path, 'Reference.md'));
      await Future.wait([
        for (var index = 0; index < 120; index++)
          File(
            p.join(external.path, 'Cold-$index.md'),
          ).writeAsString('# External $index'),
        externalReference.writeAsString('[Note](../Pulse/Notes/Reference.md)'),
      ]);
      files.reset();
      await vault.openVault(root.path);
      expect(files.maxActiveReads, inInclusiveRange(2, 8));
      expect(files.reads[p.join(external.path, 'Cold-0.md').toLowerCase()], 1);
      files.reset();
      final path = await vault
          .moveMarkdownNote(note('Reference'), destination.path)
          .timeout(const Duration(seconds: 5));
      expect(
        files.reads.keys.where((path) => p.basename(path).startsWith('cold-')),
        isEmpty,
      );
      expect(await File(note('Reference')).exists(), isFalse);
      expect(await File(path).exists(), isTrue);
      expect(
        await externalReference.readAsString(),
        '[Note](../Pulse/Notes/Moved/Reference.md)',
      );
      expect(
        await vault.readContent(note('Unrelated-0')),
        '# Unrelated note 0',
      );
    },
  );

  test(
    'moves read only referrers, including an external link added immediately before moving',
    () async {
      String image(String name) =>
          p.join(root.path, 'Pulse', 'Attachments', name);
      await vault.remapNoteReferences(image('old.png'), image('next.png'));
      expect(
        files.listings,
        0,
        reason:
            'Moving an attachment must not enumerate the entire vault again.',
      );
      expect(files.reads.keys, everyElement(endsWith('reference.md')));
      expect(
        await File(note('Reference')).readAsString(),
        '[Image](../Attachments/next.png)',
      );

      await modify(note('Unrelated-12'), '[External](../Attachments/next.png)');
      files.reset();
      await vault.remapNoteReferences(image('next.png'), image('final.png'));
      expect(files.listings, 0);
      expect(
        files.reads.keys,
        unorderedEquals([
          note('Reference').toLowerCase(),
          note('Unrelated-12').toLowerCase(),
        ]),
      );
      expect(
        await File(note('Reference')).readAsString(),
        '[Image](../Attachments/final.png)',
      );
      expect(
        await File(note('Unrelated-12')).readAsString(),
        '[External](../Attachments/final.png)',
      );
    },
  );

  test(
    'watcher refresh reads changed notes without scanning unrelated folders and preserves filename case',
    () async {
      final updated = vault.watch().firstWhere(
        (state) => state.notes.any(
          (n) =>
              p.equals(n.absolutePath, note('Unrelated-12')) &&
              n.content == 'External change',
        ),
      );
      await modify(note('Unrelated-12'), 'External change');
      final state = await updated.timeout(const Duration(seconds: 5));
      expect(
        state.notes
            .firstWhere((n) => p.equals(n.absolutePath, note('Unrelated-12')))
            .title,
        'Unrelated-12',
      );
      expect(files.listings, 0);
      expect(files.reads.keys, [note('Unrelated-12').toLowerCase()]);
    },
  );

  test(
    'source moves rebase outgoing paths without rereading 250 unrelated notes',
    () async {
      final folder = await vault.createNotesFolder(notes, 'Folder');
      files.reset();
      final path = await vault.moveMarkdownNote(note('Reference'), folder);
      expect(
        await File(path).readAsString(),
        '[Image](../../Attachments/old.png)',
      );
      expect(files.listings, 0);
      expect(files.reads.keys, everyElement(endsWith('reference.md')));
    },
  );
}
