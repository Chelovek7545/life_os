import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:life_os/core/theme/app_menu_styles.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:path/path.dart' as p;
import 'package:notes_api/notes_api.dart';
import 'package:uuid/uuid.dart';
import 'package:url_launcher/url_launcher.dart';
import 'markdown_saved_reference.dart';
import 'markdown_local_link_picker.dart';

typedef MarkdownLinkInput = ({
  String label,
  String address,
  String? referenceId,
});

Future<MarkdownLinkInput?> showMarkdownLinkDialog(
  BuildContext context, {
  required bool image,
  required String initialLabel,
  String initialAddress = '',
  LinksLibraryApi? links,
  bool saveOnly = false,
  String? initialReferenceId,
  List<VaultNote> Function()? noteSuggestions,
  Future<List<CanvasAttachment>> Function()? fileSuggestions,
  String notePath = '',
}) => showDialog<MarkdownLinkInput>(
  context: context,
  barrierDismissible: false,
  builder: (_) => ScrollConfiguration(
    behavior: const AppScrollBehavior(
      fadeStart: false,
      fadeEnd: false,
      stretchOverscroll: false,
    ),
    child: _MarkdownLinkDialog(
      image: image,
      initialLabel: initialLabel,
      initialAddress: initialAddress,
      links: links,
      saveOnly: saveOnly,
      initialReferenceId: initialReferenceId,
      noteSuggestions: noteSuggestions,
      fileSuggestions: fileSuggestions,
      notePath: notePath,
    ),
  ),
);

class _MarkdownLinkDialog extends StatefulWidget {
  const _MarkdownLinkDialog({
    required this.image,
    required this.initialLabel,
    required this.initialAddress,
    required this.links,
    required this.saveOnly,
    required this.initialReferenceId,
    required this.noteSuggestions,
    required this.fileSuggestions,
    required this.notePath,
  });
  final bool image;
  final String initialLabel;
  final String initialAddress;
  final LinksLibraryApi? links;
  final bool saveOnly;
  final String? initialReferenceId;
  final List<VaultNote> Function()? noteSuggestions;
  final Future<List<CanvasAttachment>> Function()? fileSuggestions;
  final String notePath;
  @override
  State<_MarkdownLinkDialog> createState() => _MarkdownLinkDialogState();
}

class _MarkdownLinkDialogState extends State<_MarkdownLinkDialog> {
  late final _label = TextEditingController(text: widget.initialLabel);
  late final _address = TextEditingController(text: widget.initialAddress);
  final _search = TextEditingController();
  final _tagInput = TextEditingController();
  final _tags = <String>{};
  bool _tagsChanged = false, _copied = false;
  late final _stream = widget.links?.watchLinks();
  bool _invalid = false;
  bool _choosing = false, _bookmark = false, _saving = false;
  String? _error;
  LinkNote? _reference;
  bool _missingReference = false;
  TextStyle get _bodyText => context.typography.bodySm.copyWith(
    fontSize: 14,
    color: context.colors.onSurface,
  );
  @override
  void initState() {
    super.initState();
    final id = widget.initialReferenceId;
    if (id != null) {
      _reference = widget.links == null
          ? null
          : resolveSavedLink(widget.links!.linksState, id);
      _missingReference = _reference == null;
      if (_reference?.metadata case final metadata?) {
        _label.text = metadata.title;
        _address.text = metadata.url;
        _tags.addAll(metadata.tags);
      }
    }
  }

  @override
  void dispose() {
    _label.dispose();
    _address.dispose();
    _search.dispose();
    _tagInput.dispose();
    super.dispose();
  }

  String _urlKey(String address) {
    final uri = Uri.tryParse(address.trim());
    return uri == null
        ? address.trim()
        : uri
              .replace(
                pathSegments: uri.pathSegments.isEmpty
                    ? ['']
                    : uri.pathSegments,
              )
              .toString();
  }

  bool _alreadySaved(LinksState state) => state.links.any(
    (link) =>
        link.metadata != null &&
        _urlKey(link.metadata!.url) == _urlKey(_address.text),
  );

  Future<void> _insertSaved(LinkNote link) async {
    if (_saving) return;
    final metadata = link.metadata;
    if (metadata == null) return;
    setState(() {
      _reference = link;
      _missingReference = false;
      _address.text = metadata.url;
      _label.text = metadata.title;
      _tags.clear();
      _tags.addAll(metadata.tags);
      _tagsChanged = false;
      _invalid = false;
      _error = null;
    });
    await _save();
  }

