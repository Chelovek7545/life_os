import 'package:flutter/material.dart';
import 'package:projects_api/projects_api.dart';
import 'package:resources_plugin/resources_plugin.dart';
import 'package:life_os/l10n/l10n.dart';
import 'project_resources_panel.dart';
import 'package:life_os/features/resources/presentation/resources_screen.dart'
    show openFileNoteEditor;

class ProjectNotesPanel extends StatelessWidget {
  const ProjectNotesPanel({
    super.key,
    required this.viewModel,
    required this.projects,
    required this.projectId,
    this.onOpenCanvas,
  });
  final ResourcesViewModel viewModel;
  final ProjectsQueries projects;
  final String projectId;
  final Future<void> Function(BuildContext, String)? onOpenCanvas;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) {
      if (viewModel.projectResources case final api?) {
        return ProjectResourcesPanel(
          api: api,
          projectId: projectId,
          attachments: viewModel.attachmentsApi,
          onOpenCanvas: onOpenCanvas,
          onOpenNote: (note) => openFileNoteEditor(
            context,
            viewModel,
            note.title,
            note.path,
            startEditing: true,
            projects: projects,
          ),
        );
      }
      final state = viewModel.graphMarkdownState;
      final notes = viewModel.notesForProject(projectId).toList()
        ..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
      return Column(
        children: [
          if (state.error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(context.l10n.markdownReadError(state.error!)),
            ),
          if (state.isLoading) const LinearProgressIndicator(),
          Expanded(
            child: notes.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        context.l10n.projectNoLinkedNotes,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.separated(
                    key: ValueKey('project.notes.$projectId'),
                    padding: const EdgeInsets.all(12),
                    itemCount: notes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final note = notes[index];
                      final metadata = viewModel.noteProperties(note);
                      return Card(
                        child: ListTile(
                          key: ValueKey(note.absolutePath),
                          leading: const Icon(Icons.description_outlined),
                          title: Text(note.title),
                          subtitle: Text(
                            [
                              note.relativePath,
                              if (metadata.tags.isNotEmpty)
                                metadata.tags.map((t) => '#$t').join(' '),
                            ].join('\n'),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => openFileNoteEditor(
                            context,
                            viewModel,
                            note.title,
                            note.absolutePath,
                            cachedContent: note.content,
                            startEditing: true,
                            projects: projects,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    },
  );
}
