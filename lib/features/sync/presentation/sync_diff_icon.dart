import 'package:flutter/material.dart';

/// Stroke icons from the supplied diff mockup, drawn without raster assets.
class SyncDiffIcon extends StatelessWidget {
  const SyncDiffIcon(this.icon, {super.key, this.size = 16, this.color});

  final IconData icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final glyph = switch (icon) {
      Icons.sync || Icons.refresh_rounded => Icons.sync_rounded,
      Icons.laptop_outlined ||
      Icons.devices_outlined => Icons.laptop_windows_outlined,
      Icons.devices_other_outlined ||
      Icons.phone_android_outlined => Icons.smartphone_outlined,
      Icons.person_add_alt ||
      Icons.person_add_alt_1_outlined => Icons.person_add_alt_1,
      Icons.qr_code_rounded => Icons.qr_code,
      _ => icon,
    };
    if (!_DiffIconPainter.hasPath(glyph)) {
      return Icon(icon, size: size, color: color);
    }
    return Center(
      widthFactor: 1,
      heightFactor: 1,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _DiffIconPainter(
            glyph,
            color ?? IconTheme.of(context).color ?? Colors.white,
          ),
        ),
      ),
    );
  }
}

class _DiffIconPainter extends CustomPainter {
  _DiffIconPainter(this.icon, this.color);

  final IconData icon;
  final Color color;

  static bool hasPath(IconData icon) => _paths.containsKey(icon);

