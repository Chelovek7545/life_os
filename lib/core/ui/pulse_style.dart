import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_text_styles.dart';

abstract final class PulseStyle {
  static const background = AppColors.surfaceDim;
  static const panel = AppColors.surface;
  static const panelRaised = AppColors.surfaceBright;
  static const border = AppColors.surfaceContainerHigh;
  static const accent = AppColors.primary;
  static const orange = AppColors.primaryContainer;
  static const muted = AppColors.onSurfaceVariant;
  static const text = AppColors.onSurface;
  static const controlText = TextStyle(fontFamily: 'Inter', fontSize: 13);

  static BoxDecoration surface({bool raised = false, double radius = 16}) =>
      BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
        color: raised ? panelRaised : panel,
      );

  static TextStyle get heading => AppTypography.bodyMd.copyWith(
    fontSize: 19,
    height: 1.2,
    fontWeight: FontWeight.w600,
    color: text,
  );
}

class PulsePanelHeader extends StatelessWidget {
  const PulsePanelHeader({
    super.key,
    required this.icon,
    required this.title,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    child: Row(
      spacing: 9,
      children: [
        Icon(icon, size: 22, color: PulseStyle.accent),
        Expanded(
          child: Text(
            title,
            style: PulseStyle.heading,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class PulseWave extends StatelessWidget {
  const PulseWave({super.key});

  @override
  Widget build(BuildContext context) =>
      const IgnorePointer(child: CustomPaint(painter: _PulseWavePainter()));
}

class _PulseWavePainter extends CustomPainter {
  const _PulseWavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final bounds = Offset.zero & size;
    if (bounds.isEmpty) return;
    final wave = Path()
      ..moveTo(0, .79 * h)
      ..cubicTo(.17 * w, .68 * h, .19 * w, .20 * h, .34 * w, .49 * h)
      ..cubicTo(.44 * w, .70 * h, .48 * w, .10 * h, .60 * w, .40 * h)
      ..cubicTo(.65 * w, .48 * h, .70 * w, .68 * h, .76 * w, .39 * h)
      ..cubicTo(.86 * w, -.03 * h, .94 * w, .67 * h, w, .73 * h);
    final shade = Path.from(wave)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      shade,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(.1, -.02),
          radius: .72,
          colors: [
            PulseStyle.orange.withValues(alpha: .24),
            PulseStyle.orange.withValues(alpha: 0),
          ],
        ).createShader(bounds),
    );
    canvas.drawPath(
      wave,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..shader = LinearGradient(
          colors: [
            PulseStyle.accent.withValues(alpha: 0),
            PulseStyle.orange.withValues(alpha: .85),
            PulseStyle.accent.withValues(alpha: 0),
          ],
        ).createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(_PulseWavePainter oldDelegate) => false;
}
