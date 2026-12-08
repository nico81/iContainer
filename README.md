# iContainer

<!-- The release badge is dynamic — shields.io reads it from the GitHub
     API and updates on each published release once the repo is public. -->
[![Latest release](https://img.shields.io/github/v/release/nico81/iContainer?sort=semver)](https://github.com/nico81/iContainer/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Platform: macOS 26+](https://img.shields.io/badge/platform-macOS%2026%2B-lightgrey?logo=apple)
![Built with SwiftUI](https://img.shields.io/badge/SwiftUI-%E2%9C%93-orange?logo=swift&logoColor=white)
![Vibe-coded with Claude Code](https://img.shields.io/badge/vibe--coded%20with-Claude%20Code-8A2BE2)
[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-ffdd00?logo=buymeacoffee&logoColor=black)](https://www.buymeacoffee.com/nicoemanuelli)

A native macOS app to manage [Apple Container](https://github.com/apple/container) workloads — containers, images, logs, stats, and a full terminal — built with SwiftUI on top of the official `container` CLI.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/home-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/images/home-light.png">
  <img alt="iContainer dashboard" src="docs/images/home-dark.png" width="900">
</picture>

## Features

- **AI log analysis, on-device** 🧠 — one **Explain** click on any container's or machine's Logs tab turns raw output into a concise diagnostic: a health summary, the errors/warnings it found (quoted), the likely cause, and concrete next steps — streamed live. Powered by Apple's **Foundation Models**, so the model runs **entirely on your Mac**: your logs (with their secrets, tokens and connection strings) **never leave the device** — no cloud, no API keys, **no subscription**. Requires Apple Intelligence on a supported Mac.
- **Dashboard** — container, machine, and image counts at a glance, quick actions (create container/machine, pull image), and a two-column overview of available containers and machines.
- **Container lifecycle** — create (from an image or a Dockerfile build), start, stop, restart, edit settings (ports, volumes, environment), delete (optionally with its anonymous volumes, which the CLI would leave behind). Editing recreates the container with the new configuration.
- **Container machines** — manage the Linux VMs that host containers (WWDC 2026): create, start/stop, edit (CPUs, memory, home mount), delete, with Info / Shell / Logs tabs per machine. The Shell tab is a full terminal on the machine's login shell (`vim`, `htop`, colors, Ctrl-C, resizing), optionally as root.
- **Sidebar** — reorderable Containers / Machines / Images sections (order, expand state, and filters persist), running/stopped sorting, search, and status filters; live status indicators.
- **Per-container detail tabs** — Info (network, mounts, DNS, env, exposed-port browser links), Stats with charts, a full terminal (`container exec -t`, powered by [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm)) that stays alive across tab switches and can be handed off to Terminal.app, Logs with follow mode and the VM boot log. If the container service stops, the page stays open, says so and offers *Start Service*.
- **Images** — list, pull, inspect, delete; registry login with guided error handling for auth failures.
- **Networks & Volumes** — sidebar sections for the service's networks (subnet, attached containers) and volumes (capacity, mounting containers, backing file), with create, delete (blocked while in use, with the reason) and prune. Each volume's contents can be browsed, and files copied in and out by dragging to and from the Finder, previewed, or deleted.
- **Apple container service** — start/stop the system service; view CLI vs service version, host info, paths, storage (`container system df`), the service defaults (`config.toml`) including the DNS settings new containers get, service-wide stats, and live system logs. If your `container` CLI is newer than the release iContainer was tested with, it tells you.
- **Docker interop** 🐳 — import images from a local Docker installation (`docker save` → `container image load`, no registry round-trip) and **create a container from an existing Docker container**: iContainer reads its `docker inspect` configuration, translates ports, mounts, environment, entrypoint/command, user, resources and network for Apple Container, and lists anything that has no equivalent before you confirm. Docker is never modified.
- **Docker Compose (MVP)** — open a `compose.yaml` / `docker-compose.yml`, review the services it can run and the directives it can't map, then *Up* / *Down* the project on a shared per-project network in `depends_on` order.
- **One-click Apple container CLI install & updates** — no CLI yet? *Install container CLI* sets it up from the welcome screen. When a new `container` release is out, the dashboard shows its highlights (breaking changes flagged) and full release notes *before* you update; *Update Now* downloads the signed Apple package, verifies its signature and notarization, stops the service, installs it through macOS's own administrator prompt (the app never sees your password) and starts the service again. Homebrew installs are upgraded with `brew`.
- **Automatic updates** — iContainer keeps itself up to date via [Sparkle](https://sparkle-project.org): it checks in the background and installs new versions in place (with your confirmation and the release notes), verified by signature. It also notifies you when a newer release of the `container` CLI is available.
- **Notifications** — optional system notifications when a container stops or an action fails.
- **Settings** — theme, launch at login, auto-start service, quit behavior, polling cadence, confirmation dialogs, default shell, terminal font, custom CLI path, default registry.
- **Menu bar extra** — control containers and machines and the service without opening the main window.
- **Keyboard shortcuts** — full menu bar command set (⌘N new container, ⇧⌘P pull image, ⌘1–⌘4 detail tabs, and more).

## Requirements

- macOS 26 or later (Apple silicon) — tested on macOS 27 since 2.7
- [Apple Container CLI](https://github.com/apple/container/releases) installed
- Apple Intelligence enabled (optional) — only needed for the on-device AI log analysis; everything else works without it
- Docker Desktop or a `docker` CLI (optional) — only needed to import images / clone containers from Docker
- A DNS domain configured for the container service (optional) — needed for containers to reach each other by name (compose services, cloned Docker stacks): add `[dns]` / `domain = "test"` to `~/.config/container/config.toml`, restart the service, then `sudo container system dns create test` once. The app tells you when it's missing.

## Getting started

1. Download the latest iContainer `.dmg` from
   [Releases](../../releases), open it and drag **iContainer** into
   Applications; or install via Homebrew (see below), or build from source
   (see below).
2. Open iContainer. If the Apple Container CLI isn't installed yet, click
   **Install container CLI** on the welcome screen: the app downloads the
   signed package from Apple's [releases page](https://github.com/apple/container/releases),
   verifies it, installs it (macOS asks for your administrator password) and
   starts the service, including the default Linux kernel. You can also
   install the `.pkg` yourself or run `brew install container`; the app
   picks it up automatically.
3. Everything else flows from there.

iContainer updates itself via [Sparkle](https://sparkle-project.org): it
checks for new versions in the background and, when one is available, shows a
prompt with the release notes and installs the update in place once you
confirm. Updates are verified against a built-in signature and only install if
signed by the maintainer. You can also trigger a check on demand from the
**iContainer ▸ Check for Updates…** menu item.

> **First launch** — release builds are signed with a Developer ID
> certificate and notarized by Apple, so macOS opens the app without a
> Gatekeeper warning. (Builds up to and including 2.1.1 were unnotarized; if
> you're on one of those, right-click the app → **Open** once, or run
> `xattr -d com.apple.quarantine /Applications/iContainer.app`.)

### Install via Homebrew

A dedicated Homebrew tap is the easiest way to keep iContainer up to date
without re-authorising the bundle on every release — Homebrew strips the
quarantine flag automatically, which sidesteps the Gatekeeper warning above.

```sh
brew tap nico81/icontainer
brew install --cask icontainer

# Later, to upgrade to the newest release:
brew upgrade --cask icontainer
```

> Recent Homebrew versions ask you to trust casks from third-party taps. If
> the install stops with *"Refusing to load cask … from untrusted tap"*, run
> `brew trust nico81/icontainer` (as the error suggests) and re-run the
> install.

The tap lives at
[nico81/homebrew-icontainer](https://github.com/nico81/homebrew-icontainer);
the canonical copy of the cask formula is vendored here as
[`Casks/icontainer.rb`](Casks/icontainer.rb) and mirrored to the tap on
each release.

## Building from source

```sh
git clone https://github.com/nico81/iContainer.git
cd iContainer
open iContainer.xcodeproj
```

Then build and run the `iContainer` scheme in Xcode. You will need to set your own development team in Signing & Capabilities. On the first build Xcode asks you to **Trust & Enable** SwiftTerm's build plugin (`SwiftTermBuildInfoPlugin`, which only stamps SwiftTerm's version info); command-line builds work once it's trusted. From the command line:

```sh
xcodebuild -project iContainer.xcodeproj -scheme iContainer -configuration Debug build
```

Unit tests cover the CLI-output parsing layer:

```sh
xcodebuild -project iContainer.xcodeproj -scheme iContainer -testPlan iContainer test
```

## Documentation

- [CHANGELOG.md](CHANGELOG.md) — release history
- [docs/PROJECT_CONTEXT.md](docs/PROJECT_CONTEXT.md) — architecture and component map
- [docs/UI_UX_GUIDELINES.md](docs/UI_UX_GUIDELINES.md) — UI/UX conventions
- [docs/VERSIONING.md](docs/VERSIONING.md) — release workflow

## Built with vibes 🤖

Full disclosure: iContainer was **vibe-coded** — designed and written
hand-in-hand with [Claude Code](https://claude.com/claude-code). The ideas,
the direction, and every "no, not like that" are human; a lot of the typing
isn't. It ships with unit tests and gets manually run on each change, but
it's a hobby project built for fun on top of brand-new Apple tech — so read
the code, kick the tires, and don't run it anywhere you'd cry about. PRs and
issues very welcome.

If it saves you some clicks, you can
[buy me a coffee](https://www.buymeacoffee.com/nicoemanuelli) ☕ — entirely
optional, always appreciated.

## Acknowledgments

- [Sparkle](https://sparkle-project.org) — app updates (MIT)
- [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm) by Miguel de Icaza — the terminal emulator behind the Shell tabs (MIT)
- [Containerization](https://github.com/apple/containerization) — Apple's Swift packages for containers (Apache 2.0)

## License

[MIT](LICENSE)