  static final _paths = <IconData, Path>{
    Icons.settings_outlined: Path()
      ..addOval(const Rect.fromLTWH(8.5, 8.5, 7, 7))
      ..moveTo(9, 3)
      ..lineTo(15, 3)
      ..lineTo(15.6, 5.5)
      ..lineTo(17, 6.3)
      ..lineTo(19.5, 5.6)
      ..lineTo(22.5, 10.8)
      ..lineTo(20.6, 12.5)
      ..lineTo(20.6, 14)
      ..lineTo(22.5, 15.7)
      ..lineTo(19.5, 20.9)
      ..lineTo(17, 20.2)
      ..lineTo(15.6, 21)
      ..lineTo(15, 23.5)
      ..lineTo(9, 23.5)
      ..lineTo(8.4, 21)
      ..lineTo(7, 20.2)
      ..lineTo(4.5, 20.9)
      ..lineTo(1.5, 15.7)
      ..lineTo(3.4, 14)
      ..lineTo(3.4, 12.5)
      ..lineTo(1.5, 10.8)
      ..lineTo(4.5, 5.6)
      ..lineTo(7, 6.3)
      ..lineTo(8.4, 5.5)
      ..close(),
    Icons.wifi_tethering_rounded: Path()
      ..addOval(const Rect.fromLTWH(10, 10, 4, 4))
      ..moveTo(7.7, 16.3)
      ..arcToPoint(const Offset(7.7, 7.7), radius: const Radius.circular(6))
      ..arcToPoint(const Offset(16.3, 7.7), radius: const Radius.circular(6))
      ..arcToPoint(const Offset(16.3, 16.3), radius: const Radius.circular(6))
      ..moveTo(4.9, 19.1)
      ..arcToPoint(const Offset(4.9, 4.9), radius: const Radius.circular(10))
      ..arcToPoint(const Offset(19.1, 4.9), radius: const Radius.circular(10))
      ..arcToPoint(const Offset(19.1, 19.1), radius: const Radius.circular(10)),
    Icons.person_add_alt_1: Path()
      ..addOval(const Rect.fromLTWH(5, 3, 8, 8))
      ..moveTo(2, 21)
      ..lineTo(2, 18)
      ..quadraticBezierTo(2, 14, 9, 14)
      ..quadraticBezierTo(16, 14, 16, 18)
      ..lineTo(16, 21)
      ..moveTo(19, 7)
      ..lineTo(19, 13)
      ..moveTo(16, 10)
      ..lineTo(22, 10),
    Icons.qr_code: Path()
      ..addRect(const Rect.fromLTWH(3, 3, 6, 6))
      ..addRect(const Rect.fromLTWH(15, 3, 6, 6))
      ..addRect(const Rect.fromLTWH(3, 15, 6, 6))
      ..moveTo(15, 15)
      ..lineTo(18, 15)
      ..lineTo(18, 18)
      ..lineTo(21, 18)
      ..lineTo(21, 21)
      ..moveTo(15, 18)
      ..lineTo(15, 21)
      ..lineTo(18, 21),
    Icons.sync_rounded: Path()
      ..moveTo(20, 7)
      ..arcToPoint(
        const Offset(6, 5),
        radius: const Radius.circular(8),
        clockwise: false,
      )
      ..lineTo(3, 8)
      ..moveTo(3, 3)
      ..lineTo(3, 8)
      ..lineTo(8, 8)
      ..moveTo(4, 17)
      ..arcToPoint(
        const Offset(18, 19),
        radius: const Radius.circular(8),
        clockwise: false,
      )
      ..lineTo(21, 16)
      ..moveTo(21, 21)
      ..lineTo(21, 16)
      ..lineTo(16, 16),
    Icons.close_rounded: Path()
      ..moveTo(6, 6)
      ..lineTo(18, 18)
      ..moveTo(18, 6)
      ..lineTo(6, 18),
    Icons.arrow_back_rounded: Path()
      ..moveTo(12, 5)
      ..lineTo(5, 12)
      ..lineTo(12, 19)
      ..moveTo(5, 12)
      ..lineTo(19, 12),
    Icons.arrow_forward_rounded: Path()
      ..moveTo(12, 5)
      ..lineTo(19, 12)
      ..lineTo(12, 19)
      ..moveTo(19, 12)
      ..lineTo(5, 12),
    Icons.merge_type_rounded: Path()
      ..moveTo(5, 4)
      ..lineTo(5, 8)
      ..cubicTo(5, 12, 12, 11, 12, 15)
      ..moveTo(19, 4)
      ..lineTo(19, 8)
      ..cubicTo(19, 12, 12, 11, 12, 15)
      ..lineTo(12, 20)
      ..moveTo(8, 16)
      ..lineTo(12, 20)
      ..lineTo(16, 16),
    Icons.drag_handle_rounded: Path()
      ..moveTo(7, 9)
      ..lineTo(17, 9)
      ..moveTo(7, 15)
      ..lineTo(17, 15),
    Icons.error_outline_rounded: Path()
      ..moveTo(12, 7)
      ..lineTo(12, 12)
      ..moveTo(12, 16)
      ..lineTo(12.01, 16)
      ..addOval(const Rect.fromLTWH(3, 3, 18, 18)),
    Icons.check_rounded: Path()
      ..moveTo(5, 12)
      ..lineTo(9, 16)
      ..lineTo(19, 6),
    Icons.laptop_windows_outlined: Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(4, 4, 16, 12),
          const Radius.circular(1),
        ),
      )
      ..moveTo(2, 19)
      ..lineTo(22, 19),
    Icons.smartphone_outlined: Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(6, 3, 12, 18),
          const Radius.circular(2),
        ),
      )
      ..moveTo(11, 18)
      ..lineTo(13, 18),
    Icons.vertical_split_outlined: Path()
      ..moveTo(9, 5)
      ..lineTo(4, 5)
      ..lineTo(4, 19)
      ..lineTo(9, 19)
      ..moveTo(15, 5)
      ..lineTo(20, 5)
      ..lineTo(20, 19)
      ..lineTo(15, 19)
      ..moveTo(12, 3)
      ..lineTo(12, 21),
    Icons.search_rounded: Path()
      ..addOval(const Rect.fromLTWH(4, 4, 12, 12))
      ..moveTo(15, 15)
      ..lineTo(20, 20),
    Icons.filter_list_rounded: Path()
      ..moveTo(4, 7)
      ..lineTo(20, 7)
      ..moveTo(7, 12)
      ..lineTo(17, 12)
      ..moveTo(10, 17)
      ..lineTo(14, 17),
    Icons.mouse_outlined: Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(7, 3, 10, 18),
          const Radius.circular(5),
        ),
      )
      ..moveTo(12, 7)
      ..lineTo(12, 11),
    Icons.description_outlined: Path()
      ..moveTo(6, 3)
      ..lineTo(14, 3)
      ..lineTo(18, 7)
      ..lineTo(18, 21)
      ..lineTo(6, 21)
      ..close()
      ..moveTo(14, 3)
      ..lineTo(14, 8)
      ..lineTo(18, 8)
      ..moveTo(9, 13)
      ..lineTo(15, 13)
      ..moveTo(9, 17)
      ..lineTo(15, 17),
    Icons.edit_outlined: Path()
      ..moveTo(14, 5)
      ..lineTo(19, 10)
      ..moveTo(4, 20)
      ..lineTo(9, 19)
      ..lineTo(21, 7)
      ..lineTo(17, 3)
      ..lineTo(5, 15)
      ..close(),
  };

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final path = _paths[icon];
    if (path != null) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DiffIconPainter oldDelegate) =>
      oldDelegate.icon != icon || oldDelegate.color != color;
}