  Future<void> _insertLocal(bool notes) async {
    final selected = await showMarkdownLocalLinkPicker(
      context,
      notes: notes,
      noteSuggestions: widget.noteSuggestions,
      fileSuggestions: widget.fileSuggestions,
    );
    if (selected == null || !mounted) return;
    Navigator.pop(context, (
      label: _label.text.trim().isEmpty ? selected.label : _label.text,
      address: localMarkdownAddress(selected.path, widget.notePath),
      referenceId: null,
    ));
  }

  Future<void> _save() async {
    if (_saving || _missingReference) return;
    final address = _address.text.trim();
    if (address.isEmpty ||
        (!p.isAbsolute(address) && Uri.tryParse(address) == null)) {
      setState(() => _invalid = true);
      return;
    }
    var label = _label.text.trim().isEmpty && !widget.image
        ? address
        : _label.text;
    String? referenceId;
    if (widget.links != null &&
        (_reference != null ||
            _bookmark ||
            widget.saveOnly ||
            _alreadySaved(widget.links!.linksState))) {
      if (!LinkMetadata.validUrl(address)) {
        setState(() => _invalid = true);
        return;
      }
      setState(() {
        _saving = true;
        _error = null;
      });
      try {
        final api = widget.links!;
        if (api.linksState.rootPath.isEmpty) {
          throw StateError('Links storage is unavailable');
        }
        LinkNote? link = _reference;
        if (link != null) {
          final metadata = link.metadata!;
          if (!api.linksState.links.any((entry) => entry.path == link!.path)) {
            throw StateError('Saved link was removed');
          }
          if (metadata.title != label ||
              metadata.url != address ||
              metadata.id.isEmpty ||
              _tagsChanged) {
            link = await api.updateLink(
              link,
              metadata.copyWith(
                id: metadata.id.isEmpty ? const Uuid().v4() : metadata.id,
                title: label,
                url: address,
                tags: _tagsChanged ? _tags.toList() : metadata.tags,
              ),
            );
          }
        } else {
          link = api.linksState.links
              .where(
                (entry) =>
                    entry.metadata != null &&
                    _urlKey(entry.metadata!.url) == _urlKey(address),
              )
              .firstOrNull;
          if (link == null) {
            link = await api.createLink(
              api.linksState.rootPath,
              LinkMetadata(
                id: const Uuid().v4(),
                title: label,
                url: address,
                tags: _tags.toList(),
              ),
            );
          } else if (link.metadata!.id.isEmpty || _tagsChanged) {
            link = await api.updateLink(
              link,
              link.metadata!.copyWith(
                id: link.metadata!.id.isEmpty
                    ? const Uuid().v4()
                    : link.metadata!.id,
                tags: {...link.metadata!.tags, ..._tags}.toList(),
              ),
            );
          }
        }
        referenceId = link.metadata!.id;
        if (referenceId.isEmpty) throw StateError('Saved link has no identity');
        label = link.metadata!.title.isEmpty
            ? link.metadata!.url
            : link.metadata!.title;
      } catch (_) {
        if (mounted) {
          setState(() {
            _saving = false;
            _error = context.l10n.linkSaveError;
          });
        }
        return;
      }
      if (!mounted) return;
    }
    Navigator.pop(context, (
      label: label,
      address: address,
      referenceId: referenceId,
    ));
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<LinksState>(
    stream: _stream,
    initialData: widget.links?.linksState,
    builder: (context, snapshot) =>
        _dialog(context, snapshot.data ?? LinksState()),
  );

  Widget _dialog(BuildContext context, LinksState state) {
    final compact = MediaQuery.sizeOf(context).width < 560;
    final padding = compact ? 16.0 : 24.0;
    final title = widget.initialReferenceId != null
        ? context.l10n.linkEdit
        : widget.saveOnly
        ? context.l10n.noteSaveLinkToLibrary
        : widget.image
        ? context.l10n.noteInsertImage
        : context.l10n.noteInsertLink;
    return PopScope(
      canPop: !_saving,
      child: Dialog(
        key: const ValueKey('note-link-dialog'),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Container(
          width: 560,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: context.colors.inputBorderGlass),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                context.colors.surfaceBright,
                context.colors.surfaceContainerLow,
                context.colors.surface,
              ],
            ),
          ),
          padding: EdgeInsets.all(padding),
          child: Material(
            type: MaterialType.transparency,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: context.typography.headlineLgMobile.copyWith(
                            color: context.colors.onSurface,
                            fontSize: compact ? 22 : 24,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton(
                        key: const ValueKey('note-link-close'),
                        tooltip: context.l10n.close,
                        onPressed: _saving
                            ? null
                            : () => Navigator.pop(context),
                        style: IconButton.styleFrom(
                          backgroundColor: context.colors.surfaceGlass,
                          foregroundColor: context.colors.onSurface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: context.colors.borderGlass),
                          ),
                        ),
                        icon: const Icon(Icons.close, size: 22),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (!widget.image && !widget.saveOnly) ...[
                    DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: context.colors.borderGlass),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _tab(
                              context.l10n.noteLinkSavedTab,
                              Icons.bookmark_border,
                              selected: _choosing,
                              key: const ValueKey('note-link-library'),
                              onPressed: widget.links == null || _saving
                                  ? null
                                  : () => setState(() => _choosing = true),
                            ),
                          ),
                          Expanded(
                            child: _tab(
                              context.l10n.noteLinkQuick,
                              Icons.grid_view_outlined,
                              selected: !_choosing,
                              key: const ValueKey('note-link-quick'),
                              onPressed: _saving
                                  ? null
                                  : () => setState(() => _choosing = false),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                  _body(state),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _error!,
                        style: context.typography.bodySm.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),
                  _footer(state),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(LinksState state) => _choosing
      ? SizedBox(
          height: 280,
          child: Column(
            children: [
              TextField(
                key: const ValueKey('note-link-search'),
                controller: _search,
                style: _bodyText,
                decoration: _field(context.l10n.linkSearch, Icons.search),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Expanded(child: _catalog(state)),
            ],
          ),
        )
      : _quick(state);

  Widget _tab(
    String label,
    IconData icon, {
    required bool selected,
    required Key key,
    required VoidCallback? onPressed,
  }) => Semantics(
    selected: selected,
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            width: 2,
            color: selected
                ? context.colors.primaryContainer
                : Colors.transparent,
          ),
        ),
      ),
      child: TextButton.icon(
        key: key,
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: selected
              ? context.colors.onSurface
              : context.colors.onSurfaceVariant.withValues(alpha: .65),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: _bodyText.copyWith(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
        icon: Icon(icon, size: 22),
        label: Text(label),
      ),
    ),
  );

