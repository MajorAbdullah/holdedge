<p align="center"><img src="docs/icon.png" width="112" alt=""></p>
<h1 align="center">HoldEdge</h1>
<p align="center">Hold a key, and the edges of your Mac's trackpad become controls.</p>
<p align="center">
  <a href="https://github.com/MajorAbdullah/holdedge/releases/latest/download/HoldEdge.dmg"><b>Download for Mac</b></a> ·
  <a href="https://majorabdullah.github.io/holdedge/">Website, with a trackpad you can try</a>
</p>

<p align="center">
  <a href="docs/holdedge.mp4"><img src="docs/holdedge.gif" width="800" alt="Changing the volume means hunting for a tiny key. With HoldEdge, sliding along the trackpad's edges changes the volume and brightness, skips through a video and presses buttons, and drawing an N opens Notes"></a>
  <br>
  <a href="docs/holdedge.mp4">Watch with sound</a> (34 seconds)
</p>

## What it does

Hold **right ⌘** and use one finger:

| Where | What happens |
| --- | --- |
| Slide the **right edge** | Volume |
| Slide the **left edge** | Screen brightness |
| Slide the **bottom edge** | Skip back or forward in a video |
| Slide along the **top edge**, then lift | Press one of your own buttons |
| Draw in the **middle** | Run the action of a shape you have taught it |

Let go and it is a normal trackpad again. The glow in the video only shows where the edges are; your
trackpad won't light up.

## Make it yours

<p>
  <img src="docs/settings-trackpad.png" width="250" align="top" alt="Settings for the edges and the top row of buttons">
  <img src="docs/settings-shapes.png" width="250" align="top" alt="A list of taught shapes, each with its own action">
  <img src="docs/teach-a-shape.png" width="200" align="top" alt="Teaching a shape by drawing it three times">
</p>

- **Edges:** choose volume, brightness, skipping or nothing for each, and how wide the edges are.
- **Buttons:** up to eight. They start as Notes, Screenshot, Show Desktop, Play/Pause and Mute.
- **Shapes:** draw one three times to teach it, then choose what it does.
- **Actions:** media keys, screenshots, Show Desktop, Mission Control, any app, file, link or keyboard
  shortcut.
- **Hold key:** right ⌘, right ⌥, right ⇧ or left ⌃. Shortcuts that use the key still work.

## Install

You need macOS 14 or later, and a MacBook or Magic Trackpad.

1. [Download HoldEdge.dmg](https://github.com/MajorAbdullah/holdedge/releases/latest/download/HoldEdge.dmg) and open it.
2. Drag HoldEdge onto Applications, then open it from there.
3. macOS will say it can't verify HoldEdge, because it isn't registered with Apple's paid developer
   programme. Click **Done**, open **System Settings › Privacy & Security**, scroll down and click
   **Open Anyway**.
4. Give it [the access it asks for](#the-permission-it-asks-for).

HoldEdge lives in the menu bar and has no Dock icon. macOS repeats steps 3 and 4 for each new version.

### Or build it yourself

You need Apple's Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/MajorAbdullah/holdedge.git
cd holdedge
make install    # builds it, copies it to /Applications and opens it
```

## The permission it asks for

HoldEdge needs Accessibility access, which macOS 27.3 calls **System & App Protection Override**. It
uses it for three things: noticing the held key while you are in another app, keeping the pointer
still and stray taps from clicking, and pressing keys for you.

macOS has no smaller permission for these, and its warning is right: an app with this access could
read everything you type and control your Mac. HoldEdge:

- looks at key presses only to tell whether the hold key is down on its own
- reads touches only while that key is held
- saves nothing but its settings
- has no networking code

You don't have to take that on trust. The key handling is one short file,
[`HoldKeyMonitor.swift`](Sources/HoldEdge/Input/HoldKeyMonitor.swift).

Each build has a new signature, so macOS asks again after you rebuild.

## Limits

- Touches and brightness come from private macOS frameworks. It can't go on the App Store, and a macOS
  update could break it.
- Skipping presses the arrow keys in the app in front, so it works in players that use them.
- The pointer should stay still while the key is held. Doing that from the background takes a
  workaround, so if yours moves, please open an issue.
- It has been tried by hand on one Mac so far, a 14-inch MacBook Pro on macOS 27.3. Reports from others
  are welcome.

## Contributing

Pull requests go to the `development` branch. [CONTRIBUTING.md](CONTRIBUTING.md) has the steps, and
[AGENTS.md](AGENTS.md) explains the code.

```bash
make start      # build and open it
make test       # run the tests
make            # list every command
```

## Licence

[MIT](LICENSE)
