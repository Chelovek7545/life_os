import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
import 'package:life_os/core/ui/canvas_attachment_preview.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:notes_api/notes_api.dart';
import 'package:resources_plugin/resources_plugin.dart' show ResourcesViewModel;

class CanvasAttachmentsPanel extends StatefulWidget {
  const CanvasAttachmentsPanel({super.key, required this.viewModel});
  final ResourcesViewModel viewModel;

  @override
  State<CanvasAttachmentsPanel> createState() => _CanvasAttachmentsPanelState();
}

class _CanvasAttachmentsPanelState extends State<CanvasAttachmentsPanel> {
  final _cache = CanvasAttachmentCache();
  String _query = '';
  CanvasAttachmentKind? _kind;

  @override
  void didUpdateWidget(CanvasAttachmentsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) _cache.clear();
  }

  @override
  void dispose() {
    _cache.dispose();
    super.dispose();
  }

  Future<void> _showPath(CanvasAttachment file) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(context.l10n.syncFieldPath),
      content: SelectableText(file.path),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: file.path));
            if (context.mounted) Navigator.of(context).pop();
          },
          child: Text(context.l10n.copyPath),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.close),
        ),
      ],
    ),
  );

  Future<void> _showFileMenu(CanvasAttachment file, Offset position) async {
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final point = overlay.globalToLocal(position);
    final show = await showMenu<bool>(
      context: context,
      position: RelativeRect.fromSize(point & Size.zero, overlay.size),
      items: [
        PopupMenuItem(value: true, child: Text(context.l10n.syncFieldPath)),
      ],
    );
    if (show == true && mounted) await _showPath(file);
  }

  @override
  Widget build(BuildContext context) {
    final model = widget.viewModel;
    final files = model.attachments
        .where(
          (file) =>
              (_kind == null || file.kind == _kind) &&
              file.name.toLowerCase().contains(_query.toLowerCase()),
        )
        .toList();
    final storage = model.attachmentsApi;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.borderGlass),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.perm_media_outlined,
                color: AppColors.primary,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  context.l10n.canvasFiles,
                  style: AppTypography.headlineLgMobile.copyWith(
                    fontFamilyFallback: const ['Inter'],
                  ),
                ),
              ),
              IconButton(
                tooltip: context.l10n.refreshNotes,
                onPressed: model.refreshAttachments,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            style: AppTypography.bodyMd,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: context.l10n.searchFiles,
              hintStyle: AppTypography.bodySm,
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: AppColors.inputGlass,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (kind, label) in [
                (null, context.l10n.allFiles),
                (CanvasAttachmentKind.image, context.l10n.canvasImages),
                (
                  CanvasAttachmentKind.spreadsheet,
                  context.l10n.canvasSpreadsheets,
                ),
                (
                  CanvasAttachmentKind.unsupported,
                  context.l10n.otherCanvasFiles,
                ),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _kind == kind,
                  onSelected: (_) => setState(() => _kind = kind),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (model.attachmentError != null)
            Text(
              model.attachmentError!,
              style: const TextStyle(color: AppColors.tertiary),
            )
          else if (files.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                model.attachments.isEmpty
                    ? context.l10n.noCanvasFiles
                    : context.l10n.noFilesFound,
                style: const TextStyle(color: AppColors.onSurfaceVariant),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = (constraints.maxWidth / 220).floor().clamp(
                  1,
                  5,
                );
                final width =
                    (constraints.maxWidth - (columns - 1) * 12) / columns;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final file in files)
                      SizedBox(
                        width: width,
                        child: Material(
                          color: AppColors.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: AppColors.borderGlass),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onSecondaryTapUp: (details) =>
                                _showFileMenu(file, details.globalPosition),
                            onLongPress: () => _showPath(file),
                            onTap: storage == null
                                ? null
                                : () => showCanvasAttachment(
                                    context,
                                    name: file.name,
                                    path: file.path,
                                    read: storage.readAttachment,
                                    linked: file.linked,
                                    cache: _cache,
                                    modifiedAt: file.modifiedAt,
                                  ),
                            child: Column(
                              children: [
                                SizedBox(
                                  height: 140,
                                  child: IgnorePointer(
                                    child: CanvasAttachmentPreview(
                                      key: ValueKey(file.path),
                                      path: file.path,
                                      read: storage!.readAttachment,
                                      linked: file.linked,
                                      cache: _cache,
                                      modifiedAt: file.modifiedAt,
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      Icon(
                                        switch (file.kind) {
                                          CanvasAttachmentKind.image =>
                                            Icons.image_outlined,
                                          CanvasAttachmentKind.spreadsheet =>
                                            Icons.table_chart_outlined,
                                          CanvasAttachmentKind.unsupported =>
                                            Icons.insert_drive_file_outlined,
                                        },
                                        size: 18,
                                        color: AppColors.primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Tooltip(
                                          message: file.linked
                                              ? file.path
                                              : file.name,
                                          child: Text(
                                            file.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}
