import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_api/graph_api.dart';
import 'package:graph_components/graph_components.dart';
import 'package:habits_api/habits_api.dart';
import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/app_palette_generator.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/core/ui/month_calendar.dart';
import 'package:life_os/features/habits/presentation/widgets/habit_calendar_map.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvas_visuals.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/graph_note_creation_dialog.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/graph_theme.dart';
import 'package:life_os/features/resources/presentation/widgets/library_item.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_note_editor.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_notes_panel.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_source_field.dart';
import 'package:life_os/features/resources/presentation/widgets/resource_card.dart';
import 'package:life_os/features/sync/presentation/sync_note_merge_editor.dart';
import 'package:life_os/features/sync/presentation/sync_ui_style.dart';
import 'package:life_os/features/tasks/presentation/components/timeline.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:notes_api/notes_api.dart';

import '../../test_helpers.dart' show createMockTask;

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
}

Widget _app(ValueNotifier<AppPalette> palette, Widget child, double scale) =>
    ValueListenableBuilder<AppPalette>(
      valueListenable: palette,
      child: Scaffold(body: child),
      builder: (_, colors, home) => MaterialApp(
        theme: colors.isDark
            ? AppTheme.dark(palette: colors)
            : AppTheme.light(palette: colors),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: home,
      ),
    );

