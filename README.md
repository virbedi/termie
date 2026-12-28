<p align="center">
  <img src="Termie/Assets.xcassets/AppIcon.appiconset/icon_512x512.png" width="88" alt="Termie">
</p>

<h1 align="center">Termie</h1>

<p align="center">
  <strong>One window for your simulators, servers, and AI agents.</strong>
</p>

<p align="center">
  Native macOS app that keeps several real terminals side by side—named tiles, a clear focus highlight, and the same shell you already use in Terminal / VS Code / Cursor.
</p>

<p align="center">
  <img src="docs/screenshots/termie-pizza-window.png" alt="Termie with four active tiles" width="100%">
</p>

## Install

Requires **macOS 26** and **Xcode 26+**. Build from source:

```sh
git clone https://github.com/virbedi/termie.git
cd termie
xcodebuild -project Termie.xcodeproj -scheme Termie -destination 'platform=macOS' -derivedDataPath build -skipPackagePluginValidation build
open build/Build/Products/Debug/Termie.app
```

## Using it

Each tile is a normal terminal. Drop a file or screenshot onto a specific tile and Termie inserts its path at the cursor—same idea as Terminal.app, so you can hand screenshots to agents running in that tile. Clipboard screenshots paste the same way: Termie writes a temp PNG and inserts the path.

Drag a tile by its title bar to reorder. Drag an edge or corner to resize; covered tiles shrink so they stay visible. **⌘⇧G** equalizes the grid again.

Set a default color in Settings (new tiles start there). Click a tile’s color dot to cycle dark, light, deep blue, gray, and deep green. The menu bar icon lists every session.

## Shortcuts

| Shortcut | Action |
| --- | --- |
| **⌘T** | New terminal |
| **⌘W** | Close focused terminal |
| **⌘⇧M** | Minimize focused terminal |
| **⌘⇧G** | Equalize grid |
| **⌘⇧D** | Next focused terminal color |
| **⌘]** / **⌘[** | Next / previous |
| **⌘1–9** | Jump to a tile |

## Claude Code

For [Claude Code](https://code.claude.com) waits to ping Termie, set this in `~/.claude/settings.json`:

```json
{
  "preferredNotifChannel": "terminal_bell"
}
```

## License

[MIT](LICENSE) · [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm) · [swift-macos-template](https://github.com/simonweniger/swift-macos-template) · [Contributing](CONTRIBUTING.md)
