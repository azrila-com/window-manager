<p align="center">
  <img src=".github/assets/icon.png" width="96" alt="">
</p>

<h1 align="center">Window Manager</h1>

<p align="center">
  Put any window in its place. From the keyboard.<br>
  A native window manager for macOS.
</p>

<p align="center">
  <img src=".github/assets/demo.gif" width="820" alt="The command palette puts an editor in the left half and a browser in the right half. Then the grid puts the browser in the top right corner.">
</p>

## Why

- **Fast.** A command moves a window in about 2 ms. The palette opens in about 10 ms.
- **Keyboard first.** One palette holds every command. Add a shortcut to the ones you use most.
- **Native.** Swift, AppKit and SwiftUI. No dependencies.

## What you get

| | |
|---|---|
| **67 commands** | Halves, thirds, fourths, quarters and sixths. Maximize, center, restore, next display. |
| **Command palette** | Press `⌃⌥Space`. Search by name, by initials (`lh`), or in Azerbaijani (`sol yarı`). Press `Space` to see a preview. |
| **Grid** | Select any area on a 6 × 6 grid with the mouse or the arrow keys. |
| **Custom commands** | Set a size, an anchor and an offset, in points or percent. |
| **Layouts** | Save the windows that are open now. Put them back with one command. |
| **Links** | `windowmanager://run/left-half` works from scripts and other apps. |

Press a half again to cycle ½ → ⅔ → ⅓. Run `Restore` to go back.

There are no commands for Spaces and no Stage Manager option. macOS has no public API for them, so they cannot be reliable.

## Install

1. Download the latest build from [Releases](https://github.com/devalirzayev/window-manager/releases/latest).
2. Move **Window Manager** to Applications and open it.
3. Give it Accessibility access when it asks.

Release builds are not notarized. If macOS blocks the first open, go to **System Settings → Privacy & Security** and select **Open Anyway**. macOS asks for Accessibility access again after each update.

Requires macOS 26 or later, on Apple silicon or Intel.

## Shortcuts

The palette shortcut is `⌃⌥Space`. All other shortcuts are empty until you set them. **Settings → Shortcuts → Use Recommended** sets these in one step:

| Shortcut | Command |
|---|---|
| `⌃⌥←` `⌃⌥→` | Left Half, Right Half |
| `⌃⌥↑` `⌃⌥↓` | Top Half, Bottom Half |
| `⌃⌥↩` | Maximize |
| `⌃⌥C` | Center |
| `⌃⌥⌫` | Restore |
| `⌃⌥G` | Toggle Grid Overlay |
| `⌃⌥−` `⌃⌥=` | Make Smaller, Make Larger |
| `⌃⌥⌘←` `⌃⌥⌘→` | Move to Previous Display, Move to Next Display |

## Links

```sh
open -g "windowmanager://run/left-half"
open -g "windowmanager://command?name=Reading"
open -g "windowmanager://layout?name=Writing"
open -g "windowmanager://command?position=center&absoluteWidth=800&relativeHeight=0.6"
```

`run` takes a command name in lowercase with dashes. `command` and `layout` take the name you gave. A `command` link without a name sets the size, the anchor and the offset in the link itself.

## Build

```sh
git clone https://github.com/devalirzayev/window-manager.git
cd window-manager
xcodebuild -scheme WindowManager -configuration Release -derivedDataPath build build
open "build/Build/Products/Release/Window Manager.app"
```

Built with Xcode 27. The app signs itself to run locally. To keep Accessibility access between builds, sign with your team: add a `Local.xcconfig` file next to `Config.xcconfig`. Git ignores this file.

```
CODE_SIGN_IDENTITY = Apple Development
DEVELOPMENT_TEAM = YOUR_TEAM_ID
```

## License

[MIT](LICENSE)
