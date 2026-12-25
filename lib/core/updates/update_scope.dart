import 'package:flutter/widgets.dart';
import 'windows_update_service.dart';

class UpdateScope extends InheritedNotifier<WindowsUpdateService> {
  const UpdateScope({
    super.key,
    required WindowsUpdateService service,
    required super.child,
  }) : super(notifier: service);

  static WindowsUpdateService? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<UpdateScope>()?.notifier;
}

/// Prevents installation while an editor contains a draft or an active write.
class UpdateBlocker extends StatefulWidget {
  const UpdateBlocker({
    super.key,
    required this.blocked,
    this.canInstall,
    required this.child,
  });
  final bool blocked;
  final bool Function()? canInstall;
  final Widget child;

  @override
  State<UpdateBlocker> createState() => _UpdateBlockerState();
}

class _UpdateBlockerState extends State<UpdateBlocker> {
  WindowsUpdateService? _service;
  bool _guard() => !widget.blocked && (widget.canInstall?.call() ?? true);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final service = UpdateScope.maybeOf(context);
    if (identical(service, _service)) return;
    _service?.guards.remove(_guard);
    _service = service;
    _service?.guards.add(_guard);
  }

  @override
  void dispose() {
    _service?.guards.remove(_guard);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
