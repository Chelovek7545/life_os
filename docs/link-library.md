# File-based link library

Library has a separate Links panel. It reads the physical `Links` directory next
to `Attachments` in the active Pulse storage. Folders, including empty ones, are
real directories. The panel offers list/gallery views, search, favorites,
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
