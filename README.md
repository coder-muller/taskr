# Taskr

A small, native to-do app for macOS.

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

## How it works

Taskr is SwiftUI, built with `swiftc` from a shell script, with no Xcode project and no dependencies. Your data stays on your Mac.

## License

[MIT](LICENSE)
