# File-based link library

Library combines links, Markdown, optional Obsidian notes, stickers and attachments
in one gallery with shared search and All / Notes / Tables / Photo / Other / Links filters.
Notes includes Pulse Markdown and stickers; Other includes unsupported files.
Obsidian has a separate category after Other, with its own vault folders and the
same list/grid views. Its notes never enter All or Notes, even after loading.
The existing settings switch controls the visibility of this category.

The app's Obsidian plugin starts with only Pulse's managed Notes indexed; it does
not traverse the rest of the vault or subscribe to its directories. Selecting
Obsidian activates the optional `ObsidianLibraryApi` via ResourcesViewModel and
GraphStorageRepository. The category shows loading/errors, preserves navigation
away during loading and reuses the loaded catalog on return. Explicit Obsidian
import from a Canvas also activates the same catalog. Refresh before activation
still reads only managed Pulse data. Selecting Obsidian as Pulse's storage keeps
its Boards and managed Notes available at startup.

Loading and explicit refresh of the Obsidian category build an independent
read-only snapshot outside the file-operation queue. The snapshot excludes
managed Notes and merges their current state on publication, so edits, creates
and moves during loading are preserved. Requests coalesce; changing the vault
or stopping cancels stale work. Temporary scanning has no native directory
watch handles. Watchers are installed before a validation pass; external
changes invalidate the snapshot before it is committed.

The deferred reference journal is replayed one file at a time, yielding between
replacements so foreground operations can run. The journal is cleared only when
its complete replay and snapshot are still current; new moves are retained and
processed before publication. Managed-file loading indicators are independent
from Obsidian loading. Slow catalog reads never hold the shared mutation queue.

While the external catalog is inactive, moves rewrite managed Pulse references
immediately and append external Markdown remaps to the vault's hidden
`Backups/.reference-remaps.json` (inside the configured Pulse backups folder).
Opening Obsidian replays this journal against external notes, then clears it.
Managed Notes are excluded from replay so their outgoing paths are not rebased
twice. The journal survives a restart and does not use SharedPreferences or Drift.
Tags and projects filter all
resource types. Links are searchable by title, URL, description, path and tags,
including links in nested folders. Selecting a link opens its details in the same
right sidebar used by Markdown notes, without a modal layer. The folder button
opens the Links browser in that sidebar. Related notes replace the link details
with the note editor; switching from a dirty note checks unsaved changes first.
New links can also be created directly from the shared gallery.

The Markdown link dialog searches the saved Links collection by title, URL,
tags and relative path, including nested folders. Choosing a saved link inserts
`[title](pulse-link:<id>)`. The destination is the stable YAML ID of its `.link`
record. The caption is a cached title, refreshed from the library when the note
opens or the Links index changes. Reading mode resolves the current external URL.
Moving or renaming the `.link` file keeps the association. Missing or ambiguous
IDs display an unavailable message and are never rebound to a different URL.

Editing a bound link through the note's link button updates that same `.link`
record, preserving its other properties and optimistic concurrency check. The
dialog explains that title and URL changes affect all referencing notes. These
record edits are saved immediately through the existing Links repository and
sync. External title refreshes rebase the note's saved baseline, cursor and undo
history without creating text-edit undo steps or marking a clean note dirty.
Closed Markdown files retain their cached captions until a later note save, but
the ID resolves to the current record whenever opened in Pulse.

The selection menu also offers Save to Links for ordinary web addresses. Saving
creates or reuses a record and replaces that occurrence with its ID reference;
the note must then be saved normally. Legacy `.link` files without IDs receive
one when insertion is confirmed. Cancel leaves the record unchanged. Old plain
HTTP(S) Markdown remains unchanged until explicitly bound through the dialog.
Notes and Links use their existing file synchronization, with no protocol change.
External Markdown viewers can show the cached caption, but need Pulse to resolve
the `pulse-link` destination.

