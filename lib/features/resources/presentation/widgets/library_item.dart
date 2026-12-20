import 'package:flutter/widgets.dart';

enum LibraryFilter { all, notes, tables, photo, other, links, obsidian }

typedef LibraryTrashAction = ({Stream<bool> nonempty, VoidCallback onOpen});

/// A non-Markdown resource displayed alongside notes in the library gallery.
class LibraryItem {
  const LibraryItem({
    required this.id,
    required this.title,
    required this.searchText,
    required this.kind,
    required this.modifiedAt,
    required this.builder,
    this.tags = const [],
    this.projects = const [],
    this.directory,
    this.listBuilder,
    this.onMove,
  });

  final String id, title, searchText;
  final LibraryFilter kind;
  final DateTime modifiedAt;
  final List<String> tags, projects;
  final WidgetBuilder builder;
  final WidgetBuilder? listBuilder;
  final String? directory;
  final Future<void> Function(String directory)? onMove;
}

class LibraryFolderSource {
  const LibraryFolderSource({
    required this.root,
    required this.directories,
    this.createFolder,
    this.createItem,
    this.renameFolder,
    this.deleteFolder,
    this.onOpen,
    this.isLoading = false,
    this.error,
  });
  final String root;
  final List<String> directories;
  final Future<String> Function(String parent, String name)? createFolder;
  final Future<void> Function(String directory)? createItem;
  final Future<String> Function(String path, String name)? renameFolder;
  final Future<bool> Function(String path)? deleteFolder;
  final Future<void> Function()? onOpen;
  final bool isLoading;
  final String? error;
}
