import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart'
    show PulseScreenViewModel;
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';

/// Диалог создания сферы. Владеет собственным [TextEditingController] и
/// освобождает его в [dispose] — после полного удаления роута диалога
/// (когда TextField уже размонтирован), исключая «controller used after disposed».
class CreateSphereDialog extends StatefulWidget {
  final PulseScreenViewModel viewModel;
  final bool Function()? isActive;

  const CreateSphereDialog({super.key, required this.viewModel, this.isActive});

  @override
  State<CreateSphereDialog> createState() => _CreateSphereDialogState();
}

class _CreateSphereDialogState extends State<CreateSphereDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.colors.surfaceContainer,
      title: Text(context.l10n.newSphere),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(hintText: context.l10n.sphereNameHint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (!(widget.isActive?.call() ?? true)) return;
            final name = _controller.text.trim();
            if (name.isNotEmpty) {
              widget.viewModel.createSphere(name: name);
              Navigator.pop(context);
            }
          },
          child: Text(context.l10n.create),
        ),
      ],
    );
  }
}
