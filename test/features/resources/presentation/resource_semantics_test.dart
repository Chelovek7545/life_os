import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_notes_panel.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/ui/scroll/scroll_tooltip_guard.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:notes_api/notes_api.dart';

void main() {
  final binding = _SemanticsBinding();
  for (final (width, list) in [
    (1400.0, false),
    (360.0, false),
    (1400.0, true),
    (360.0, true),
  ]) {
    testWidgets(
      'resource scrolling publishes connected semantics at $width, list $list',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          binding.tree.clear();
          binding.orphans.clear();
          binding.missing.clear();
          await tester.binding.setSurfaceSize(Size(width, 1000));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData.dark().copyWith(
                platform: TargetPlatform.windows,
              ),
              scrollBehavior: const AppScrollBehavior(
                fadeExtent: 56,
                fadeColor: AppColors.surfaceDim,
                fadeStart: false,
                stretchOverscroll: false,
              ),
              locale: const Locale('ru'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: MarkdownNotesPanel(
                  state: VaultState(
                    vaultPath: '/Notes',
                    notes: [
                      for (var index = 0; index < 60; index++)
                        VaultNote(
                          absolutePath: '/Notes/Note$index.md',
                          relativePath: 'Note$index.md',
                          title: 'Note$index',
                          content:
                              '---\ntags: [design]\nprojects: [project]\n---\nPreview $index',
                          modifiedAt: DateTime(
                            2026,
                            12,
                            12,
                          ).subtract(Duration(minutes: index)),
                        ),
                    ],
                  ),
                  libraryItems: const [],
                  onOpen: (_, {required editing}) async {},
                  onCreate: (_) async => null,
                  libraryActions: [
                    IconButton(
                      tooltip: 'Refresh',
                      onPressed: () {},
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (list) {
            await tester.tap(find.byKey(const ValueKey('library-list')));
            await tester.pumpAndSettle();
          }
          void checkTree(String phase) {
            expect(binding.orphans, isEmpty, reason: '$phase: detached nodes');
            expect(
              binding.missing,
              isEmpty,
              reason: '$phase: unpublished children',
            );
          }

          checkTree('initial layout');
          final gallery = find.byKey(const ValueKey('markdown-gallery'));
          final position = tester
              .state<ScrollableState>(
                find
                    .descendant(of: gallery, matching: find.byType(Scrollable))
                    .first,
              )
              .position;
          final pointer = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await pointer.addPointer(location: const Offset(50, 900));
          addTearDown(pointer.removePointer);

          // Exercise plain scrolling as well as a visible tooltip whose anchor is
          // clipped/removed or has siblings in the same pinned header.
          for (var pass = 0; pass < 3; pass++) {
            position.jumpTo(pass == 2 ? 600 : 0);
            await tester.pumpAndSettle();
            if (pass > 0) {
              final tooltips = tester
                  .stateList<TooltipState>(find.byType(Tooltip))
                  .toList();
              for (final tooltip in tooltips) {
                if (!tooltip.mounted ||
                    find
                        .byWidget(tooltip.widget)
                        .hitTestable()
                        .evaluate()
                        .isEmpty) {
                  continue;
                }
                await pointer.moveTo(
                  tester.getCenter(find.byWidget(tooltip.widget)),
                );
                await tester.pump(const Duration(milliseconds: 1200));
                tooltip.ensureTooltipVisible();
                await tester.pump(const Duration(milliseconds: 220));
                checkTree('hover ${tooltip.widget.message}');
              }
            }
            for (var step = 1; step <= 40; step++) {
              position.jumpTo(step * 30.0);
              await tester.pump(const Duration(milliseconds: 16));
              checkTree('scroll pass $pass step $step');
              final visibility = find.descendant(
                of: find.byType(ScrollTooltipGuard),
                matching: find.byType(TooltipVisibility),
              );
              expect(
                tester.widget<TooltipVisibility>(visibility).visible,
                isFalse,
              );
            }
            await tester.pump(const Duration(milliseconds: 150));
            await tester.pumpAndSettle();
            final visibility = find.descendant(
              of: find.byType(ScrollTooltipGuard),
              matching: find.byType(TooltipVisibility),
            );
            expect(
              tester.widget<TooltipVisibility>(visibility).visible,
              isTrue,
            );
          }
          expect(tester.takeException(), isNull);
          expect(
            binding.orphans,
            isEmpty,
            reason: 'Updates must not contain detached tooltip nodes',
          );
          expect(
            binding.missing,
            isEmpty,
            reason: 'Every referenced child must have been published',
          );
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
        } finally {
          semantics.dispose();
        }
      },
    );
  }
}

// Inspect the incremental payload sent to the engine. A valid Dart-side
// semantics tree alone does not catch updates for orphan OverlayPortal nodes.
class _SemanticsBinding extends AutomatedTestWidgetsFlutterBinding {
  final tree = <int, List<int>>{};
  final orphans = <int>[];
  final missing = <int>[];

  @override
  ui.SemanticsUpdateBuilder createSemanticsUpdateBuilder() => _RecordingUpdate((
    nodes,
  ) {
    final parents = <int, int>{
      for (final entry in tree.entries)
        for (final child in entry.value) child: entry.key,
    };
    void removeSubtree(int id) {
      for (final child in tree[id]?.toList() ?? const <int>[]) {
        removeSubtree(child);
      }
      tree.remove(id);
    }

    final moved = <int>{
      for (final entry in nodes.entries)
        for (final child in entry.value)
          if (parents.containsKey(child) && parents[child] != entry.key) child,
    };
    for (final child in moved) {
      tree[parents[child]]?.remove(child);
      removeSubtree(child);
    }
    tree.addAll(nodes);
    final reachable = <int>{};
    void visit(int id) {
      if (!reachable.add(id)) return;
      for (final child in tree[id] ?? const <int>[]) {
        visit(child);
      }
    }

    visit(0);
    missing.addAll(reachable.where((id) => !tree.containsKey(id)));
    orphans.addAll(nodes.keys.where((id) => !reachable.contains(id)));
    tree.removeWhere((id, _) => !reachable.contains(id));
  });
}

class _RecordingUpdate extends Fake implements ui.SemanticsUpdateBuilder {
  _RecordingUpdate(this.onBuild);
  final void Function(Map<int, List<int>>) onBuild;
  final nodes = <int, List<int>>{};

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #updateNode) {
      final arguments = invocation.namedArguments;
      nodes[arguments[#id] as int] = List<int>.of(
        arguments[#childrenInTraversalOrder] as Iterable<int>,
      );
      return null;
    }
    return super.noSuchMethod(invocation);
  }

  @override
  void updateCustomAction({
    required int id,
    String? label,
    String? hint,
    int overrideId = -1,
  }) {}

  @override
  ui.SemanticsUpdate build() {
    onBuild(nodes);
    return ui.SemanticsUpdateBuilder().build();
  }
}
