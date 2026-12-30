import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:tasks_api/tasks_api.dart';

class TaskDrag {
  TaskDrag(this.task, {this.sourceDay, this.sourceTimeline});

  final Task task;
  final DateTime? sourceDay;
  final Object? sourceTimeline;
  late Offset _anchor;
  late Offset startPosition;

  // Flutter reports the feedback's top-left corner in DragTargetDetails.
  Offset pointerAt(Offset feedbackPosition) => feedbackPosition + _anchor;
}

class TaskDraggable extends StatelessWidget {
  const TaskDraggable({
    super.key,
    required this.task,
    required this.child,
    this.sourceDay,
    this.sourceTimeline,
    this.feedback,
    this.feedbackVisible,
    this.enabled = true,
    this.onDragStarted,
    this.onDragEnd,
  });

  final Task task;
  final Widget child;
  final DateTime? sourceDay;
  final Object? sourceTimeline;
  final Widget? feedback;
  final ValueListenable<bool>? feedbackVisible;
  final bool enabled;
  final VoidCallback? onDragStarted;
  final VoidCallback? onDragEnd;

  @override
  Widget build(BuildContext context) {
    final drag = TaskDrag(
      task,
      sourceDay: sourceDay,
      sourceTimeline: sourceTimeline,
    );
    final dragFeedback =
        feedback ??
        Material(
          color: context.colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 220,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: context.colors.primary),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              task.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
    return _TaskInputDraggable(
      data: drag,
      maxSimultaneousDrags: enabled ? 1 : 0,
      dragAnchorStrategy: (draggable, context, position) {
        drag.startPosition = position;
        return drag._anchor = feedback == null
            ? Offset.zero
            : childDragAnchorStrategy(draggable, context, position);
      },
      onDragStarted: onDragStarted,
      onDragCompleted: onDragEnd,
      onDraggableCanceled: (_, _) => onDragEnd?.call(),
      feedback: switch (feedbackVisible) {
        final visible? => ValueListenableBuilder<bool>(
          valueListenable: visible,
          child: dragFeedback,
          builder: (_, show, child) => show ? child! : const SizedBox.shrink(),
        ),
        null => dragFeedback,
      },
      childWhenDragging: Opacity(opacity: .35, child: child),
      // Match the dragging wrapper to preserve card state and subscriptions.
      child: Opacity(opacity: 1, child: child),
    );
  }
}

class _TaskInputDraggable extends Draggable<TaskDrag> {
  const _TaskInputDraggable({
    required super.data,
    required super.child,
    required super.feedback,
    required super.childWhenDragging,
    required super.maxSimultaneousDrags,
    required super.dragAnchorStrategy,
    super.onDragStarted,
    super.onDragCompleted,
    super.onDraggableCanceled,
  });

  @override
  MultiDragGestureRecognizer createRecognizer(
    GestureMultiDragStartCallback onStart,
  ) => _TaskDragGestureRecognizer()..onStart = onStart;
}

class _TaskDragGestureRecognizer extends ImmediateMultiDragGestureRecognizer {
  final _longPress = DelayedMultiDragGestureRecognizer();

  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent event) {
    if (event.kind == PointerDeviceKind.touch ||
        event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus) {
      _longPress.gestureSettings = gestureSettings;
      // Flutter's pointer state shares this recognizer's drag ownership and lifetime.
      return _longPress.createNewPointerState(event);
    }
    return super.createNewPointerState(event);
  }

  @override
  void dispose() {
    _longPress.dispose();
    super.dispose();
  }
}

Color taskDropFill(BuildContext context, Color background) =>
    Color.alphaBlend(context.colors.primary.withValues(alpha: .12), background);
