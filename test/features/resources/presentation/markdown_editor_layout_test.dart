import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_note_editor.dart';
import 'package:life_os/features/resources/presentation/widgets/resource_panel_resize_handle.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:projects_api/projects_api.dart';

class _Projects implements ProjectsQueries {
  final project = Project.create(name: 'Pulse');
  @override
  Stream<List<Project>> watchAllProjects() => Stream.value([project]);
  @override
  Future<List<Project>> getAllProjects() async => [project];
  @override
  Future<Project?> getProjectById(String id) async =>
      id == project.id ? project : null;
}

void main() {
  setUpAll(() async {
    for (final (family, asset) in [
      ('Inter', 'Inter-VariableFont_opsz,wght.ttf'),
      ('SpaceGrotesk', 'SpaceGrotesk-VariableFont_wght.ttf'),
      ('JetBrainsMono', 'JetBrainsMono-VariableFont_wght.ttf'),
      ('MaterialIcons', 'MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(
        family,
      )..addFont(rootBundle.load('fonts/$asset'))).load();
    }
  });

  for (final (width, scale, language, sameRow) in [
    (960.0, 1.0, 'ru', true),
    (720.0, 1.0, 'ru', true),
    (700.0, 1.0, 'ru', true),
    (680.0, 1.0, 'ru', false),
    (560.0, 1.0, 'en', true),
    (360.0, 1.0, 'ru', false),
    (360.0, 1.7, 'ru', false),
  ]) {
    testWidgets('editor header fits $width / $scale / $language', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final projects = _Projects();
      final boundary = GlobalKey();
      var saved = '';
      final content =
          '''---
projects: [${projects.project.id}]
tags: [design]
---
# План релиза

- [ ] Обновить дизайн редактора
- [ ] Проверить сохранение заметок
- [ ] Подготовить финальный чеклист
''';
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          locale: Locale(language),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: (_, child) => MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            backgroundColor: AppColors.surfaceDim,
            body: RepaintBoundary(
              key: boundary,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (width > 900)
                      SizedBox(
                        width: 12,
                        child: ResourcePanelResizeHandle(
                          width: width - 44,
                          minimum: 360,
                          maximum: width,
                          onResize: (_) {},
                          onReset: () {},
                        ),
                      ),
                    Expanded(
                      child: MarkdownNoteEditor(
                        embedded: true,
                        title: 'Подготовка к релизу',
                        path: '/Notes/Подготовка к релизу.md',
                        initialContent: content,
                        startEditing: true,
                        projects: projects,
                        modifiedAt: DateTime(2026, 12, 26, 11),
                        onRename: (path, _) async => path,
                        onSave: (_, text) async => saved = text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final body = find.byKey(const ValueKey('resource-note-body'));
      final controller = tester.widget<TextField>(body).controller!;
      controller.text += '\nГотово к проверке.';
      await tester.pumpAndSettle();
      final save = find.byKey(const ValueKey('resource-note-save'));
      final toolbar = find.byKey(const ValueKey('note-formatting-toolbar'));
      final mode = find.widgetWithText(TextButton, 'Live Preview');
      if (sameRow) {
        expect(
          tester.getRect(save).center.dy,
          closeTo(tester.getRect(mode).center.dy, 1),
        );
      } else {
        expect(
          tester.getRect(save).top,
          greaterThan(tester.getRect(mode).bottom),
        );
      }
      expect(
        tester.getRect(save).bottom,
        lessThan(tester.getRect(toolbar).top),
      );
      expect(
        find.byKey(const ValueKey('resource-note-unsaved')),
        findsOneWidget,
      );
      expect(tester.getSize(body).height, greaterThan(64));
      expect(tester.takeException(), isNull);

      final previewPath = Platform.environment['MARKDOWN_EDITOR_PREVIEW'];
      if (previewPath != null && width == 960) {
        await tester.runAsync(() async {
          final image =
              await (boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(previewPath).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(saved, endsWith('Готово к проверке.'));
      expect(find.byKey(const ValueKey('resource-note-unsaved')), findsNothing);
      expect(body, findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }, semanticsEnabled: true);
  }
}
