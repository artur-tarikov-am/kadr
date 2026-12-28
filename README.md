<p align="center">
  <img src="docs/images/icon.png" width="112" alt="">
</p>

<h1 align="center">Kadr</h1>

<p align="center">
  A small screenshot tool for the Mac menu bar, with an MCP server inside.
</p>

<p align="center">
  <img src="docs/images/demo.gif" width="840" alt="An area is selected on an invoice. An arrow points at the total, a rectangle goes around the discount, the email and the card number are censored, and the picture is pasted into a message.">
</p>

Press ⇧⌘9, select an area, draw arrows and rectangles on it, censor what others should not see, press ⌘C. The picture is in the clipboard. ⌘R records the area as a GIF instead. AI agents can take and mark screenshots too, through MCP.

I liked Lightshot, but its last update in the Mac App Store is from July 2019, so I made my own. Kadr is a 2.5 MB download. It takes about 30 MB of memory and no processor time between screenshots, and it never goes online. There is no video with sound and no scrolling capture. The name is Russian for a frame of film.

## Install

Kadr needs macOS 15 or later.

1. Download [Kadr.zip](https://github.com/artur-tarikov-am/kadr/releases/latest/download/Kadr.zip), unzip it and move Kadr to Applications.
2. Open it. macOS refuses, because the app is not notarized: that takes a paid Apple developer account. Click Done, not the blue Move to Trash. Then go to System Settings → Privacy & Security, scroll down to Security and click Open Anyway. The button is there for about an hour.
3. macOS asks whether Kadr may record the screen. Turn Kadr on in System Settings, then click Quit & Reopen.

At the first screenshot macOS also asks whether Kadr may access the screen directly. Click Allow. The question comes back from time to time.

To build Kadr yourself, run `./install.sh`. It needs Xcode. I use version 27.

## Keys

| Key | What it does |
|---|---|
| ⇧⌘9 | freezes the screen so you can select an area, stops a recording |
| 1, 2, 3 | arrow, rectangle, censor |
| ⌘Z, ⇧⌘Z | undo, redo |
| ⌘A | selects the whole screen |
| ⌘C or Enter | copies the picture and closes |
| ⌘S | saves a PNG |
| ⌘R | records the area as a GIF |
| Esc | closes |

The toolbar has the same tools and four colors. Drag a side or a corner to resize the selection. Drag outside it to start a new one.

Click the Kadr icon in the menu bar to change ⇧⌘9, which Slack uses for quotes, or to open Kadr at login.

Large digits stay readable under a plain mosaic, so Kadr also shuffles the blocks. A test checks the result with text recognition.

## Recording

Select an area and press ⌘R. The overlay goes away and a red line stays around the area; the line does not get into the recording. To stop, press ⇧⌘9 again or click the icon in the menu bar. The GIF is in the clipboard as a file: ⌘V puts it into a chat, or into a folder in Finder. Paste it somewhere to keep it, because Kadr leaves it in a temporary folder.

Kadr records 20 frames per second, at normal size even on a Retina display. Five seconds of a scrolling 800 × 500 window take about 4 MB. If little moves, the file is much smaller, because only the changed part of a frame is written.

Marks are not recorded, so the button is off while there is something drawn on the area. A censored spot would stay in place while the secret scrolls out from under it.

## MCP

Click the Kadr icon, turn on Allow Agents (MCP) and connect your agent. For Claude Code:

```sh
claude mcp add --scope user kadr -- /Applications/Kadr.app/Contents/MacOS/Kadr mcp
```

Other clients need the same command, `/Applications/Kadr.app/Contents/MacOS/Kadr` with the argument `mcp`.

<p align="center">
  <img src="docs/images/agent.png" width="840" alt="The Invoices window. The contact and the card number are censored, the discount is framed in red, and a red arrow points at the total.">
</p>

Claude Code made this picture when I asked:

> Take a screenshot of the Invoices window. The total on it ignores the discount: frame the discount, point an arrow at the total, and hide the contact and the card number. Give me the path of the finished picture.

| Tool | What it does |
|---|---|
| `list_windows` | lists displays and windows with their ids |
| `take_screenshot` | photographs a display, a window or a part of one, even when other windows cover it |
| `mark_screenshot` | draws arrows and rectangles on a picture and censors parts of it |

Access is off until you turn it on. While it is on, any program that runs under your user can take pictures through Kadr, not only the agent you connected. After each picture the menu bar icon turns into a camera for a second. Kadr itself sends nothing anywhere, but an agent passes what it sees to its model.

## How it works

- `KadrKit` is a package without UI: the selection, the marks, the PNG export and the MCP server. `Kadr` is the app. There are no dependencies.
- `Kadr mcp` does not look at the screen itself. macOS judges a process started from a terminal by the terminal's permissions, so it passes each call through a local socket to the Kadr in the menu bar, which has its own.
- The overlay does not make Kadr the active app, so ⌘V goes to the window you were in. macOS lets only the active app change the pointer, and one private function lifts that. If Apple removes it, the pointer stays an arrow and the rest works.

```sh
swift test --package-path KadrKit   # tests
./package.sh                        # the zip for a release
tools/pictures/make.sh              # the animation at the top
```

## License

[MIT](LICENSE)