  InputDecoration _field(
    String hint,
    IconData icon, {
    Widget? suffix,
    String? error,
  }) => InputDecoration(
    hintText: hint,
    hintStyle: _bodyText.copyWith(
      color: context.colors.onSurface.withValues(alpha: .4),
    ),
    filled: true,
    fillColor: context.colors.inputGlass,
    prefixIcon: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Icon(
        icon,
        size: 22,
        color: context.colors.onSurface.withValues(alpha: .7),
      ),
    ),
    prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
    suffixIcon: suffix,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: context.colors.inputBorderGlass),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: context.colors.inputBorderGlass),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: context.colors.primaryContainer),
    ),
    errorText: error,
  );

  Widget _quick(LinksState state) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_reference != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            context.l10n.noteSharedLinkHint,
            style: context.typography.bodySm,
          ),
        ),
      if (_missingReference)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            context.l10n.noteSavedLinkUnavailable,
            style: context.typography.bodySm,
          ),
        ),
      TextField(
        key: const ValueKey('note-link-label'),
        controller: _label,
        enabled: !_saving,
        style: _bodyText,
        decoration: _field(context.l10n.noteLinkLabel, Icons.sell_outlined),
      ),
      if (!widget.image && !widget.saveOnly)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (widget.noteSuggestions != null)
                OutlinedButton.icon(
                  key: const ValueKey('note-link-choose-note'),
                  onPressed: _saving ? null : () => _insertLocal(true),
                  style: _neutralButton,
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: Text(context.l10n.noteChooseNoteLink),
                ),
              OutlinedButton.icon(
                key: const ValueKey('note-link-choose-file'),
                onPressed: _saving ? null : () => _insertLocal(false),
                style: _neutralButton,
                icon: const Icon(Icons.attach_file, size: 18),
                label: Text(context.l10n.noteChooseFileLink),
              ),
            ],
          ),
        ),
      const SizedBox(height: 20),
      TextField(
        key: const ValueKey('note-link-address'),
        controller: _address,
        enabled: !_saving,
        autofocus: true,
        style: _bodyText,
        decoration: _field(
          widget.image ? context.l10n.noteImageAddress : 'https://',
          Icons.link,
          error: _invalid ? context.l10n.noteInvalidAddress : null,
          suffix: Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  key: const ValueKey('note-link-copy'),
                  tooltip: context.l10n.linkCopy,
                  onPressed: _saving || _address.text.trim().isEmpty
                      ? null
                      : () async {
                          await Clipboard.setData(
                            ClipboardData(text: _address.text.trim()),
                          );
                          if (mounted) setState(() => _copied = true);
                        },
                  icon: Icon(
                    _copied ? Icons.check : Icons.copy_outlined,
                    size: 20,
                  ),
                ),
                Container(
                  width: 1,
                  height: 22,
                  color: context.colors.borderGlass,
                ),
                IconButton(
                  key: const ValueKey('note-link-open'),
                  tooltip: context.l10n.linkOpen,
                  onPressed:
                      _saving || !LinkMetadata.validUrl(_address.text.trim())
                      ? null
                      : _openAddress,
                  icon: const Icon(Icons.open_in_new, size: 20),
                ),
              ],
            ),
          ),
        ),
        onChanged: (_) => setState(() {
          _invalid = false;
          _error = null;
          _copied = false;
        }),
        onSubmitted: (_) => _save(),
      ),
      if (widget.links != null &&
          !widget.image &&
          !widget.saveOnly &&
          state.rootPath.isNotEmpty) ...[
        const SizedBox(height: 20),
        Material(
          color: context.colors.inputGlass,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: context.colors.inputBorderGlass),
          ),
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile.adaptive(
            key: const ValueKey('note-link-save-to-library'),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 6,
            ),
            secondary: Icon(
              _reference != null || _alreadySaved(state)
                  ? Icons.bookmark
                  : Icons.bookmark_add_outlined,
              color: context.colors.onSurface,
            ),
            title: Text(
              _reference != null || _alreadySaved(state)
                  ? context.l10n.noteLinkAlreadySaved
                  : context.l10n.noteSaveLinkToLibrary,
              style: _bodyText,
            ),
            activeThumbColor: context.colors.primaryContainer,
            value: _reference != null || _alreadySaved(state) || _bookmark,
            onChanged: _saving || _reference != null || _alreadySaved(state)
                ? null
                : (value) => setState(() => _bookmark = value),
          ),
        ),
      ],
      if (_tags.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _tags
                .map(
                  (tag) => Chip(
                    label: Text('# $tag', style: context.typography.bodySm),
                    deleteIcon: const Icon(Icons.close, size: 16),
                    onDeleted: _saving ? null : () => _toggleTag(tag),
                    backgroundColor: context.colors.surfaceGlass,
                    side: BorderSide(color: context.colors.borderGlass),
                    visualDensity: VisualDensity.compact,
                  ),
                )
                .toList(),
          ),
        ),
    ],
  );

  Future<void> _openAddress() async {
    try {
      final opened = await launchUrl(
        Uri.parse(_address.text.trim()),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        setState(() => _error = context.l10n.noteLinkOpenError);
      }
    } catch (_) {
      if (mounted) setState(() => _error = context.l10n.noteLinkOpenError);
    }
  }

  void _toggleTag(String tag) {
    setState(() {
      if (!_tags.remove(tag)) _tags.add(tag);
      _tagsChanged = true;
      if (_reference == null && _tags.isNotEmpty) _bookmark = true;
    });
  }

  void _addTags(String value) {
    final tags = value
        .split(RegExp(r'[,\s]+'))
        .map((tag) => tag.replaceFirst(RegExp(r'^#'), ''))
        .where((tag) => tag.isNotEmpty);
    setState(() {
      _tags.addAll(tags);
      _tagsChanged = true;
      if (_reference == null && _tags.isNotEmpty) _bookmark = true;
    });
    _tagInput.clear();
  }

  Widget _tagMenu(LinksState state) {
    final tags =
        {...state.tags, ..._tags}
            .where(
              (tag) => tag.toLowerCase().contains(_tagInput.text.toLowerCase()),
            )
            .toList()
          ..sort();
    return MenuAnchor(
      style: AppMenuStyles.dropdownFor(context.colors),
      menuChildren: [
        SizedBox(
          width: 240,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              key: const ValueKey('note-link-tag-input'),
              controller: _tagInput,
              style: context.typography.bodySm,
              decoration: InputDecoration(
                hintText: context.l10n.noteAddTags,
                suffixIcon: IconButton(
                  tooltip: context.l10n.noteAddTags,
                  onPressed: () => _addTags(_tagInput.text),
                  icon: const Icon(Icons.add, size: 18),
                ),
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: _addTags,
            ),
          ),
        ),
        for (final tag in tags.take(12))
          CheckboxMenuButton(
            value: _tags.contains(tag),
            closeOnActivate: false,
            onChanged: (_) => _toggleTag(tag),
            child: Text(tag, style: context.typography.bodySm),
          ),
      ],
      builder: (context, controller, _) => OutlinedButton.icon(
        key: const ValueKey('note-link-tags'),
        onPressed:
            _saving ||
                _choosing ||
                widget.image ||
                widget.links == null ||
                state.rootPath.isEmpty
            ? null
            : () => controller.isOpen ? controller.close() : controller.open(),
        style: _neutralButton,
        icon: const Icon(Icons.sell_outlined, size: 18),
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.l10n.noteTagsLabel),
            const SizedBox(width: 8),
            const Icon(Icons.expand_more, size: 18),
          ],
        ),
      ),
    );
  }

  ButtonStyle get _neutralButton => OutlinedButton.styleFrom(
    foregroundColor: context.colors.onSurface,
    backgroundColor: context.colors.surfaceGlass,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    side: BorderSide(color: context.colors.inputBorderGlass),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    textStyle: _bodyText,
  );

  Widget _footer(LinksState state) => LayoutBuilder(
    builder: (context, constraints) {
      final tags = _tagMenu(state);
      final cancel = OutlinedButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        style: _neutralButton,
        child: Text(context.l10n.cancel),
      );
      final save = FilledButton.icon(
        key: const ValueKey('note-link-confirm'),
        onPressed: _choosing || _saving || _missingReference ? null : _save,
        style: FilledButton.styleFrom(
          backgroundColor: context.colors.accentFill,
          foregroundColor: context.colors.isDark
              ? context.colors.surfaceDim
              : context.colors.onAccentFill,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: _bodyText.copyWith(fontWeight: FontWeight.w600),
        ),
        icon: _saving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.check, size: 22),
        label: Text(
          _saving ? context.l10n.savingInProgress : context.l10n.save,
        ),
      );
      if (_choosing) {
        return Align(alignment: Alignment.centerRight, child: cancel);
      }
      final roomy =
          constraints.maxWidth >=
          500 * (MediaQuery.textScalerOf(context).scale(14) / 14);
      if (roomy) {
        return Row(
          children: [
            if (!widget.image) tags,
            const Spacer(),
            cancel,
            const SizedBox(width: 12),
            save,
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!widget.image)
            Align(alignment: Alignment.centerLeft, child: tags),
          if (!widget.image) const SizedBox(height: 12),
          OverflowBar(
            spacing: 12,
            overflowSpacing: 8,
            alignment: MainAxisAlignment.end,
            children: [cancel, save],
          ),
        ],
      );
    },
  );
  Widget _catalog(LinksState state) {
    final query = _search.text.trim().toLowerCase();
    final links = state.links.where((link) {
      final data = link.metadata;
      return data != null &&
          '${data.title} ${data.url} ${data.tags.join(' ')} ${link.relativePath}'
              .toLowerCase()
              .contains(query);
    }).toList();
    if (state.loading) return const Center(child: CircularProgressIndicator());
    if (state.error != null) {
      return Center(child: Text(context.l10n.linkSaveError));
    }
    if (links.isEmpty) {
      return Center(
        child: Text(
          query.isEmpty
              ? context.l10n.linkEmpty
              : context.l10n.noteNoMatchingLinks,
        ),
      );
    }
    return ListView.separated(
      itemCount: links.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, index) {
        final link = links[index];
        final data = link.metadata!;
        return Material(
          color: _reference?.path == link.path
              ? context.colors.primaryContainer.withValues(alpha: .08)
              : context.colors.inputGlass,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: _reference?.path == link.path
                  ? context.colors.primary.withValues(alpha: .4)
                  : context.colors.borderGlass,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            key: ValueKey(('note-saved-link', link.path)),
            leading: Icon(
              data.favorite ? Icons.star_rounded : Icons.link,
              color: context.colors.primary,
            ),
            trailing: _reference?.path == link.path
                ? Icon(Icons.check, color: context.colors.primary, size: 18)
                : null,
            title: Text(
              data.title.isEmpty ? data.url : data.title,
              style: _bodyText.copyWith(fontWeight: FontWeight.w600),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${data.url}\n${link.relativePath}',
              style: context.typography.bodySm.copyWith(
                color: context.colors.onSurface.withValues(alpha: .55),
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            isThreeLine: true,
            onTap: _saving ? null : () => _insertSaved(link),
          ),
        );
      },
    );
  }
}
