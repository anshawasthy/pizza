<p align="center">
  <img src="Resources/Pizza.png" width="160" alt="Pizza logo: a pizza cut into slices">
</p>

<h1 align="center">Pizza</h1>

<p align="center">
  <b>A pizza is full of slices. Every terminal tab is a slice.</b><br>
  A tiny native macOS terminal for running many shells — and many AI agents — side by side.
</p>

<p align="center">
  <a href="https://github.com/anshawasthy/pizza/releases/latest"><b>⬇ Download for macOS</b></a>
</p>

---

## Why

Multi-agent work means many terminals at once: one agent planning, one coding, one running tests, a server, a log.
Pizza puts them all in one window, lets you see every slice together, and tells you when a slice you're not
looking at did something.

It is a native Swift/AppKit app: **a ~3.5 MB download**, no Electron, no browser engine, no Node.

## Features

- **Tabs of real shells.** Your own login shell (`$SHELL`), so PATH and config match Terminal.app.
  `⌘T` opens the new slice **in the folder you're working in**.
- **See them all together.** One at a time, **Grid**, **Side by Side** or **Stacked** (`⌘G` toggles).
- **Resize slices.** Drag the gap between terminals. Double-click a gap, or *Equal Sizes*, to even them out.
- **Activity dot.** A tab's dot pulses when its terminal prints something while you're elsewhere.
- **Done alerts.** When a slice you're not looking at works for a while and then goes quiet — an agent that
  finished, or is waiting for you — it gets a **✓**, the Dock icon shows a count, and macOS shows a notification.
  Click it to jump to that slice. The terminal bell and notifications that programs send (OSC 9/777) do the same.
- **Type into all slices.** `⇧⌘B` or **⇶ all**: what you type goes to every slice at once (every slice gets a
  highlighted border so you can't forget it's on). Paste too.
- **Find.** `⌘F` searches a slice's output and scrollback; `⌥⌘G` / `⇧⌥⌘G` for next / previous.
- **Folder picker for `cd`.** Type `cd ` and a list of folders opens under the cursor:
  - `↑` `↓` choose · `Tab` fills in the name (keep going deeper) · `Return` or click goes there · `Esc` hides
  - Or press `⌘O` / **↳ folder** to choose a folder in the standard Mac dialog.
- **Themes.** Pizza, Dracula, Nord, Gruvbox, Tokyo Night, Catppuccin, One Dark, Monokai, Solarized Dark/Light,
  Midnight, Matrix, Paper — including the 16 ANSI colors, so `ls`, `git` and agents match.
- **Make it yours.** Background, text and accent colors; any installed monospace font; size; cursor style;
  a name and color per tab (double-click a tab to rename, right-click for its color).
- **Picks up where you left off.** Tabs, their names, colors and folders, the layout and pane sizes come back
  when you reopen. (Programs that were running can't survive a quit — each tab reopens as a fresh shell in its folder.)
- **Asks before quitting** when more than one shell is open.

## Install

1. Download **Pizza.zip** from the [latest release](https://github.com/anshawasthy/pizza/releases/latest) and unzip it.
2. Drag **Pizza.app** into **Applications**.
3. First launch: Pizza isn't signed with an Apple Developer ID, so macOS will warn you.
   **Right-click Pizza.app → Open → Open.** You only need to do this once.

   Or, in Terminal: `xattr -dr com.apple.quarantine /Applications/Pizza.app`

Requires macOS 13 or later on an Apple silicon Mac (M1 or newer). Intel Macs: build from source.

## Shortcuts

| Keys | Action |
| --- | --- |
| `⌘T` / `⌘W` | New tab (in the current folder) / close tab |
| `⌘1` … `⌘9` | Go to tab |
| `⌘]` / `⌘[` | Next / previous tab |
| `⌘G` | All together ↔ one at a time |
| `⌘O` | Go to folder… |
| `⇧⌘B` | Type into all slices on / off |
| `⌘F` · `⌥⌘G` · `⇧⌥⌘G` | Find · next · previous |
| `⇧⌘R` | Rename tab |
| `⌘+` / `⌘-` | Bigger / smaller text |
| `⌘C` / `⌘V` | Copy / paste |

## Build from source

Needs the Xcode Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/anshawasthy/pizza.git
cd pizza
./build-app.sh        # builds Pizza.app
open Pizza.app
```

Run the end-to-end self-test (opens a window, drives real shells, then quits):

```sh
swift build && .build/debug/Pizza --selftest
```

The app icon is generated from `Resources/logo.png` by `swift scripts/make-icon.swift`.

## How it's built

- `Sources/main.swift` — the whole app: AppKit window, tabs, layouts, folder picker, themes, session restore.
- [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm) does the terminal emulation (VT100/xterm parsing and drawing).
- No network access, no telemetry. Settings and your session live in macOS user defaults.

## Known limits

- The `cd` folder list follows what you type; after arrow keys, history or the shell's own Tab completion it waits
  until the next Enter.
- Very many tabs (15+) clip off the tab bar instead of scrolling.
- macOS only.

## License

[MIT](LICENSE)
