import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';

class SemanticTag extends StatelessWidget {
  final String label;
  final Color accentColor;
  final VoidCallback? onRemove;

  const SemanticTag({
    super.key,
    required this.label,
    required this.accentColor,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: accentColor.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '#$label',
            style: context.typography.bodySm.copyWith(
              color: accentColor,
              fontWeight: FontWeight.values[4], // font-medium
            ),
          ),
          if (onRemove != null) ...[
            const SizedBox(width: 4),
            GestureDetector(
              onTap: onRemove,
              child: Icon(Icons.close, size: 14, color: accentColor),
            ),
          ],
        ],
      ),
    );
  }
}
