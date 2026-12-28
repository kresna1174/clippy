# Clippy — Clipboard History for macOS

**Find what you copied and paste it back with one click.** Clippy opens from your MacBook notch or beside your cursor, with searchable history for text, screenshots, and files.

[Preview releases](https://github.com/kresna1174/clippy/releases) · [Install from source](#install) · [Keyboard shortcuts](#keyboard-shortcuts) · [Report an issue](https://github.com/kresna1174/clippy/issues/new)

![Illustrated demo of opening Clippy with the keyboard, selecting a clip, and pasting into a form](docs/media/clippy-demo.gif)

<details>
<summary>Screenshot of the floating panel</summary>

![Clippy's floating clipboard history panel](images.png)

</details>

## Paste from your history

1. Keep the cursor in the field where you want to paste.
2. Press `⌘⇧V` to open Clippy and type to find a clip.
3. Click the clip or press `Enter` to paste it into the app you were using.

Clippy stores history locally. Pin clips you reuse, search text extracted from screenshots with OCR, and set limits for unpinned history.

| Panel | Where it opens |
| --- | --- |
| **Notch** | At the top of the display, anchored to the MacBook notch |
| **Follow cursor** | By your text caret, with the mouse position as a fallback |

Change the mode in **Clippy Settings → Panel Position**. The panel also includes action shortcuts, a password generator and vault, and SSH tunnel controls.

## Install

Requires **macOS 14 (Sonoma) or later**, Git, and Swift 5.9 or later through Xcode or the Command Line Tools.

```bash
git clone https://github.com/kresna1174/clippy.git
cd clippy
bash install.sh
```

The installer builds and opens `Clippy.app` in `/Applications`. To start Clippy automatically, enable **Launch at login** in Clippy Settings. The installer removes the legacy LaunchAgent on upgrade.

### Enable direct paste

Open **System Settings → Privacy & Security → Accessibility** and enable **Clippy**. Add `/Applications/Clippy.app` with the **+** button if needed. This permission also lets Clippy locate the text caret in Follow cursor mode.

If paste stops working after an upgrade even though Clippy appears enabled, remove the old Clippy entry from Accessibility, add it again, and reopen the app.

### Uninstall

Run `bash uninstall.sh` from the checkout to remove the app bundle and the legacy LaunchAgent.

## Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘⇧V` | Open Clippy |
| `↑` / `↓` | Navigate clips |
| `Enter` or click | Paste the clip into the previous app |
| `⌘Enter` | Copy without pasting |
| `Ctrl+Tab` / `Ctrl+Shift+Tab` | Switch tabs |
| `Esc` | Close the panel |

To copy with the mouse, right-click a clip and choose **Copy to Clipboard**.

## Local data

Clipboard history is stored under `~/Library/Application Support/Clippy/`, including text, images, and file paths captured from the clipboard. Review or clear history in Clippy Settings.

Clippy skips clipboard entries marked sensitive, including copies from its own password vault and generator. It clears its sensitive clipboard entry after 30 seconds if the clipboard has stayed unchanged. Copies that older versions already captured remain in history until removed.

## Development

```bash
swift build
swift build -c release
bash test.sh
```

Tests require Swift 6 and use a temporary database and a separate pasteboard. The app uses SwiftUI and AppKit for the panel, [GRDB](https://github.com/groue/GRDB.swift) for SQLite storage, [HotKey](https://github.com/soffes/HotKey) for global keyboard shortcuts, and [Fuse](https://github.com/krisk/fuse-swift) for search.

Start with `Sources/Monitor` for clipboard capture, `Sources/Storage` for history and retention, and `Sources/UI/Panel` for panel coordination and paste. Both panel modes share `Sources/UI/NotchPanel/NotchPanelContent.swift`.

Found an issue? Include your macOS version, panel mode, and steps to reproduce. Use sample text and screenshots without private clipboard content.
