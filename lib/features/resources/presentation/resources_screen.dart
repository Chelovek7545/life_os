import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/core/ui/hierarchy/heirarchy_view.dart';
import 'package:life_os/core/ui/hierarchy/build_note_hierarchy.dart';
import 'package:notes_api/notes_api.dart';
import 'package:projects_api/projects_api.dart';
import 'package:path/path.dart' as p;
import 'widgets/markdown_note_editor.dart';
import 'widgets/markdown_notes_panel.dart';
import 'widgets/canvas_attachments_panel.dart';
import 'widgets/links_panel.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/markdown_note_dialog.dart';
import 'package:resources_plugin/resources_plugin.dart' show ResourcesViewModel;

class ResourcesScreen extends StatelessWidget {
  const ResourcesScreen({super.key, required this.viewModel, this.projects});
  final ResourcesViewModel viewModel;
  final ProjectsQueries? projects;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      viewModel,
      SettingsService.showLibraryObsidianVault,
    ]),
    builder: (context, _) {
      final showObsidian = SettingsService.showLibraryObsidianVault.value;
      final stickers = viewModel
          .getAllNotes()
          .where((note) => note.source == null)
          .toList();
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: CustomScrollView(
          scrollBehavior: const AppScrollBehavior(fadeExtent: 56),
          slivers: [
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.l10n.resourceNotes,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.refresh),
                        tooltip: context.l10n.refreshNotes,
                        onPressed: !viewModel.hasVault
                            ? null
                            : () async {
                                try {
                                  await viewModel.refreshVault();
                                } catch (_) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          context.l10n.vaultRefreshError,
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.l10n.librarySubtitle,
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 24),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final obsidian = _ObsidianNotesPanel(
                        viewModel: viewModel,
                        projects: projects,
                      );
                      final markdown = _MarkdownNotesPanel(
                        viewModel: viewModel,
                        projects: projects,
                      );
                      if (constraints.maxWidth >= 840) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (showObsidian) ...[
                              SizedBox(
                                width: (constraints.maxWidth * .26).clamp(
                                  240.0,
                                  300.0,
                                ),
                                child: obsidian,
                              ),
                              const SizedBox(width: 20),
                            ],
                            Expanded(child: markdown),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showObsidian) ...[
                            obsidian,
                            const SizedBox(height: 16),
                          ],
                          markdown,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 32),
                  if (viewModel.linksApi case final links?) ...[
                    LinksPanel(
                      api: links,
                      notes: viewModel.graphMarkdownState,
                      projects: projects,
                      tagSuggestions: () => viewModel.noteTags,
                      onOpenNote: (note) => openFileNoteEditor(
                        context, viewModel, note.title, note.absolutePath,
                        cachedContent: note.content, projects: projects,
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],
                  CanvasAttachmentsPanel(viewModel: viewModel),
                  const SizedBox(height: 32),
                  Text(
                    context.l10n.graphStickersAllSpheres,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
            if (stickers.isEmpty)
              SliverToBoxAdapter(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(context.l10n.noGraphStickers),
                  ),
                ),
              )
            else
              SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 420,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.35,
                ),
                itemCount: stickers.length,
                itemBuilder: (context, index) {
                  return Card(
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        stickers[index].text,
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  );
                },
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 8)),
          ],
        ),
      );
    },
  );
}

class _NotesPanel extends StatelessWidget {
  const _NotesPanel({
    required this.title,
    required this.icon,
    required this.child,
    this.path = '',
  });
  final String title;
  final IconData icon;
  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    //shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              if (path.isNotEmpty) ...[
                const SizedBox(height: 6),
                Tooltip(
                  message: path,
                  child: Text(
                    path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),
        SizedBox(height: 360, child: child),
      ],
    ),
  );
}

Widget _panelMessage(String text) => Padding(
  padding: const EdgeInsets.all(16),
  child: Align(alignment: Alignment.topLeft, child: Text(text)),
);