void main() {
  test(
    'semantic ink stays readable in light mode and retains legacy dark values',
    () {
      final light = AppPalette.light;
      for (final seed in [
        Colors.white,
        Colors.black,
        Colors.yellow,
        Colors.blue,
        for (var i = 0; i < 80; i++)
          Color(0xFF000000 | ((i * 197379 + 18251) & 0xFFFFFF)),
      ]) {
        expect(AppPalette.dark.readableAccent(seed), seed);
        expect(
          _contrast(light.readableAccent(seed), light.surfaceContainerHigh),
          greaterThanOrEqualTo(4.5 - .000001),
        );
        expect(
          _contrast(light.foregroundOn(seed), seed),
          greaterThanOrEqualTo(4.5),
        );
      }
      expect(AppPalette.dark.mutedInk(0x62), Colors.white38);
      expect(light.mutedInk(0x62), light.onSurfaceVariant);
      final graph = AppGraphThemes.forPalette(light);
      for (final color in graph.depthRamp) {
        expect(
          _contrast(color, graph.canvas),
          greaterThanOrEqualTo(4.5 - .000001),
        );
      }
      final theme = AppTheme.lightTheme;
      final palette = theme.extension<GraphComponentPalette>()!;
      for (final color in [
        Colors.black,
        Colors.white,
        Colors.yellow,
        const Color(0xFF123456),
      ]) {
        expect(
          _contrast(palette.foregroundOnAccent(color), color),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrast(graph.foregroundOnAccent(color), color),
          greaterThanOrEqualTo(4.5),
        );
      }
      expect(
        AppGraphThemes.dark.foregroundOnAccent(Colors.blue),
        const Color(0xFF08161B),
      );
      final sync = SyncUi.theme(theme);
      expect(sync.brightness, Brightness.light);
      expect(sync.colorScheme.brightness, Brightness.light);
      expect(sync.switchTheme, theme.switchTheme);
      expect(
        sync.checkboxTheme.fillColor!.resolve({WidgetState.selected}),
        light.accentFill,
      );
      expect(
        sync.checkboxTheme.checkColor!.resolve({WidgetState.selected}),
        light.onAccentFill,
      );
      expect(
        _contrast(SyncPaletteStyles(light).green, light.surfaceContainerHigh),
        greaterThanOrEqualTo(4.5 - .000001),
      );
    },
  );

  testWidgets(
    'custom dark accents replace orange canvas and calendar highlights',
    (tester) async {
      final palette = ValueNotifier(AppPalette.dark);
      addTearDown(palette.dispose);
      final date = DateTime(2026, 12, 16);
      await tester.pumpWidget(
        _app(
          palette,
          Column(
            children: [
              const CanvasBadge(),
              MonthCalendar(month: date, today: date, onDaySelected: (_) {}),
            ],
          ),
          1,
        ),
      );
      await tester.pumpAndSettle();
      final badge = find.descendant(
        of: find.byType(CanvasBadge),
        matching: find.byType(Icon),
      );
      expect(tester.widget<Icon>(badge).color, const Color(0xFFFF9753));
      palette.value = AppPaletteGenerator.dark(const Color(0xFF3B82F6));
      await tester.pumpAndSettle();
      expect(tester.widget<Icon>(badge).color, palette.value.primaryContainer);
      final today = find.byKey(ValueKey(('month.day', date)));
      final number = find.descendant(of: today, matching: find.text('16'));
      final container = tester
          .widgetList<Container>(
            find.ancestor(of: number, matching: find.byType(Container)),
          )
          .firstWhere(
            (widget) => (widget.decoration as BoxDecoration?)?.gradient != null,
          );
      expect(
        ((container.decoration as BoxDecoration).gradient as LinearGradient)
            .colors
            .first,
        palette.value.primaryContainer,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final (width, scale) in [(1400.0, 1.0), (360.0, 2.0)]) {
    late ValueNotifier<AppPalette> palette;
    Future<void> size(WidgetTester tester) async {
      palette = ValueNotifier(AppPalette.dark);
      addTearDown(palette.dispose);
      tester.view.physicalSize = Size(width, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    testWidgets('library search and card ink survive theme changes at $width', (
      tester,
    ) async {
      await size(tester);
      final date = DateTime(2026, 12, 16);
      await tester.pumpWidget(
        _app(
          palette,
          MarkdownNotesPanel(
            state: VaultState(vaultPath: '/Notes'),
            libraryItems: [
              LibraryItem(
                id: 'plan',
                title: 'Plan',
                searchText: 'Plan',
                kind: LibraryFilter.notes,
                modifiedAt: date,
                builder: (_) => ResourceCard(
                  title: 'Plan',
                  label: 'Markdown',
                  subtitle: 'Next steps',
                  icon: Icons.description_outlined,
                  modifiedAt: date,
                ),
              ),
            ],
            onOpen: (_, {required editing}) async {},
          ),
          scale,
        ),
      );
      await tester.pumpAndSettle();
      final search = find.byType(TextField).first;
      await tester.enterText(search, 'Plan');
      final controller = tester.widget<TextField>(search).controller!;
      controller.selection = const TextSelection.collapsed(offset: 2);
      palette.value = AppPaletteGenerator.light(const Color(0xFF3B82F6));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(
              find.byWidgetPredicate(
                (widget) => widget is Text && widget.data == 'Plan',
              ),
            )
            .style!
            .color,
        palette.value.onSurface,
      );
      expect(tester.widget<TextField>(search).controller, same(controller));
      expect(controller.text, 'Plan');
      expect(controller.selection.baseOffset, 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Markdown editor retains draft, caret and undo at $width', (
      tester,
    ) async {
      await size(tester);
      await tester.pumpWidget(
        _app(
          palette,
          MarkdownNoteEditor(
            title: 'Plan',
            path: '/Notes/Plan.md',
            initialContent: 'Saved',
            startEditing: true,
            onSave: (_, _) async {},
            embedded: true,
          ),
          scale,
        ),
      );
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('resource-note-body'));
      await tester.enterText(field, '# Plan\n\nUnsaved **draft**');
      final controller =
          tester.widget<TextField>(field).controller!
              as MarkdownSourceController;
      controller.selection = const TextSelection.collapsed(offset: 12);
      final canUndo = controller.canUndo;
      final input = tester.state<EditableTextState>(
        find.descendant(of: field, matching: find.byType(EditableText)),
      );
      palette.value = AppPalette.light;
      await tester.pumpAndSettle();
      expect(controller.text, '# Plan\n\nUnsaved **draft**');
      expect(controller.selection.baseOffset, 12);
      expect(controller.canUndo, canUndo);
      expect(
        tester.state<EditableTextState>(
          find.descendant(of: field, matching: find.byType(EditableText)),
        ),
        same(input),
      );
      expect(
        tester
            .widget<EditableText>(
              find.descendant(of: field, matching: find.byType(EditableText)),
            )
            .style
            .color,
        AppPalette.light.onSurface,
      );
      palette.value = AppPalette.dark;
      await tester.pumpAndSettle();
      expect(controller.text, '# Plan\n\nUnsaved **draft**');
      expect(controller.selection.baseOffset, 12);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'month, week and habit calendars render in light mode at $width',
      (tester) async {
        await size(tester);
        palette.value = AppPalette.light;
        final date = DateTime(2026, 12, 16);
        final task = createMockTask(title: 'Calendar event');
        await tester.pumpWidget(
          _app(
            palette,
            Column(
              children: [
                MonthCalendar(month: date, today: date, onDaySelected: (_) {}),
                Expanded(
                  child: TimelineBody(
                    events: [
                      TaskEvent(
                        task: task,
                        title: task.title,
                        date: date,
                        startMinutes: 9 * 60,
                        durationMinutes: 60,
                        accentColor: Colors.white,
                      ),
                    ],
                    onEventChanged:
                        (_, {startMinutes, durationMinutes, newDate}) {},
                    onToggleTask: (_) {},
                    topPadding: 0,
                    weekStart: DateTime(2026, 12, 14),
                    anchorDate: date,
                  ),
                ),
              ],
            ),
            scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(find.text('Calendar event')).style!.color,
          AppPalette.light.onSurface,
        );
        expect(tester.takeException(), isNull);
        final habit = Habit(
          id: 'h',
          title: 'Reading',
          type: const MorningHabit(),
          schedule: HabitSchedule(daysOfWeek: kAllWeekdays),
          colorHex: '#FCE4A6',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await tester.pumpWidget(
          _app(
            palette,
            SingleChildScrollView(
              child: HabitCalendarMap(
                habit: habit,
                completedDateKeys: const {},
              ),
            ),
            scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(find.text('Reading')).style!.color,
          AppPalette.light.onSurface,
        );
        expect(habit.colorHex, '#FCE4A6');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'canvas preview repaints and note choices stay usable at $width',
      (tester) async {
        await size(tester);
        final choice = ValueNotifier<GraphNoteCreation?>(null);
        addTearDown(choice.dispose);
        await tester.pumpWidget(
          _app(
            palette,
            Column(
              children: [
                SizedBox(
                  height: 180,
                  child: CanvasThumbnail.structure([
                    GraphNodeData(
                      id: 'a',
                      title: 'Sphere',
                      kind: 'sphere',
                      color: '#FF9753',
                    ),
                    GraphNodeData(
                      id: 'b',
                      title: 'Goal',
                      kind: 'goal',
                      parentId: 'a',
                      color: '#B78AFF',
                    ),
                  ]),
                ),
                Expanded(
                  child: GraphNoteCreationOptions(
                    canCreateMarkdown: true,
                    onClose: () {},
                    onSelected: (value) => choice.value = value,
                  ),
                ),
              ],
            ),
            scale,
          ),
        );
        await tester.pumpAndSettle();
        final paint = find.descendant(
          of: find.byType(CanvasThumbnail),
          matching: find.byType(CustomPaint),
        );
        final old = tester.widget<CustomPaint>(paint).painter!;
        palette.value = AppPalette.light;
        await tester.pumpAndSettle();
        expect(
          tester.widget<CustomPaint>(paint).painter!.shouldRepaint(old),
          isTrue,
        );
        final sticker = find.text('Blank sticker');
        await tester.ensureVisible(sticker);
        await tester.tap(sticker);
        await tester.pumpAndSettle();
        expect(choice.value, GraphNoteCreation.sticker);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'merge selection and search persist across light and dark at $width',
      (tester) async {
        await size(tester);
        final draft = SyncNoteMergeDraft([
          'Heading\nLocal line\n',
          'Heading\nRemote line\n',
        ]);
        await tester.pumpWidget(
          _app(
            palette,
            SingleChildScrollView(
              child: Builder(
                builder: (context) => Theme(
                  data: SyncUi.theme(Theme.of(context)),
                  child: SyncNoteMergeEditor(
                    draft: draft,
                    sources: const ['Local', 'Remote'],
                    enabled: true,
                  ),
                ),
              ),
            ),
            scale,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('merge-all-1')));
        await tester.pumpAndSettle();
        expect(draft.canApply, isTrue);
        final text = draft.text;
        final search = find.byKey(const ValueKey('merge-search'));
        await tester.enterText(search, 'line');
        palette.value = AppPalette.light;
        await tester.pumpAndSettle();
        expect(draft.text, text);
        expect(draft.canApply, isTrue);
        expect(tester.widget<TextField>(search).controller!.text, 'line');
        expect(
          Theme.of(tester.element(find.byType(SyncNoteMergeEditor))).brightness,
          Brightness.light,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
