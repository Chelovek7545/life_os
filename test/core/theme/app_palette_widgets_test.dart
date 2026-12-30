import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/core/ui/app_dropdown_menu.dart';
import 'package:life_os/core/ui/base_container.dart';
import 'package:life_os/core/ui/glass_panel.dart';
import 'package:life_os/core/ui/pulse_style.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/graph_theme.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_live_document.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_source_field.dart';

Iterable<TextSpan> _spans(TextSpan span) sync* {
  yield span;
  for (final child in span.children ?? <InlineSpan>[]) {
    if (child is TextSpan) yield* _spans(child);
  }
}

void main() {
  testWidgets('existing components and painters follow their local palette', (
    tester,
  ) async {
    final palette = ValueNotifier(AppPalette.dark);
    addTearDown(palette.dispose);
    await tester.pumpWidget(
      ValueListenableBuilder<AppPalette>(
        valueListenable: palette,
        child: const Scaffold(
          body: Column(
            children: [
              BaseContainer(key: ValueKey('base'), child: Text('Content')),
              GlassPanel(
                key: ValueKey('glass'),
                hasBlur: false,
                child: Text('Glass'),
              ),
              PulsePanelHeader(icon: Icons.today, title: 'Pulse'),
              SizedBox(height: 60, width: 240, child: PulseWave()),
              AppDropdownMenu<int>(
                dropdownMenuEntries: [
                  DropdownMenuEntry(value: 1, label: 'One'),
                ],
                onSelected: null,
              ),
            ],
          ),
        ),
        builder: (context, colors, child) => MaterialApp(
          theme: AppTheme.dark(palette: colors),
          home: child,
        ),
      ),
    );
    final wave = find.descendant(
      of: find.byType(PulseWave),
      matching: find.byType(CustomPaint),
    );
    final oldPainter = tester.widget<CustomPaint>(wave).painter!;
    final custom = AppPalette.dark.copyWith(
      primary: Colors.blue,
      primaryContainer: Colors.indigo,
      surface: const Color(0xFF112233),
      surfaceContainer: const Color(0xFF223344),
      onSurface: Colors.cyan,
      onSurfaceVariant: Colors.pink,
    );
    palette.value = custom;
    await tester.pumpAndSettle();
    final base = tester.widget<Container>(
      find
          .descendant(
            of: find.byKey(const ValueKey('base')),
            matching: find.byType(Container),
          )
          .first,
    );
    expect((base.decoration as BoxDecoration).color, custom.surface);
    final glass = tester.widget<Container>(
      find
          .descendant(
            of: find.byKey(const ValueKey('glass')),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(
      (glass.decoration as BoxDecoration).color,
      custom.surfaceContainer.withValues(alpha: .9),
    );
    expect(
      tester.widget<Text>(find.text('Pulse')).style!.color,
      custom.onSurface,
    );
    final dropdown = tester.widget<DropdownMenu<int>>(
      find.byType(DropdownMenu<int>),
    );
    expect(dropdown.textStyle!.color, custom.onSurfaceVariant);
    expect((dropdown.trailingIcon! as Icon).color, custom.primary);
    expect(
      tester.widget<CustomPaint>(wave).painter!.shouldRepaint(oldPainter),
      isTrue,
    );
    final graph = AppGraphThemes.forPalette(custom);
    expect(graph.canvas, custom.surfaceDim);
    expect(graph.text, custom.onSurface);
    expect(AppGraphThemes.forPalette(custom), same(graph));
    expect(tester.takeException(), isNull);
  });

  test(
    'live Markdown invalidates cached spans when only the palette changes',
    () {
      final document = MarkdownLiveDocument();
      const source = '`code`\n[Link](https://example.com)';
      const style = TextStyle(fontSize: 16);
      const selection = TextSelection.collapsed(offset: 0);
      TextSpan build(AppPalette colors) => document.build(
        source,
        selection,
        style,
        focused: false,
        palette: colors,
      );
      final before = build(AppPalette.dark);
      final cached = build(AppPalette.dark);
      expect(cached.children!.first, same(before.children!.first));
      final custom = AppPalette.dark.copyWith(
        primary: Colors.blue,
        surfaceBright: Colors.indigo,
      );
      final after = build(custom);
      expect(after.toPlainText(), before.toPlainText());
      expect(
        _spans(after).any((span) => span.style?.color == custom.primary),
        isTrue,
      );
      expect(
        _spans(
          after,
        ).any((span) => span.style?.backgroundColor == custom.surfaceBright),
        isTrue,
      );
    },
  );

  testWidgets('Markdown palette update preserves draft, selection and undo', (
    tester,
  ) async {
    final palette = ValueNotifier(AppPalette.dark);
    final controller = MarkdownSourceController(text: 'Draft');
    final focus = FocusNode();
    final scroll = ScrollController();
    addTearDown(palette.dispose);
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      ValueListenableBuilder<AppPalette>(
        valueListenable: palette,
        child: Scaffold(
          body: MarkdownSourceField(
            controller: controller,
            focus: focus,
            scrollController: scroll,
            enabled: true,
            onChanged: (_) {},
            livePreview: true,
          ),
        ),
        builder: (context, colors, child) => MaterialApp(
          theme: AppTheme.dark(palette: colors),
          home: child,
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Draft changed');
    controller.selection = const TextSelection.collapsed(offset: 3);
    await tester.pump();
    final state = tester.state<EditableTextState>(find.byType(EditableText));
    final canUndo = controller.canUndo;
    palette.value = AppPalette.dark.copyWith(
      onSurface: Colors.cyan,
      primary: Colors.blue,
    );
    await tester.pumpAndSettle();
    expect(
      tester.state<EditableTextState>(find.byType(EditableText)),
      same(state),
    );
    expect(controller.text, 'Draft changed');
    expect(controller.selection.baseOffset, 3);
    expect(controller.canUndo, canUndo);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).style.color,
      Colors.cyan,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