class _ObsidianNotesPanel extends StatelessWidget {
  const _ObsidianNotesPanel({required this.viewModel, this.projects});
  final ResourcesViewModel viewModel;
  final ProjectsQueries? projects;

  @override
  Widget build(BuildContext context) {
    final state = viewModel.obsidianState;
    final Widget content;
    if (state == null) {
      content = _panelMessage(context.l10n.vaultIntegrationDisabled);
    } else if (state.vaultPath.isEmpty) {
      content = _panelMessage(context.l10n.chooseObsidianVaultHelp);
    } else if (state.isLoading) {
      content = const Center(child: CircularProgressIndicator());
    } else if (state.error != null) {
      content = _panelMessage(context.l10n.obsidianReadError(state.error!));
    } else if (state.notes.isEmpty) {
      content = _panelMessage(context.l10n.noMarkdownInObsidian);
    } else {
      content = HierarchyColumn(
        height: 360,
        nodes: buildVaultHierarchy(state.notes),
        emptyText: context.l10n.emptyVault,
        onNodeTap: (node) {
          if (node.data case final VaultNote note) {
            openFileNoteEditor(
              context,
              viewModel,
              note.title,
              note.absolutePath,
              projects: projects,
            );
          }
        },
      );
    }
    return _NotesPanel(
      title: context.l10n.obsidianVault,
      icon: Icons.account_tree_outlined,
      path: state?.vaultPath ?? '',
      child: content,
    );
  }
}

class _MarkdownNotesPanel extends StatelessWidget {
  const _MarkdownNotesPanel({required this.viewModel, this.projects});
  final ResourcesViewModel viewModel;
  final ProjectsQueries? projects;

  @override
  Widget build(BuildContext context) => MarkdownNotesPanel(
    projects: projects,
    key: ValueKey(viewModel.graphMarkdownState.vaultPath),
    state: viewModel.graphMarkdownState,
    onRename: viewModel.canRenameMarkdown ? viewModel.renameMarkdownNote : null,
    onDelete: viewModel.canDeleteMarkdown
        ? (note) => viewModel.deleteMarkdownNote(note.absolutePath)
        : null,
    onCreateFolder: viewModel.canOrganizeMarkdown
        ? viewModel.createMarkdownFolder
        : null,
    onMove: viewModel.canOrganizeMarkdown ? viewModel.moveMarkdownNote : null,
    onOpen: (note, {required editing}) => openFileNoteEditor(
      context,
      viewModel,
      p.basenameWithoutExtension(note.absolutePath),
      note.absolutePath,
      cachedContent: note.content,
      startEditing: editing,
      projects: projects,
    ),
    onCreate: viewModel.canCreateMarkdown
        ? (directory) => showMarkdownNoteDialog(
            context,
            titleExists: (title) =>
                viewModel.markdownNoteTitleExistsInFolder(directory, title),
            onSave: (value) => viewModel.createMarkdownNote(
              value.title,
              value.text,
              directory: directory,
            ),
          )
        : null,
  );
}

Future<void> openFileNoteEditor(
  BuildContext context,
  ResourcesViewModel viewModel,
  String title,
  String path, {
  String? cachedContent,
  bool startEditing = false,
  ProjectsQueries? projects,
}) async {
  String content;
  var readOnly = false;
  try {
    content = await viewModel.readNoteContent(path);
  } catch (error) {
    if (!context.mounted) return;
    if (cachedContent == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.noteOpenError(error.toString()))),
      );
      return;
    }
    content = cachedContent;
    readOnly = true;
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => MarkdownNoteEditor(
      title: title,
      path: path,
      initialContent: content,
      modifiedAt: viewModel.vaultNotes
          .where((note) => p.equals(note.absolutePath, path))
          .firstOrNull
          ?.modifiedAt,
      startEditing: startEditing,
      tagSuggestions: () => viewModel.noteTags,
      projects: projects,
      onRename: readOnly || !viewModel.canRenameMarkdown
          ? null
          : viewModel.renameMarkdownNote,
      onSave: readOnly ? null : viewModel.updateNoteContent,
    ),
  );
}