The insertion panel follows the dark framed reference design with Saved and Quick
tabs and an orange underline. Quick has icon fields, URL copy/open actions, a
Save to Links switch and a Tags dropdown. Saved contains the searchable link
list; choosing a record immediately inserts its ID reference and closes the panel.
There is no intermediate Quick step or Save confirmation. An ID is assigned to a
legacy record if needed; a failed write leaves Saved open for retry. There is no Recent tab.
Tags selected in Quick belong to the shared Links record. Adding a tag to a new
URL enables Save to Links. Existing metadata is preserved when only title or URL
changes. The panel scrolls within the available window and keyboard bounds,
keeps text and focus across resize, and supports enlarged text.
The panel is 560 dp wide at most, with compact 14 dp controls and smaller spacing.

Quick also offers Link to note and Link to file. The note chooser searches the
current Notes catalog and optional Obsidian catalog. The file chooser loads the
attachment catalog once and can use the native device picker. Selecting an item
inserts a normal Markdown destination with an encoded relative path from the
source note. Different filesystem volumes and drafts without a known absolute
directory use a file URI. No attachment is copied by this action. Saved web links
continue to use their separate ID reference format.

Preview clicks, the selection menu and Ctrl/Cmd-click in Live Preview open local
destinations. Library opens known notes in its editor after checking unsaved
changes, while other files use the platform file opener. The project note dialog
opens another known note above the current draft. Unsupported or unavailable
destinations report an error. External device file paths are local to that
device, and a native picker cache path may depend on the platform's persistence
behavior.

Renaming or moving notes, attachments and resource folders through Pulse updates
local Markdown destinations on disk in both configured Notes/Obsidian stores.
Moving the source note also rebases its outgoing relative paths. Inline links,
images, reference definitions and file URIs retain their labels, optional titles,
query strings and fragments. YAML, code, web URLs and `pulse-link` IDs are left
alone. Files in Backups and hidden directories are excluded. Writes compare the
original content before replacement and restore earlier Markdown edits if the
reference update fails. Overlapping storage roots process each file once.

Reference updates use the existing file catalog and a per-note cache of parsed
local targets. Normal moves read only moved notes, referrers and externally
changed files, rather than traversing the entire vault. Notes loaded by the
catalog populate this cache immediately; other Obsidian sources are indexed in
the explicitly opened Obsidian catalog with at most eight concurrent reads. This preparation
finishes before the catalog becomes ready, rather than holding the write queue
inside the first move after launch. Unchanged external sources reuse the cache
on later refreshes. Plain text without Markdown destination markers skips parsing.
File events invalidate the affected paths before a move, even during the watcher
debounce. Markdown-only watcher updates reread individual files instead of doing
another full scan. Explicit refresh and directory changes still rebuild the
catalog. Replacements retain their compare-and-swap and rollback checks.

Open editors rebase the draft, saved baseline, cursor and undo/redo history
without losing edits or adding an undo step. Saves queued during a rename also
receive the new paths. Open Canvas Markdown cards follow the same changes.
The result is persisted in ordinary Markdown, works after reopening and travels
through existing note sync, with no new database table or sync protocol.
Moves performed externally in Explorer or another editor are not inferred from
delete/create filesystem notifications. Use Pulse's move/rename actions for
automatic reference updates.

The resource browser uses the app's existing dark surfaces and orange accent,
the original note/file card designs, compact horizontal folder tiles, category
pills, breadcrumbs, back/forward/up history, sorting and
grid/list views. All is a flat recursive collection with no folder tiles. Individual
categories show immediate folders and files; search and metadata filters recurse
within the current folder. Search is retained when changing categories.

System Back, including the Android back gesture, follows the same location
history as the browser's Back button. It returns through folders and category
changes before allowing the application route to close. An open note or link
editor owns Back first, including its unsaved-change check, so closing the editor
does not also navigate the gallery. An inactive Resources tab does not intercept
Back from another screen. Folder history is kept when an editor closes.

