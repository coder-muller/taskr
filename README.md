<p align="center">
  <img src="docs/icon.png" width="128" alt="Taskr icon: a glowing check on a graphite square">
</p>

<h1 align="center">Taskr</h1>

<p align="center">A small, native to-do app for macOS. Quiet, fast and entirely on your Mac.</p>

<p align="center">
  <img src="docs/dark.png" width="720" alt="Taskr in dark mode: lists in the sidebar and a list of tasks with image attachments">
</p>

Keep different kinds of to-dos in separate **lists**, check them off, drag them into the order you want, attach images or videos, and find anything with ⌘K. No account, no sync, no tracking: everything is saved on your Mac.

## Features

- **Lists** with their own icon and color, in a sidebar you can resize or hide with ⌘B.
- **Tasks** you add from the bottom bar (⌘N), edit in place, check off, reorder by dragging and filter by All, Open or Done.
- **Attachments:** drop images or videos on a task, or anywhere else on the list to start a new task with them. Click a thumbnail for Quick Look.
- **Search** across one list or all of them from a ⌘K palette.
- **Tidy up on its own:** completed tasks can be deleted after 1, 7 or 30 days, or never.
- **Light, dark or System** appearance, and text size with ⌘+ and ⌘−.
- A short **welcome tour** on first launch (Help → Show Welcome to see it again).

<p align="center">
  <img src="docs/search.png" width="360" alt="The ⌘K search palette over the task list">
  <img src="docs/light.png" width="360" alt="Taskr in light mode">
</p>

## Requirements

- macOS 26 or later on Apple silicon

## Install

Download `Taskr-v<version>.zip` from the [latest release](https://github.com/coder-muller/taskr/releases/latest), unzip it and move `Taskr.app` to `/Applications`.

Taskr isn't notarized by Apple, so macOS blocks it the first time you open it. To allow it:

1. Open the app once and close the warning.
2. Go to System Settings → Privacy & Security, scroll down and click **Open Anyway** next to Taskr.

Or remove the download flag from Terminal:

```bash
xattr -dr com.apple.quarantine /Applications/Taskr.app
```

### Build from source

You'll need the Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/coder-muller/taskr.git
cd taskr
./build.sh install
```

This builds the app, copies it to `/Applications` and opens it. Other commands:

```bash
./build.sh         # build only, into build/Taskr.app
./build.sh run     # build and open without installing
./build.sh clean   # delete build/
```

## Shortcuts

| Keys | Action |
| --- | --- |
| ⌘N | New task |
| ⇧⌘N | New list |
| ⌘K | Search |
| ⌘B | Show or hide the sidebar |
| ⌘+ ⌘− ⌘0 | Text size |
| ⌘, | Settings |
| Delete | Delete the selected tasks |

## Your data

Lists and tasks live in `~/Library/Application Support/com.guilherme.taskr/data.json`. Attachments are copied next to it, in `Attachments/`, so they stay even if you move or delete the originals (Settings → Tasks → Show Attachments in Finder). Back up that folder to keep everything.

## How it works

Taskr is SwiftUI in Swift 6, built with `swiftc` from a shell script, with no Xcode project and no dependencies. The binary is about 770 KB.

It stays light on purpose: saving is debounced and written off the main thread, thumbnails come from Quick Look at the exact size they're shown and are cached, rows only redraw when their own task changes, and nothing runs while the app is idle. `scripts/measure.sh` measures size, launch time, memory, idle CPU, saving and search against a 50,000-task dataset, using a separate copy of the app so your data is never touched.

```
Sources/
  App/          entry point and menu commands
  Main/         window layout: sidebar and the task panel
  Sidebar/      lists, their icons and colors
  Tasks/        the task list, rows, check box and composer
  Attachments/  thumbnails and Quick Look
  Search/       the ⌘K palette and its matching
  Settings/     appearance, text size, cleanup and about
  Onboarding/   the welcome tour
  Store/        the data model on disk, saving and cleanup
  Model/        lists, tasks and attachments
  Shared/       theme, zoom and small shared views
```

## License

[MIT](LICENSE)
