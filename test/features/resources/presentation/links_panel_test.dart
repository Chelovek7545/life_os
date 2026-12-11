import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/widgets/links_panel.dart';
import 'package:life_os/features/resources/presentation/widgets/note_properties_panel.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;

class LinksFake implements LinksLibraryApi {
  final changes = StreamController<LinksState>.broadcast();
  final root = p.absolute('Pulse', 'Links');
  @override
  late LinksState linksState = LinksState(
    rootPath: root,
    directories: [root, p.join(root, 'Research')],
    links: [
      _note(
        'Paper',
        const LinkMetadata(
          id: 'paper',
          title: 'Neural organoids',
          url: 'https://example.com/paper',
          description: 'Research and key challenges',
          tags: ['research'],
              notes: ['plan.md'],
        ),
      ),
      _note(
        'Article',
        const LinkMetadata(
          id: 'article',
          title: 'Science article',
          url: 'https://example.org/article',
        ),
      ),
    ],
  );
  LinkNote _note(String name, LinkMetadata data) => LinkNote(
    path: p.join(root, '$name.link'),
    relativePath: '$name.link',
    modifiedAt: DateTime(2026, 12, 11),
    source: data.toYaml(),
    metadata: data,
  );
  void _publish(List<LinkNote> notes) {
    linksState = LinksState(
      rootPath: root,
      links: notes,
      directories: linksState.directories,
    );
    changes.add(linksState);
  }

  @override
  Stream<LinksState> watchLinks() => changes.stream;
  @override
  Future<void> refreshLinks() async {}
  @override
  Future<LinkNote> updateLink(LinkNote original, LinkMetadata metadata) async {
    final next = _note(p.basenameWithoutExtension(original.path), metadata);
    _publish([
      for (final link in linksState.links)
        link.path == original.path ? next : link,
    ]);
    return next;
  }

  @override
  Future<LinkNote> createLink(String directory, LinkMetadata metadata) async {
    final note = _note(metadata.title, metadata);
    _publish([...linksState.links, note]);
    return note;
  }

  @override
  Future<void> deleteLink(LinkNote original) async =>
      _publish(linksState.links.where((e) => e.path != original.path).toList());
  @override
  Future<String> createLinksFolder(String parent, String name) async =>
      p.join(parent, name);
  @override
  Future<String> moveLink(LinkNote original, String directory) =>
      throw UnimplementedError();
}

Widget linksApp(
  LinksFake api, {
  Future<void> Function(VaultNote)? onOpen,
  double textScale = 1,
}) => MaterialApp(
  theme: ThemeData.dark(),
  locale: const Locale('ru'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: Scaffold(
    body: LinksPanel(
      api: api,
      notes: VaultState(
        vaultPath: p.join(p.dirname(api.root), 'Notes'),
        notes: [
          VaultNote(
            absolutePath: p.join(p.dirname(api.root), 'Notes', 'Plan.md'),
            relativePath: 'Plan.md',
            title: 'План исследования',
            modifiedAt: DateTime(2026),
          ),
        ],
      ),
      onOpenNote: onOpen ?? (_) async {},
    ),
  ),
);

void main() {
  testWidgets(
    'selection opens right details; closing expands the list; gallery works',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.reset);
      final api = LinksFake();
      addTearDown(api.changes.close);
      String? opened;
      await tester.pumpWidget(
        linksApp(api, onOpen: (note) async => opened = note.title),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('link-details')), findsNothing);
      final list = find.byKey(const ValueKey('links-list'));
      final width = tester.getSize(list).width;
      final paper = find.byKey(const ValueKey('link-item-Paper.link'));
      await tester.tap(paper);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('link-details')), findsOneWidget);
      expect(tester.getSize(list).width, lessThan(width));
      expect(find.text('Открыть ссылку'), findsOneWidget);
      final properties = find.byType(NotePropertiesPanel);
      expect(
        tester.widget<NotePropertiesPanel>(properties).scrollable,
        isFalse,
      );
      expect(
        find.descendant(of: properties, matching: find.byType(Scrollable)),
        findsNothing,
      );
      final related = find.text('План исследования');
      await tester.ensureVisible(related);
      await tester.pumpAndSettle();
      await tester.tap(related);
      await tester.pumpAndSettle();
      expect(opened, 'План исследования');
      await tester.tap(find.byKey(const ValueKey('link-details-close')));
      await tester.pumpAndSettle();
      expect(tester.getSize(list).width, width);
      final star = find.descendant(
        of: paper,
        matching: find.byTooltip('Избранное'),
      );
      await tester.tap(star);
      await tester.pumpAndSettle();
      expect(api.linksState.links.first.metadata!.favorite, isTrue);
      await tester.tap(find.byKey(const ValueKey('links-view-toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('links-gallery')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'creating a link validates input, normalizes URL and selects it',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1100, 900);
      addTearDown(tester.view.reset);
      final api = LinksFake();
      addTearDown(api.changes.close);
      await tester.pumpWidget(linksApp(api));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Новая ссылка'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Новая ссылка'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      expect(api.linksState.links, hasLength(2));
      await tester.enterText(
        find.byKey(const ValueKey('link-title-input')),
        'New research',
      );
      await tester.enterText(
        find.byKey(const ValueKey('link-url-input')),
        'example.net',
      );
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      expect(api.linksState.links.last.metadata!.url, 'https://example.net');
      expect(find.byKey(const ValueKey('link-details')), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (width, scale) in [(390.0, 1.0), (390.0, 2.0)]) {
    testWidgets('links and gallery fit width $width, text $scale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.reset);
      final api = LinksFake();
      addTearDown(api.changes.close);
      await tester.pumpWidget(linksApp(api, textScale: scale));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('links-view-toggle')));
      await tester.pumpAndSettle();
      final paper = find.byKey(const ValueKey('link-item-Paper.link'));
      await tester.scrollUntilVisible(
        paper,
        250,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('links-gallery')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(paper);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('link-details')), findsOneWidget);
      expect(find.byKey(const ValueKey('links-gallery')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('link-details-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('links-gallery')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
