import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:notes_api/notes_api.dart';

class ResourcesViewModel extends ChangeNotifier {
  ResourcesViewModel({
    required this._notes,
    this._vault,
    this.projectResources,
    bool autoInitialize = true,
  }) {
    if (autoInitialize) {
      try {
        initialize();
      } catch (_) {
        dispose();
        rethrow;
      }
    }
  }
  final NotesCatalog _notes;
  final VaultNotesApi? _vault;
  final ProjectResourcesApi? projectResources;
  LinksLibraryApi? get linksApi =>
      _vault is LinksLibraryApi ? _vault as LinksLibraryApi : null;
  final _properties = NotePropertiesIndex();
  bool _indexDirty = true;

  List<VaultNote> notesForProject(String id) {
    _ensureProperties();
    return _properties.forProject(id);
  }

  List<String> get noteTags {
    _ensureProperties();
    return {..._properties.tags, ...?linksApi?.linksState.tags}.toList()
      ..sort();
  }

  void _ensureProperties() {
    if (_indexDirty) {
      _properties.replace(graphMarkdownState.notes);
      _indexDirty = false;
    }
  }

  NoteProperties noteProperties(VaultNote note) => _properties.properties(note);

  StreamSubscription<VaultState>? _vaultSubscription;
  StreamSubscription<List<NoteDocument>>? _notesSubscription;
  StreamSubscription<void>? _attachmentsSubscription;
  List<CanvasAttachment> _attachments = const [];
  List<String> attachmentDirectories = const [];
  ResourceFolderManagementApi? get folderManagementApi =>
      _vault is ResourceFolderManagementApi
      ? _vault as ResourceFolderManagementApi
      : null;
  CanvasAttachmentMoveApi? get attachmentMoveApi =>
      _vault is CanvasAttachmentMoveApi
      ? _vault as CanvasAttachmentMoveApi
      : null;
  CanvasAttachmentDeleteApi? get attachmentDeleteApi =>
      _vault is CanvasAttachmentDeleteApi
      ? _vault as CanvasAttachmentDeleteApi
      : null;
  CanvasAttachmentTrashApi? get attachmentTrashApi =>
      _vault is CanvasAttachmentTrashApi
      ? _vault as CanvasAttachmentTrashApi
      : null;
  CanvasAttachmentFoldersApi? get attachmentFoldersApi =>
      _vault is CanvasAttachmentFoldersApi
      ? _vault as CanvasAttachmentFoldersApi
      : null;
  String? attachmentError;
  int _attachmentRefresh = 0;
  CanvasAttachmentsApi? get attachmentsApi {
    final vault = _vault;
    return vault is CanvasAttachmentsApi ? vault as CanvasAttachmentsApi : null;
  }

  List<CanvasAttachment> get attachments => _attachments;

  Future<void> refreshAttachments() {
    if (!_accepting) return Future.value();
    return _enqueue(_refreshAttachments);
  }

  Future<void> _refreshAttachments() async {
    final generation = ++_attachmentRefresh;
    try {
      final library = await attachmentFoldersApi?.readAttachmentLibrary();
      final result =
          library?.files ??
          await attachmentsApi?.listAttachments() ??
          <CanvasAttachment>[];
      if (_disposed || generation != _attachmentRefresh) return;
      _attachments = List.unmodifiable(result);
      attachmentDirectories = List.unmodifiable(
        library?.directories ?? <String>[],
      );
      attachmentError = null;
    } catch (error) {
      if (_disposed || generation != _attachmentRefresh) return;
      attachmentError = error.toString();
    }
    if (!_disposed) notifyListeners();
  }

  bool _started = false;
  bool _disposed = false;
  bool _accepting = true;
  String? _vaultError;
  String? _notesError;
  Future<void> _operations = Future.value();
  Future<void>? _closing;
  bool get hasVault => _vault != null;
  bool get isLoading => _vault?.state.isLoading ?? false;
  String? get error => _notesError ?? _vaultError ?? _vault?.state.error;
  String get vaultPath => _vault?.state.vaultPath ?? '';
  List<VaultNote> get vaultNotes =>
      List.unmodifiable(_vault?.state.notes ?? const []);
  List<NoteDocument> getAllNotes() => List.unmodifiable(_notes.notes);

  VaultState? get obsidianState {
    final vault = _vault;
    return vault is NotesLibrarySourcesApi
        ? (vault as NotesLibrarySourcesApi).obsidianState
        : vault?.state;
  }

  Future<void> loadObsidianLibrary() {
    final vault = _vault;
    return vault is ObsidianLibraryApi
        ? (vault as ObsidianLibraryApi).loadObsidianLibrary()
        : vault?.refresh() ?? Future.value();
  }

  VaultState get graphMarkdownState {
    final vault = _vault;
    return vault is NotesLibrarySourcesApi
        ? (vault as NotesLibrarySourcesApi).graphMarkdownState
        : VaultState();
  }

  List<NoteDocument> get markdownNotes {
    final files = <String, NoteDocument>{};
    for (final note in graphMarkdownState.notes) {
      files[note.absolutePath] = NoteDocument(
        id: note.absolutePath,
        text: note.content,
        source: NoteReference(sourceId: 'obsidian', path: note.absolutePath),
      );
    }
    return List.unmodifiable(files.values);
  }

