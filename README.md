# agy-usage-bar

A lightweight, zero-dependency native macOS menu bar app that displays your live **Google Antigravity (`agy`)** quota usage — 5-hour rolling window and weekly limits for both Gemini and 3rd-party (Claude / GPT) model buckets.

<p align="center">
  <img src="assets/demo.gif" alt="agy-usage-bar macOS menu bar demo" width="760">
</p>

## Features

- **Zero dependencies**: Single Swift/SwiftUI source file compiled with `swiftc` into a native `.app` bundle (no Electron, SwiftBar, or background Node/Python runtime).
- **Live quota breakdown**: Displays 5-hour rolling window and weekly limits with reset countdowns for both **Gemini** and **3rd-Party (Claude / GPT)** buckets, plus active model and plan tier.
- **Auto / Dark / Light themes**: Compact 3-icon switcher in the card footer (`◐` Follow System, `☾` Dark, `☀` Light), persisted across restarts.
- **Auto-refresh without chatting**: Combines instant updates from `agy`'s `statusLine` hook during active sessions with background `agy usage --json` polling (every 5 minutes, on macOS wake, when a reset window expires, or on demand via the `↻` button — zero token cost), plus instant local zeroing the moment a reset timestamp passes.

## How it works

1. `agy` ships an official [`statusLine`](https://antigravity.google/docs/cli/reference.md) hook that pipes live session and quota JSON to a local command whenever agent state updates.
2. `scripts/statusline.sh` atomically writes that JSON payload to `~/.cache/agy-usage.json` while keeping `agy`'s default terminal status line intact (`stack_with_default: true`).
3. `AgyUsageBar.app` (compiled from `src/main.swift` with `swiftc`, no Electron or third-party dependencies) reads `~/.cache/agy-usage.json` every 3 seconds, shows your current Gemini 5-hour usage percentage (`✦ 10%`) in the macOS menu bar, and opens a native dropdown card with full breakdown and reset countdowns.

## Requirements

- macOS with Xcode Command Line Tools (`swiftc`)
- [Antigravity CLI (`agy`)](https://antigravity.google) signed in with a Google account (e.g. Google AI Pro / Ultra)

## Install

```bash
git clone https://github.com/Boy1ngChen/agy-usage-bar.git
cd agy-usage-bar
chmod +x install.sh uninstall.sh scripts/statusline.sh
./install.sh
```

`install.sh` will:
- Compile and ad-hoc sign `~/.local/share/agy-usage-bar/AgyUsageBar.app`
- Install `~/.gemini/antigravity-cli/statusline.sh` and register it in `~/.gemini/antigravity-cli/settings.json`
- Install and start a `LaunchAgent` so it runs automatically at login

If an `agy` session is already open, run `/statusline` twice (off then on) or restart `agy` so it loads the new hook.

## Troubleshooting

- **Icon hidden behind the MacBook notch:** Move it closer to the right side of the menu bar and restart:
  ```bash
  defaults write com.agy-usage-bar.agent "NSStatusItem Preferred Position Item-0" -float 180
  launchctl kickstart -k "gui/$(id -u)/com.agy-usage-bar.agent"
  ```

## Uninstall

```bash
./uninstall.sh
```

## License

MIT
