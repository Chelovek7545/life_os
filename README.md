# Pulse · Life OS

Pulse is a local-first planner for tasks, projects, goals, habits and notes. Plan your day on a dashboard, map a project on a canvas and keep its research alongside the work. Your data stays in SQLite and local files. No account or backend is required.

[Downloads](https://github.com/Chelovek7545/life_os/releases) · [What's new in 0.2.0 (Русский)](docs/releases/v0.2.0.md) · [Builds and signing](docs/release-builds.md)

![Pulse dashboard with annual goals, today's tasks, habits and project canvases](docs/releases/v0.2.0/pulse.png)

## Plan your work

- **Pulse** — choose up to three goals for the year, track progress and arrange widgets in saved layouts for wide and narrow screens.
- **Workspace** — combine panels into a custom workspace.
- **Tasks** — plan work on a timeline, in a weekly view or on a Kanban board. [Drag and drop](docs/task-drag-and-drop.md) to reschedule tasks, change status or move a task under another one.
- **Projects** — organize tasks and subprojects, track progress and [link files, notes and canvases](docs/project-resources.md) without duplicating them.
- **Library** — browse Markdown notes, [saved links](docs/link-library.md), images, spreadsheets and other files. Filter by tag or project, then open a note beside the results or in full screen.

## Map a project

Create a canvas from a project or start with an empty board. Use **+** on a card to create a child, or drag from it to connect existing cards. Group cards to show just the milestones, search with **Ctrl+F** or **⌘F** and save the view in the `.canvas` file. On Windows, paste files and images with **Ctrl+V**.

![Project canvas with filter groups](docs/releases/v0.2.0/filters.png)

[Canvas guide](docs/lifegraph-plugin.md) · [Canvas format and Obsidian](docs/obsidian-canvas.md)

## Data and sync

The app stores structured data in SQLite. Markdown files, links, canvases and attachments live in the Pulse folder or a configured vault. Back up **both** the database and your files before upgrading.

To change the SQLite folder, open **Settings → Database**. If the destination already contains `tasks.sqlite`, you can replace it, save a copy alongside it or open that database. Restart Pulse to apply the choice. The original source stays available. Mobile devices offer app-accessible folders.

For optional [local device sync](docs/local-sync.md), install the same release on both devices, pair them from Pulse and choose the categories to exchange. Version 0.2.0 uses sync format 17. When Markdown edits overlap, compare lines and keep either version or both.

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
flutter build apk --release
flutter build apk --release --dart-define=ENABLE_TELEGRAM=true
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`. For Telegram, enter the bot token and allowed user IDs in settings, then press **TG**. The MCP and OpenVINO guides cover their additional runtime requirements.

## Development

The [Pub workspace](docs/modular-architecture.md) separates public contracts, module logic and UI registrations in `packages/`. The app provides Drift storage and screen adapters in `lib/features/`. The [dependency container](lib/app/dependency_container.dart) wires them together. [Architecture tests](test/architecture/) check the module boundaries.

```sh
flutter analyze --no-pub
flutter test --no-pub
```

## License

All rights reserved. Not licensed for distribution without permission.