  void initialize() {
    if (!_accepting) throw StateError('Resources module is closed.');
    if (_started) return;
    _started = true;
    _vaultSubscription = _vault?.watch().listen(
      (_) {
        if (_disposed) return;
        _vaultError = null;
        _indexDirty = true;
        unawaited(refreshAttachments());
        notifyListeners();
      },
      onError: (Object error) {
        if (_disposed) return;
        _vaultError = error.toString();
        notifyListeners();
      },
    );
    _notesSubscription = _notes.watchNotes().listen(
      (_) {
        if (_disposed) return;
        _notesError = null;
        notifyListeners();
      },
      onError: (Object error) {
        if (_disposed) return;
        _notesError = error.toString();
        notifyListeners();
      },
    );
    _attachmentsSubscription = attachmentsApi?.watchAttachments().listen(
      (_) => unawaited(refreshAttachments()),
    );
    unawaited(refreshAttachments());
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    if (!_accepting) {
      return Future.error(StateError('Resources module is closed.'));
    }
    final result = _operations.then((_) => action());
    _operations = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  Future<void> refreshVault() =>
      _enqueue(() => _vault?.refresh() ?? Future.value());
  Future<void> flush() => _enqueue(() async {});
  bool get canCreateMarkdown =>
      _vault != null && graphMarkdownState.vaultPath.isNotEmpty;
  bool get canRenameMarkdown => _vault is MarkdownNoteRenameApi;
  Stream<NotePathChange>? get notePathChanges => _vault is MarkdownNoteRenameApi
      ? (_vault as MarkdownNoteRenameApi).watchNoteRenames()
      : null;
  Future<String> renameMarkdownNote(String path, String title) => _enqueue(() {
    final vault = _vault;
    final isListed =
        graphMarkdownState.notes.any((note) => note.absolutePath == path) ||
        obsidianState?.notes.any((note) => note.absolutePath == path) == true;
    if (vault is! MarkdownNoteRenameApi || !isListed) {
      throw StateError('Заметка больше недоступна в библиотеке.');
    }
    return (vault as MarkdownNoteRenameApi).renameMarkdownNote(path, title);
  });

  bool get canDeleteMarkdown => _vault is MarkdownNoteDeleteApi;
  Future<void> deleteMarkdownNote(String path) => _enqueue(() {
    final vault = _vault;
    if (vault is! MarkdownNoteDeleteApi ||
        !graphMarkdownState.notes.any((note) => note.absolutePath == path)) {
      throw StateError('Заметка больше недоступна в папке Notes.');
    }
    return (vault as MarkdownNoteDeleteApi).deleteMarkdownNote(path);
  });
  Future<bool> markdownNoteTitleExists(String title) =>
      _vault!.noteTitleExists(title);

  MarkdownNoteFoldersApi? get _folderFiles => _vault is MarkdownNoteFoldersApi
      ? _vault as MarkdownNoteFoldersApi
      : null;
  bool get canOrganizeMarkdown => _folderFiles != null && canCreateMarkdown;
  Future<String> createMarkdownFolder(String parentPath, String name) =>
      _enqueue(() {
        final files = _folderFiles;
        if (files == null) throw StateError('Папки заметок недоступны.');
        return files.createNotesFolder(parentPath, name);
      });
  Future<String> moveMarkdownNote(String path, String directory) => _enqueue(
    () {
      final files = _folderFiles;
      if (files == null ||
          !graphMarkdownState.notes.any((note) => note.absolutePath == path)) {
        throw StateError('Заметка больше недоступна в папке Notes.');
      }
      return files.moveMarkdownNote(path, directory);
    },
  );
  Future<bool> markdownNoteTitleExistsInFolder(
    String directory,
    String title,
  ) =>
      _folderFiles?.noteTitleExistsInFolder(directory, title) ??
      markdownNoteTitleExists(title);

  Future<VaultNote> createMarkdownNote(
    String title,
    String text, {
    String? directory,
  }) => _enqueue(() {
    if (!canCreateMarkdown) {
      throw StateError('Выберите папку заметок в настройках графа.');
    }
    if (directory != null &&
        _folderFiles == null &&
        directory != graphMarkdownState.vaultPath) {
      throw StateError('Создание в папках недоступно для этого хранилища.');
    }
    return directory != null && _folderFiles != null
        ? _folderFiles!.createNoteInFolder(directory, title, text)
        : _vault!.createNote(title, text);
  });
  Future<String> readNoteContent(String path) => _enqueue(() {
    final vault = _vault;
    if (vault == null) throw StateError('Vault plugin is unavailable.');
    return vault.readContent(path);
  });
  Future<void> updateNoteContent(String path, String text) => _enqueue(() {
    final vault = _vault;
    if (vault == null) throw StateError('Vault plugin is unavailable.');
    return vault.writeContent(path, text);
  });

  /// Allows widget owners to dispose synchronously while plugin shutdown awaits
  /// the same resource cleanup, including accepted writes and cancellation.
  @override
  void dispose() {
    if (_disposed) return;
    _accepting = false;
    _disposed = true;
    _closing = _close();
    unawaited(_closing!.catchError((Object _, StackTrace _) {}));
    super.dispose();
  }

  Future<void> close() {
    dispose();
    return _closing!;
  }

  Future<void> _close() async {
    await Future.wait([
      _operations,
      Future<void>.sync(() => _vaultSubscription?.cancel()),
      Future<void>.sync(() => _notesSubscription?.cancel()),
      Future<void>.sync(() => _attachmentsSubscription?.cancel()),
    ]);
  }
}