The header stays pinned while cards scroll beneath its bottom gradient. Refresh,
sort, grid/list and tag/project filters share one toolbar with outlined surfaces.
On narrow screens categories scroll horizontally and sorting uses a compact icon.
The header is bounded to 68% of the viewport, with internal scrolling when enlarged
text needs more space; the gallery's outer top fade and overscroll stretch are disabled.
The header gradient matches Pulse's Canvases panel: a stationary layer behind the
transparent header, with its height plus 24 dp, surfaceDim alpha 1/.85/.48/0 and
stops 0/.35/.76/1. It stays constant while scrolling and reserves no blank space. The initial gap below
the toolbar is 10 dp. The list's bottom fade uses a color overlay rather than a
viewport-wide shader mask. HeaderGlass clips an 8 sigma grouped backdrop blur to
each translucent header control; a shared BackdropGroup combines sibling filters.
The app-wide blur setting enables/disables the effect without replacing control
state. The header has no opaque backing or repaint-boundary wrapper around these
filters. Folder height accounts for both text lines at the current text scale,
padding and borders. See [the implementation guide](ui/pinned-scroll-headers.md).
ScrollTooltipGuard removes tooltip portals before scrolling layout can clip their
anchors out of the semantics tree, preventing orphan AXTree updates on Windows.
Tooltips return after 150 ms of idle time; the catalog child is retained. The
resource semantics regression records incremental engine updates in grid/list
layouts at desktop and narrow widths, with accessibility enabled.

Folder counts are indexed in one pass. Stable Links snapshots do not notify the
UI again; Markdown source snapshots and library item descriptors are reused while
data and locale stay unchanged. A regression scrolls 100 folders backed by 1000
materials without rescanning their paths for newly visible folder tiles.

Right-click a folder (or long-press) to rename or delete it. The optional
`ResourceFolderManagementApi` supports Notes, Links and Attachments. Renaming
preserves nested files and empty folders, rewrites Canvas paths, related note
paths in `.link` metadata, project registrations and open editors. A failed
reference update restores the original folder. Collection roots and service
folders are protected, and name collisions never overwrite another directory.

Deleting requires confirmation and relocates the entire tree to
`Backups/ResourceFolders/.<uuid>/<name>` for recovery; the hidden UUID keeps saved
Markdown copies outside the note index. An open draft is checked before deleting
its folder. Native files use directory rename; Android SAF copies and verifies
bytes before removing sources. Directory watches are paused during the operation
to avoid Windows handle locks, then resumed and refreshed.

Notes, Links and Attachments keep separate physical roots. Photo, Tables and Other
share the Attachments directory tree and show only their respective file types.
The new-folder button creates a real directory in the current category; from All
it first asks which collection to use. The + menu creates notes, links or imports
files into the current folder. Link cards offer Move to folder. Notes retain their
existing movement actions and folder drop targets.

Link and attachment cards can be dragged onto folder tiles or breadcrumbs,
including the collection root, in grid and list views. Mouse dragging starts
immediately; touch uses a long press. Targets highlight on hover and reject moves
between physical collections or into the current directory.

The optional `CanvasAttachmentMoveApi` copies without overwriting an existing file,
remaps Canvas references and live graph sources, and updates registered project
file paths while preserving IDs and pins. It removes the original only after
successful updates and byte verification. A failure retains both copies for
recovery. External references use their separate `libraryPath`; moving them moves
only the `.pulse-link-*` metadata file, leaving the external file untouched.

`CanvasAttachmentFoldersApi` optionally adds a recursive directory snapshot,
folder creation and import into a selected directory. Existing providers only
implementing `CanvasAttachmentsApi` remain usable. Linked external files carry
their library directory separately from their source path. Empty directories are
listed and copied during a Pulse root change; symlink directories are not traversed.
The existing attachment sync transports nested file contents by basename/digest;
the receiver retains its own folder layout (new files arrive at its attachment
root). Empty directories and folder layout are local, without a protocol migration.

On wide screens, drag the sidebar's left edge to change its width, or double-click
to reset. Arrow keys and accessibility increase/decrease actions also resize it.
The minimum is 360 dp, with space reserved for the gallery. The chosen width is
shared by notes and links for the screen session and survives closing, reopening
and temporary window narrowing. Narrow windows use the full content width.

