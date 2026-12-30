import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Shared surface for every resource type in the library.
class ResourceCard extends StatefulWidget {
  const ResourceCard({
    super.key,
    required this.title,
    required this.label,
    required this.icon,
    required this.modifiedAt,
    this.preview,
    this.subtitle = '',
    this.tags = const [],
    this.menu,
    this.onTap,
    this.onLongPress,
    this.onSecondaryTap,
    this.selected = false,
    this.list = false,
  });
  final String title, label, subtitle;
  final IconData icon;
  final DateTime modifiedAt;
  final Widget? preview, menu;
  final List<String> tags;
  final VoidCallback? onTap, onLongPress;
  final ValueChanged<Offset>? onSecondaryTap;
  final bool selected, list;
  @override
  State<ResourceCard> createState() => _ResourceCardState();
}

class _ResourceCardState extends State<ResourceCard> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final active = _hover || widget.selected;
    final date = widget.modifiedAt.millisecondsSinceEpoch == 0
        ? ''
        : DateFormat.MMMd(
            Localizations.localeOf(context).toLanguageTag(),
          ).add_Hm().format(widget.modifiedAt);
    final title = Text(
      widget.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: (context.colors.isDark
            ? const Color(0xFFF4F3F2)
            : context.colors.onSurface),
      ),
    );
    final caption = Text(
      widget.subtitle.isEmpty ? date : widget.subtitle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: (context.colors.isDark
            ? const Color(0xFFB5B2B2)
            : context.colors.onSurfaceVariant),
      ),
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: active
                ? context.colors.primaryContainer
                : context.colors.borderGlass,
          ),
          color: context.colors.surfaceContainerLow,
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
            onSecondaryTapUp: widget.onSecondaryTap == null
                ? null
                : (details) => widget.onSecondaryTap!(details.globalPosition),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: widget.list
                  ? Row(
                      children: [
                        Icon(
                          widget.icon,
                          color: context.colors.primary,
                          size: 28,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              title,
                              const SizedBox(height: 4),
                              caption,
                            ],
                          ),
                        ),
                        if (widget.menu != null) widget.menu!,
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: ClipRect(
                            child:
                                widget.preview ??
                                Center(
                                  child: Icon(
                                    widget.icon,
                                    size: 40,
                                    color: context.colors.primary,
                                  ),
                                ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              widget.icon,
                              size: 18,
                              color: context.colors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: title),
                            if (widget.menu != null)
                              SizedBox(
                                width: 32,
                                height: 32,
                                child: widget.menu!,
                              ),
                          ],
                        ),
                        if (widget.subtitle.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          caption,
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
