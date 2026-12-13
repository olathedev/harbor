<p align="center">
  <img src="Resources/icon.png" width="128" alt="Harbor icon">
</p>

<h1 align="center">Harbor</h1>

<p align="center">
  <b>Every local port, one click away.</b><br>
  A tiny macOS menu bar app that shows what's listening on your machine, and lets you open, preview or stop it.
</p>

---

Running five dev servers and can't remember which one is on `:3000`? Harbor sits in your menu bar, shows how many dev servers are running, and gives you a tidy list of every listening port with the **project it belongs to**.

## Features

- **Ports with project names.** `3000  dlaexpress  Next.js` instead of a bare PID. Harbor reads each process's working folder and command line.
- **Framework detection.** Next.js, Vite, Astro, Nuxt, SvelteKit, Django, Flask, Rails, Postgres, Redis, Docker and more get a little tag.
- **Open, preview, copy.** Click a server to open it in your browser, or preview it in a small built-in window.
- **Stop safely.** Hover and click ✕, then click **Stop** to confirm. ⌥-click force kills (`SIGKILL`).
- **Search.** Filter by port, project, command or framework.
- **Quiet about the noise.** System and app listeners (AirPlay, Spotify, editor helpers…) are tucked away under *Other listeners*.
- **Network badge.** A small globe marks servers bound to all interfaces, so other devices on your network can reach them.
- **Right-click** any row for *Copy PID*, *Reveal Folder in Finder* and *Force Kill*.
- **Launch at Login**, from the ⋯ menu.

## Install

Needs macOS 13 or later. Works on Apple silicon and Intel Macs.

### Download

1. Download **Harbor.dmg** from the [latest release](https://github.com/olathedev/harbor/releases/latest).
2. Open it and drag **Harbor** onto **Applications**.
3. Open Harbor. Look for the ⛴ ferry in your menu bar.

Harbor isn't notarized by Apple yet, so the first time you open it macOS says it can't verify the app. Click **Done**, then go to **System Settings › Privacy & Security**, scroll down and click **Open Anyway** next to Harbor. You only need to do this once.

Or, from Terminal:

```bash
xattr -dr com.apple.quarantine /Applications/Harbor.app
```

### Build from source

Needs the Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/olathedev/harbor.git
cd harbor
./build.sh --install
```

That builds a universal app (Apple silicon + Intel), copies it to `~/Applications/Harbor.app` and launches it. Look for the ⛴ ferry in your menu bar.

To build without installing, run `./build.sh`; the app lands in `build/Harbor.app`. To make release files (`dist/Harbor.dmg` and `dist/Harbor.zip`), run `./scripts/release.sh`.

## How it works

No dependencies and no daemon. Harbor is about 1,000 lines of Swift (SwiftUI + AppKit) that run:

| What | Command |
| --- | --- |
| Listening ports | `lsof -nP -iTCP -sTCP:LISTEN` |
| Project folder | `lsof -a -d cwd -p <pids>` |
| Uptime and command line | `ps -o pid=,etime=,command=` |

It refreshes every 2 seconds while the popover is open and every 8 seconds otherwise. Stopping a server sends `SIGTERM` (or `SIGKILL` with ⌥). Harbor runs as you, so it can't stop processes owned by root or other users.

Debug what Harbor sees from the terminal:

```bash
~/Applications/Harbor.app/Contents/MacOS/Harbor --list
```

## Project layout

```
Sources/
  main.swift      App delegate, menu bar item, popover
  Scanner.swift   lsof / ps parsing
  Model.swift     Listener model, framework detection, colors
  Store.swift     State, refresh timer, actions (open, kill…)
  Views.swift     The popover UI
  Preview.swift   Built-in preview window (WKWebView)
scripts/
  make-icon.swift Draws the app icon
  make-icon.sh    Turns it into Resources/AppIcon.icns
  release.sh      Builds Harbor.dmg and Harbor.zip for a release
build.sh          Builds (and optionally installs) Harbor.app
```

## License

MIT