The note header's full-screen button opens the editor above the entire app,
including navigation, with a blocking backdrop. The button, Escape or Back restores
the previous panel without losing the draft, cursor or undo history. Closing the
note still checks unsaved changes. The expanded view accounts for the on-screen
keyboard and supports read-only notes.
Saving from the sidebar or its full-screen view keeps the note open and updates
the saved baseline. Further edits and undo/redo are compared with the last successful
save. Saving from the close confirmation completes the requested close or switch;
a failed write or a newer draft keeps the note open.
The editor owns the document controller across both surfaces. A transition detaches
the previous surface before mounting the next one after the frame, restoring scroll
positions. This avoids reparenting active tooltip/menu portals during layout; hovering
the full-screen button before clicking is covered by the regression test.

The Links browser reads the physical `Links` directory next to `Attachments` in
the active Pulse storage. Folders, including empty ones, are real directories.
The browser offers list/gallery views, search, favorites,
sorting, creation, editing, deletion, and moving files into folders (menu or
dragging onto a folder). Selecting a link opens its details on the right; closing
it returns the full width to the browser. Narrow panels show details in place.

Each resource is a UTF-8 `.link` file with a single YAML mapping:

```yaml
id: 54da54db-3ffa-4146-8388-2b08d1b94760
title: Research paper
url: https://example.com/paper
description: Reading material for the project
tags: [research, neuroscience]
projects: [project-uuid]
notes: [Research/Plan.md]
favorite: true
preview_image: https://example.com/preview.jpg
created: '2026-12-11T09:00:00.000Z'
modified: '2026-12-11T09:00:00.000Z'
```

Only `url` is required for manually created files; the title falls back to the
filename. The UI requires a title when creating a resource. Project references
are IDs in YAML and names in the UI. Note references use forward-slash paths
relative to the active Notes folder; moving a link does not change them. Renaming
or moving a Markdown note through Pulse updates matching references. Missing
notes are shown as unavailable rather than removed. A preview image is optional;
without one, details show a local domain/URL card. Websites are not scraped.

`notes_api` owns the data and storage contracts. `LinksRepository` owns scanning,
the in-memory index, file operations and filesystem subscriptions. It reuses
`VaultFiles`, including Android SAF. When a directory cannot supply filesystem
events, a three-second poll refreshes it. Unchanged sources reuse parsed metadata.
Malformed YAML remains listed as invalid data. Link updates use the original
source as a compare-and-swap token and preserve unknown YAML properties/comments.
No link content, metadata or favorites are placed in SharedPreferences or Drift.

`GraphStorageRepository` owns the repository lifetime and copies `.link` files
and their directory structure when switching Pulse roots. Existing conflicting
files cause the switch to fail rather than overwrite either version.
`ResourcesViewModel` exposes the API and combines note/link tag suggestions.
`LinksPanel` owns only transient presentation state and reuses the note properties
editor. `ProjectResourcesRepository` reads membership from YAML, exposes links in
project resources and removes only membership when a project is deleted. Canvas
generation includes a text card with the title and URL.

Sync v15 transfers complete UTF-8 `.link` files in the Notes category (`linkNote`
revisions). Tags, projects, relative note references, favorite, dates and unknown
YAML properties travel in the original text. Relative paths recreate the folder
tree; empty directories have no revision of their own. File identity in the
journal is the hash of the case-folded relative path, so a move creates a new
path and a tombstone for the old one. Repeated exchanges are idempotent.

`SyncLinkFiles` uses the existing external-file journal/checkpoint mechanism.
`LinksSyncFolder` holds the repository's write queue for the exchange and rejects
traversal, symbolic links, occupied paths and concurrent edits. Replaced/deleted
versions are copied to `Backups/Links` before changing the live file. Concurrent
offline changes stay as conflicts with both versions retained until the user
chooses a version. The payload limit is 1 MiB, including its JSON envelope.
Both devices need a build supporting protocol v15; prior v1–v14 revisions remain
readable. No database or link-file migration is required: existing files are
enrolled on the first enabled exchange.

The file's `favorite` flag is synchronized. Per-project resource pins for links
remain local and use a separate existing pin format. The properties block in the
link details has no internal scroll viewport or overscroll/fade effects; it grows
with its fields inside the details page.
