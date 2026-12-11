import 'package:yaml/yaml.dart';
import 'package:yaml_edit/yaml_edit.dart';

class LinkMetadata {
  const LinkMetadata({
    this.id = '',
    required this.title,
    required this.url,
    this.description = '',
    this.tags = const [],
    this.projects = const [],
    this.notes = const [],
    this.favorite = false,
    this.previewImage = '',
    this.createdAt,
    this.modifiedAt,
  });
  final String id, title, url, description, previewImage;
  final List<String> tags, projects, notes;
  final bool favorite;
  final DateTime? createdAt, modifiedAt;

  Uri get uri => Uri.parse(url);
  static bool validUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        {'http', 'https'}.contains(uri.scheme) &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
  }

  factory LinkMetadata.parse(String source) {
    final map = loadYaml(source);
    if (map is! YamlMap) {
      throw const FormatException('Expected YAML properties.');
    }
    String text(String key) {
      final v = map[key];
      if (v == null) return '';
      if (v is! String) throw FormatException('$key must be a string.');
      return v;
    }

    List<String> strings(String key) {
      final v = map[key];
      if (v == null) return const [];
      final list = v is String ? [v] : v;
      if (list is! List || list.any((e) => e is! String)) {
        throw FormatException('$key must be a list of strings.');
      }
      return List.unmodifiable(
        list
            .cast<String>()
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toSet(),
      );
    }

    DateTime? date(String key) {
      final v = text(key);
      if (v.isEmpty) return null;
      final date = DateTime.tryParse(v);
      if (date == null) throw FormatException('Invalid $key.');
      return date;
    }

    final url = text('url');
    if (!validUrl(url)) throw const FormatException('Expected an HTTP(S) URL.');
    final favorite = map['favorite'] ?? false;
    if (favorite is! bool) {
      throw const FormatException('favorite must be boolean.');
    }
    final preview = text('preview_image');
    if (preview.isNotEmpty && !validUrl(preview)) {
      throw const FormatException('Invalid preview_image URL.');
    }
    return LinkMetadata(
      id: text('id'),
      title: text('title'),
      url: url,
      description: text('description'),
      tags: List.unmodifiable(
        strings('tags')
            .expand((e) => e.split(RegExp(r'\s+')))
            .map((e) => e.replaceFirst(RegExp(r'^#'), ''))
            .where((e) => e.isNotEmpty)
            .toSet(),
      ),
      projects: strings('projects'),
      notes: strings('notes'),
      favorite: favorite,
      previewImage: preview,
      createdAt: date('created'),
      modifiedAt: date('modified'),
    );
  }

  LinkMetadata copyWith({
    String? id,
    String? title,
    String? url,
    String? description,
    List<String>? tags,
    List<String>? projects,
    List<String>? notes,
    bool? favorite,
    String? previewImage,
    DateTime? createdAt,
    DateTime? modifiedAt,
  }) => LinkMetadata(
    id: id ?? this.id,
    title: title ?? this.title,
    url: url ?? this.url,
    description: description ?? this.description,
    tags: tags ?? this.tags,
    projects: projects ?? this.projects,
    notes: notes ?? this.notes,
    favorite: favorite ?? this.favorite,
    previewImage: previewImage ?? this.previewImage,
    createdAt: createdAt ?? this.createdAt,
    modifiedAt: modifiedAt ?? this.modifiedAt,
  );

  String toYaml({String source = ''}) {
    final editor = YamlEditor(source);
    final values = <String, Object>{
      'id': id,
      'title': title,
      'url': url,
      'description': description,
      'tags': tags,
      'projects': projects,
      'notes': notes,
      'favorite': favorite,
      if (previewImage.isNotEmpty) 'preview_image': previewImage,
      if (createdAt != null) 'created': createdAt!.toUtc().toIso8601String(),
      if (modifiedAt != null) 'modified': modifiedAt!.toUtc().toIso8601String(),
    };
    if (source.trim().isEmpty) {
      editor.update([], values);
    } else {
      LinkMetadata.parse(source);
      for (final entry in values.entries) {
        editor.update([entry.key], entry.value);
      }
      if (previewImage.isEmpty &&
          (loadYaml(source) as YamlMap).containsKey('preview_image')) {
        editor.remove(['preview_image']);
      }
    }
    final result = editor.toString();
    return result.endsWith('\n') ? result : '$result\n';
  }
}

class LinkNote {
  const LinkNote({
    required this.path,
    required this.relativePath,
    required this.modifiedAt,
    required this.source,
    this.metadata,
    this.error,
  });
  final String path, relativePath, source;
  final DateTime modifiedAt;
  final LinkMetadata? metadata;
  final String? error;
}

class LinksState {
  LinksState({
    this.rootPath = '',
    List<LinkNote> links = const [],
    List<String> directories = const [],
    this.loading = false,
    this.error,
  }) : links = List.unmodifiable(links),
       directories = List.unmodifiable(directories),
       tags = List.unmodifiable(
         {for (final link in links) ...?link.metadata?.tags}.toList()..sort(),
       );
  final String rootPath;
  final List<LinkNote> links;
  final List<String> directories, tags;
  final bool loading;
  final String? error;
}

abstract interface class LinksLibraryApi {
  LinksState get linksState;
  Stream<LinksState> watchLinks();
  Future<void> refreshLinks();
  Future<LinkNote> createLink(String directory, LinkMetadata metadata);
  Future<LinkNote> updateLink(LinkNote original, LinkMetadata metadata);
  Future<void> deleteLink(LinkNote original);
  Future<String> createLinksFolder(String parent, String name);
  Future<String> moveLink(LinkNote original, String directory);
}
