# Pulse · Life OS

Pulse is a local-first planner for tasks, projects, goals, habits and notes. Plan your day on a dashboard, map a project on a canvas and keep its research alongside the work. Your data stays in SQLite and local files. No account or backend is required.

[Downloads](https://github.com/Chelovek7545/life_os/releases) · [What's new in 0.2.5](docs/releases/v0.2.5.md) · [Builds and signing](docs/release-builds.md)

![Pulse dashboard with a goal chain, today's tasks, habits and project canvases](docs/releases/v0.2.5/chains.png)

## Install Pulse

Choose a build from [GitHub Releases](https://github.com/Chelovek7545/life_os/releases). Windows x64 has a per-user installer and a ZIP. The macOS 12+ build is experimental and has no Apple notarization. On Android, keep any older test installation until you have verified a separate backup. The permanent release key cannot update an APK signed with a different key.

Check for updates in **Settings → About**. Windows and macOS also offer daily checks.

## Plan your work

- **Pulse** — choose up to three goals for the year, track progress and arrange widgets in saved layouts for wide and narrow screens.
- **Workspace** — combine panels into a custom workspace.
- **Tasks** — plan work on a timeline, in a weekly view or on a Kanban board. [Drag and drop](docs/task-drag-and-drop.md) to reschedule tasks, change status or move a task under another one.
- **Projects** — organize tasks and subprojects, track progress and [link files, notes and canvases](docs/project-resources.md) without duplicating them.
- **Library** — browse Markdown notes, [saved links](docs/link-library.md), images, spreadsheets and other files. Filter by tag or project, then open a note beside the results or in full screen.

## Map a project

Create a canvas from a project or start with an empty board. Use **+** on a card to create a child, or drag from it to connect existing cards. Group cards to show just the milestones, search with **Ctrl+F** or **⌘F** and save the view in the `.canvas` file. On Windows, paste files and images with **Ctrl+V**.

Connect goals with dashed arrows to define a sequence for that board. Open **Pulse → Goals → Chains** to follow a goal across boards or jump to its card.

![Creating a goal on a project canvas](docs/releases/v0.2.5/node.png)

[Canvas guide](docs/lifegraph-plugin.md) · [Canvas format and Obsidian](docs/obsidian-canvas.md)

## Write and connect notes

[Live Preview](docs/ui/markdown-live-preview.md) formats text as you type. Open the link tool with **Ctrl+K** or **⌘K** to link to another note, a local file or a saved URL. Moving notes inside Pulse updates local Markdown links. Open **Obsidian Vault** separately to browse a connected vault.

Use **Insert widget** to add a counter, water tracker or expense log, or import a `.widget` template. **Linked widgets** inserts a reading log with shared data across three cards. Open **Preview** to fill out forms and edit records. Save the note as Markdown to keep the cards and their data together. See the [widget guide](docs/widgets/README.md) and [instructions for AI assistants](docs/widgets/AI.md) in Russian.

![Editing an interview plan with linked notes and a checklist](docs/releases/v0.2.5/editor.png)

## Data and sync

The app stores structured data in SQLite. Markdown files, links, canvases and attachments live in the Pulse folder or a configured vault. Back up **both** the database and your files before upgrading.

In **Settings → Backups**, [export a full ZIP](docs/database-backups.md) to move your database, managed files and portable settings together. Store it privately because the archive is unencrypted. Copy external vaults and linked files separately. After importing, restart Pulse, verify the restored data and pair your devices again. Automatic pre-migration snapshots cover SQLite only.

To change the SQLite folder, open **Settings → Database**. If the destination already contains `tasks.sqlite`, you can replace it, save a copy alongside it or open that database. Restart Pulse to apply the choice. The original source stays available. Mobile devices offer app-accessible folders.

For optional [local device sync](docs/local-sync.md), install the same release on both devices, pair them from Pulse and choose the categories to exchange. When Markdown edits overlap, compare lines and keep either version or both.

## Run from source

Use Flutter 3.44.0 with Dart 3.12 and the toolchain for your target platform. The release workflow builds Windows x64, Android and macOS.

```sh
git clone https://github.com/Chelovek7545/life_os.git
cd life_os
flutter pub get --enforce-lockfile
dart run build_runner build
flutter run
```

### Optional modules

Pass a `--dart-define` for each module you want to change, then rebuild.

| Module | Build flag | Default |
| --- | --- | --- |
| [Local device sync](docs/local-sync.md) | `ENABLE_SYNC` | `true` |
| [Obsidian](docs/obsidian-canvas.md) | `ENABLE_OBSIDIAN` | `true` |
| Telegram bot | `ENABLE_TELEGRAM` | `false` |
| [Local MCP server](docs/agent-access.md) | `ENABLE_MCP` | `false` |
| [Local OpenVINO assistant](docs/local-assistant.md) | `ENABLE_ASSISTANT` | `false` |

```sh
flutter build windows --release
flutter build apk --debug --dart-define=ENABLE_TELEGRAM=true
```

The debug APK is written to `build/app/outputs/flutter-apk/app-debug.apk`. Release APKs require [Android signing configuration](docs/release-builds.md). For Telegram, enter the bot token and allowed user IDs in settings, then press **TG**. The MCP and OpenVINO guides cover their additional runtime requirements.

## Development

The [Pub workspace](docs/modular-architecture.md) separates public contracts, module logic and UI registrations in `packages/`. The app provides Drift storage and screen adapters in `lib/features/`. The [dependency container](lib/app/dependency_container.dart) wires them together. [Architecture tests](test/architecture/) check the module boundaries.

```sh
flutter analyze --no-pub
flutter test --no-pub
```

## License

All rights reserved. Not licensed for distribution without permission.
