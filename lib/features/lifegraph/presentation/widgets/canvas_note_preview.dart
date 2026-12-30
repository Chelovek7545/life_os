import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:graph_canvas/graph_canvas.dart' show GraphCanvasLabel;
import 'package:path/path.dart' as p;

class CanvasNotePreview extends StatelessWidget {
  const CanvasNotePreview({super.key, required this.text, this.sourcePath});

  final String text;
  final String? sourcePath;

  @override
  Widget build(BuildContext context) {
    final body = TextStyle(
      color: context.colors.onSurface,
      fontSize: 13.5,
      height: 1.35,
    );
    if (text.isEmpty) {
      return Align(
        alignment: Alignment.topLeft,
        child: Text(
          GraphCanvasLabel.notePlaceholder.text(context),
          style: body.copyWith(
            color: context.colors.onSurfaceVariant.withValues(alpha: .7),
          ),
        ),
      );
    }
    return Markdown(
      data: text,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      imageDirectory: sourcePath == null
          ? null
          : Uri.directory(p.dirname(sourcePath!)).toString(),
      styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        p: body,
        h1: body.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
        h2: body.copyWith(fontSize: 18, fontWeight: FontWeight.w600),
        h3: body.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
        h4: body.copyWith(fontWeight: FontWeight.w600),
        h5: body.copyWith(fontWeight: FontWeight.w600),
        h6: body.copyWith(fontWeight: FontWeight.w600),
        a: body.copyWith(
          color: context.colors.primary,
          decoration: TextDecoration.underline,
        ),
        code: body.copyWith(
          fontFamily: 'JetBrainsMono',
          backgroundColor: context.colors.surfaceBright,
        ),
        codeblockPadding: const EdgeInsets.all(8),
        codeblockDecoration: BoxDecoration(
          color: context.colors.surfaceBright,
          borderRadius: BorderRadius.circular(4),
        ),
        checkbox: TextStyle(color: context.colors.primary),
        listBullet: body,
        listIndent: 18,
        tableBody: body,
        tableHead: body.copyWith(fontWeight: FontWeight.w600),
        tableBorder: TableBorder.all(color: context.colors.borderGlass),
        tableCellsPadding: const EdgeInsets.all(6),
        blockquote: body.copyWith(color: context.colors.onSurfaceVariant),
        blockquotePadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 6,
        ),
        blockquoteDecoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: context.colors.primary, width: 2),
          ),
          color: context.colors.primary.withValues(alpha: .05),
        ),
        blockSpacing: 8,
      ),
    );
  }
}
