# Changelog

All notable changes to iContainer will be documented in this file.

The format follows Keep a Changelog, and versions use semantic versioning:
`MAJOR.MINOR.PATCH`.

## [Unreleased]

## [2.8.0] - 2026-12-08

### Added
- **DNS on the Service page.** A dedicated *DNS* section shows the Mac's
  local domain (`[dns]`) and, with CLI 1.7 or later, the defaults new
  containers get from `[container.dns]` (nameservers, search domains,
  options, domain). Unset values show what the runtime actually uses (the
  network gateway as nameserver, the local domain as domain). Service
  properties are now read as JSON, so nested tables and lists display
  cleanly.
- **Drag files out of a volume.** In the volume browser, drag a file or
  folder to the Finder (or the Desktop) to copy it to the Mac; dragging a
  selected row takes the whole selection. The copy starts only when you
  drop, with progress and Cancel in the browser.
- **Boot log.** The container *Logs* tab has an *Output / Boot* switch:
  *Boot* shows the kernel and init log of the container's VM
  (`container logs --boot`), also for stopped containers. *Explain* works
  on it too.
- **Delete anonymous volumes with their container.** Deleting a container
  that owns anonymous volumes (`-v /path` without a name) now offers
  *Delete Container and Its Volume* (the default) or *Delete Container
  Only*; the CLI alone leaves them behind with a UUID for a name. Named
  volumes and volumes other containers use are never touched.
- **Clear "service stopped" state.** When the container service stops,
  container and machine pages stay open with their last known state and a
  banner with *Start Service*, instead of jumping back to the overview.
  Shell tabs say the service is stopped and offer to start it; logs keep
  their last lines, pause, and resume on their own.
- **"Newer CLI than tested" notice.** When the installed Apple container
  CLI is newer than the release this version of iContainer was verified
  with (1.7.1), the home screen and the Service page say so: some output
  may not be read correctly, with a link to report issues. *Dismiss*
  hides it until iContainer is reopened (or an even newer CLI arrives).
  The Service page always shows the tested version.

### Changed
- **Stats read the CLI's JSON.** CPU comes from `cpuUtilization` and
  memory, network and disk figures from exact byte counts, for single
  containers and the service totals; older CLIs fall back to the table.
- A container's DNS card now shows *Network gateway (automatic)* when it
  has no explicit nameservers, instead of a generic note.
- A failed log refresh keeps the lines already shown (it used to replace
  them with "No logs available") and says it's retrying.

### Fixed
- **Logs: Clear brought the old lines back** on the next refresh for any
  image that doesn't print RFC 3339 timestamps (nginx and most others).
  Clear now hides everything shown so far and only new lines appear.
- **Logs: lines repeated** once a busy container's log outgrew the
  200-line window the tab polls; new lines are now matched against the
  sliding window.
- Stopping the container service left the last machines, image count,
  networks and volumes on the home screen and in the sidebar; they now
  clear along with the containers.

### Notes
- Verified with Apple `container` CLI **1.7.1** on macOS 27.2.

## [2.7.0] - 2026-11-18

### Added
- **A real terminal for containers and machines.** The *Shell* tabs are now
  full terminal emulators ([SwiftTerm](https://github.com/migueldeicaza/SwiftTerm))
  running `container exec -t -i` / `container machine run -t -i` in a
  pseudo-terminal: full-screen programs (`vim`, `nano`, `htop`, `less`),
  Tab completion, history, colors, mouse, Ctrl-C and window resizing all
  work. Sessions survive tab switches and leaving the detail view; the
  header shows the connection state with *Restart* and *Open in Terminal*
  (the same session in Terminal.app). Containers use your preferred shell
  from Settings and fall back to `/bin/sh`; machines open their login shell
  as your Mac user, or as root with *Run as root* (switching it with a
  session open asks to restart that session). A stopped machine waits
  for *Boot Machine & Open Terminal* instead of booting on its own; a
  stopped container offers *Start Container*. Uses the terminal font and
  colors from Settings. Replaces the previous line-based shell.
- **Copy files between the Mac and a volume.** The volume browser (volume
  page *Contents* tab and container *Volumes* tab) becomes a small file
  manager: *Add Files…* or drop files and folders from the Finder (onto the
  list, or onto a folder row to put them inside it), select items and
  *Save to Mac…*, *New Folder…*, *Delete…*, and double-click a file for a
  text preview (first 256 KB; binaries are recognized). Name clashes ask to
  Replace or Skip; copied items get the owner of the folder they land in, so
  files dropped into a database's data directory belong to the database
  user, not root. Transfers show progress and can be cancelled. Works
  through the running container that mounts the volume, or a temporary
  helper container when the volume is unused; Finder metadata (`._*` files,
  extended attributes) is left behind. Multi-selection with ⌘-click and
  ⇧-click, plus a context menu on every row.

### Changed
- **Action buttons on the container page.** The container *Info* tab gets
  the same row as machines under the title: *Start* (or *Stop* and
  *Restart* when running), *Edit Configuration* and *Delete*, with the
  stop/delete confirmations from Settings.
- **Sheets follow the macOS layout.** Create Container, Edit Container,
  Registry Login, Compose, Import from Docker, Create/Edit Machine and
  New Network/Volume now end with a note, a divider and the buttons on the
  bottom-right (*Close*, then the primary action as the default button),
  like the container CLI sheets. In the scrolling sheets the buttons stay
  pinned at the bottom instead of scrolling away.

### Fixed
- The Images tile on the welcome dashboard sat a few points out of line
  with the other tiles.
- A container's DNS card was empty when it uses the service defaults; it
  now says so.
- The network page repeated its name in the toolbar above the large title.

### Notes
- **Ready for macOS 27.** Built with Xcode 27 / the macOS 27 SDK and
  checked screen by screen on macOS 27.2 in light and dark appearance:
  sidebar, toolbars, detail tabs, sheets, Settings and terminals.
  macOS 26 remains the minimum.
- Verified with Apple `container` CLI **1.7.1** (installed with the in-app
  updater): containers, images, machines, networks, volumes, service
  status, disk usage and stats parse unchanged. 1.7.1's breaking changes
  are all in the experimental `container cluster` (Kubernetes) plugin,
  which iContainer doesn't use; cluster nodes no longer show up in the
  container list.

## [2.6.0] - 2026-10-26

### Added
- **See what's new before updating the Apple container CLI.** The
  "newer version available" banner on the dashboard now lists the release
  highlights from Apple's GitHub release notes, grouped by area, with
  breaking CLI/API changes (⌨️ / 👩‍💻 in Apple's notes) flagged in orange so
  they can't be missed. *Release Notes* opens the full changelog (highlights
  plus "What's Changed", each linking to its pull request) with *Update Now*
  right there; the same notes are reachable from the Service page and the
  update alert, and the update sheet shows "What's new in vX" above the
  install plan. Update Now on the banner stays one click.
- **Install the Apple container CLI from the app.** When the CLI isn't
  found, the old "Setup Required" warning is replaced by a welcome screen
  with *Install container CLI*: same verified flow as the updater (official
  signed package, `spctl` + pinned Apple team ID, macOS's own password
  prompt), then the service is started with `--enable-kernel-install` so a
  first start can fetch Apple's default Linux kernel instead of stalling on
  an interactive prompt. *Check Again*, *Set CLI Path…* and a Homebrew hint
  remain, and the screen re-checks every few seconds so an install done
  elsewhere is picked up without relaunching.

### Changed
- Redesigned the CLI install/update sheet and the CLI release-notes sheet:
  shared header, "Installed → Latest" version blocks, detail rows with
  icons, download percentage, and macOS-standard button placement
  (*Close* then the primary action, bottom right).

### Fixed
- "A new version of iContainer is available" now has an **Install Update…**
  button (dashboard card and alert) that hands off to Sparkle's installer.
  Sparkle deliberately skips its update check on an app's very first launch
  and otherwise checks once a day, so a fresh install could show the banner
  without ever offering to install — now it's one click.

### Notes
- Used with Apple `container` CLI **1.6.0** and **1.6.1** (1.6.1 installed
  both through the new in-app installer and the updater). 1.6.1 renames the
  experimental `container k8s` plugin to `container cluster`; iContainer
  doesn't use it.

## [2.5.0] - 2026-10-19

### Added
- **Update the Apple container CLI from the app.** The "newer version
  available" banner (dashboard, Service page, alert) gains *Update Now…*:
  iContainer downloads the signed installer package from the official
  GitHub release with a progress bar, verifies it is signed by *Developer
  ID Installer: Apple Inc. - Containerization* and notarized (`spctl` +
  pinned team ID — a step Apple's own `update-container.sh` skips), stops
  the container service, runs `installer` through the macOS administrator
  prompt (the app never sees your password), starts the service again and
  optionally restarts the containers that were running. Homebrew installs
  are upgraded with `brew upgrade container` instead. Every step is logged
  in the sheet; if anything fails midway the service is started again.
  The administrator prompt is macOS's own and is attributed to iContainer.
  The update banner is shown even while the service is stopped (the
  installed version now comes from `container --version`).

### Notes
- Verified with Apple `container` CLI **1.5.0** (2026-10-19) — first
  update performed with the new in-app updater. No JSON shape changes for
  containers, images, machines, networks, volumes, `system status`,
  `system df` or `stats`; 1.5.0's breaking change only concerns the k8s
  plugin, which iContainer doesn't use.

## [2.4.0] - 2026-09-18

### Added
- **Networks and Volumes in the sidebar.** Two new reorderable sections
  list the container service's networks (subnet, attached containers,
  `builtin` badge on `default`) and volumes (capacity, mounting containers,
  `anonymous` badge for image `VOLUME` volumes). Each has a detail page —
  addressing / configuration, the containers using it (click to jump), the
  backing `volume.img` with Reveal in Finder — and a Delete action that is
  disabled while the resource is in use, with the reason shown. Prune
  unused networks / volumes from the section header menu (honours the
  "confirm prune" setting). *New Network…* / *New Volume…* join the toolbar
  `+` menu. Rows have context menus (*Create Container on This Network… /
  with This Volume…*, copy subnet / gateway / name / mount mapping, reveal
  the backing file, delete) and the detail pages carry the same actions.
  Volumes show their **real disk usage** ("68 MB used of 512 GB") read from
  the sparse backing image — the CLI only reports the provisioned capacity.
  Anonymous volumes whose container was deleted are flagged as *orphaned*
  and the section footer sums them up with a one-click *Prune…*. The volume
  page has **Info** and **Contents** tabs; Contents is a read-only browser: folders, files, symlinks with
  sizes and dates, breadcrumb navigation, hidden-files toggle. It reads the
  live filesystem through a running container that mounts the volume, or —
  when nothing mounts it — through a temporary read-only helper container
  (alpine), the only way to look inside an ext4 image from macOS. Containers
  that mount named volumes get a **Volumes** tab with the same browser, and
  the Mounts block of their Info tab has a *Browse* shortcut to it.
- **Network picker in the create sheet** (Container Options): new
  containers can join a user-defined network instead of always landing on
  `default`; the service DNS domain is passed as search domain so they
  resolve each other by name.
- **Container Info catches up with CLI 1.x.** The Info tab now shows the
  creation date (the CLI renamed the field, so it had gone missing),
  *Started* with uptime for running containers, the process user, image
  digest, stop signal, init / nested-virtualization flags, capabilities,
  sysctls, labels, the network name (click to open it) and MTU. Mounts
  distinguish named volumes (click to open), host paths and tmpfs.
- **Service Info for container CLI 1.4.** The Info tab now shows Service
  and CLI versions separately (with a warning when the CLI was upgraded but
  the service not yet restarted), the host (macOS build, architecture,
  CPUs), the log root, a Storage section with counts and — on demand —
  `container system df` sizes and reclaimable space, and a Service
  Defaults section (container/build/machine defaults, kernel, vminit, DNS
  domain, registry) read from `container system property list`.

### Fixed
- Version Information and Data Root were empty with container CLI 1.4.x:
  the status table renamed its rows (`server.*`, `paths.*`). Both the new
  and the legacy spellings are parsed. The "CLI update available" check now
  compares the installed CLI version rather than the running service's.

### Notes
- Verified with Apple `container` CLI **1.4.1** (2026-09-18). Besides the
  `system status` row renames, 1.4 adds `--format json` to `system status`,
  `system df`, host information and container/image counters. List /
  inspect JSON shapes for containers, images, machines, networks and
  volumes are unchanged.

## [2.3.0] - 2026-09-07

### Added
- **Docker Compose (MVP)** — *Open Compose File…* (toolbar `+` menu) parses a
  `compose.yaml` / `docker-compose.yml` with a dependency-free pure parser
  (`ComposeParser`), shows the services it can run and the directives it had
  to ignore, then drives *Up* / *Down*: containers are named
  `<project>-<service>`, share a per-project network, and start in
  `depends_on` order. Unsupported directives (`build`, `healthcheck`,
  `restart`, `deploy`, named volumes, custom networks…) are reported, not
  fatal. The sheet also says whether services will be able to reach each
  other by name (see *Container DNS* below).
- **Import images from Docker** — *Import Image from Docker…* (toolbar `+`
  menu and the Images section header, shown only when a `docker` CLI is
  installed) lists the tagged images of your local Docker installation and
  copies the selected one into Apple Container with `docker save` →
  `container image load` — no registry round-trip, same bytes. If the
  reference already exists in Apple Container you're asked before its tag is
  moved to the imported image. Handles Docker not installed / not running
  (with an *Open Docker Desktop* shortcut).
- **Create a container from a Docker container** — new *From Docker
  Container* source in the create sheet. Pick one of your Docker containers
  and iContainer reads its configuration (`docker inspect`) and translates it
  for Apple Container: image, name, published ports, bind mounts and named
  volumes (created empty), environment (image defaults stripped),
  entrypoint/command, working directory, user, CPU/memory limits,
  capabilities, tmpfs, read-only rootfs, and the user-defined network it was
  attached to (recreated if missing). Everything that has no equivalent —
  restart policies, host networking, privileged mode, healthchecks, devices,
  links — is listed as a warning before you create. The image can be
  imported from Docker (default when Docker has it) or pulled from a
  registry. Ports/volumes/env land in the usual editors for review.
- **Container DNS awareness** — the app now reads the DNS domain configured
  for the container service (`[dns] domain` in
  `~/.config/container/config.toml`, via `container system property list`).
  When set, compose services and cloned Docker containers reach each other
  by plain container name (they're also created with `--dns-search
  <domain>` for good measure), and the Compose / Docker sheets say so; when
  unset they explain how to enable it. Without a domain, containers can only reach each other by
  IP — a limitation of the container service, not of the app.
- Settings → Advanced: optional path override for the `docker` binary.
- Create sheet: the container name is validated against the live container
  list — a duplicate shows an inline warning with a one-click free name
  (`<name>-2`) and disables Create, instead of failing after the image
  import. (Found while cloning a Docker `grafana` next to an existing one.)

### Changed
- `container create` flags are now produced by a single, unit-tested
  `ContainerCreateSpec` → arguments builder shared by the create sheet,
  compose Up and the Docker clone flow (no behaviour change).

### Notes
- Verified compatible with Apple `container` CLI **1.3.1** (2026-09-07).
  1.2.0 tidied the structured (`--format json`) output of `ls`/`inspect` for
  containers, images, networks and volumes; the shapes our parsers accept are
  unchanged from 1.0/1.1 (`status` object, `configuration.name` for images,
  flat machine list, `userSetup` in machine inspect). `--scheme auto` was
  removed in 1.2.0 (not used by the app). Full unit suite and a live
  regression of list/inspect/image list/machine list/system status/stats
  passed. New `container cp` (1.2.0) is a candidate for a future release.

## [2.2.1] - 2026-07-18

### Fixed
- **2.2.0 was blocked by Gatekeeper on download.** The app embeds
  Sparkle.framework, and downloading the bare `.zip` through a browser let
  macOS auto-extract it in a way that broke the framework's code-signature
  seal ("unsealed contents present in the root directory of an embedded
  framework"), so macOS refused to open it even though it was notarized.
  Fixed by distributing a **DMG** (mounted, not extracted, so the bundle
  arrives intact) and by signing the Sparkle framework **inside-out**
  instead of with `codesign --deep`. The release now also verifies the app
  *from inside the mounted DMG* before publishing.

## [2.2.0] - 2026-07-18

### Added
- **Automatic updates** via [Sparkle](https://sparkle-project.org). iContainer
  now checks for new versions in the background and, when one is available,
  shows a prompt with the release notes and installs the update in place on
  your confirmation — no more downloading a zip by hand. **Check for
  Updates…** in the app menu triggers a check on demand. Updates are verified
  against a built-in EdDSA public key and only install if signed by the
  maintainer, on top of the existing Developer ID notarization.

### Changed
- The old "update available" popup (which only linked to the Releases page) is
  retired in favour of Sparkle's install flow. The Dashboard still shows a
  "What's new" card with the latest release notes.

## [2.1.2] - 2026-07-08

### Changed
- Release builds are now signed with a **Developer ID Application**
  certificate and **notarized by Apple**. Gatekeeper accepts the app on
  first launch, so the old right-click → Open / `xattr` workaround is no
  longer needed. No functional code changes in this release.

## [2.1.1] - 2026-07-08

### Fixed
- Fixed a 100% CPU busy-loop that could pin a core for the rest of the
  app's life. When a streamed output stopped (a shell exited, a container
  or machine was stopped, a build finished, or the service log stream
  ended), the file-handle reader kept firing at end-of-file instead of
  shutting down. The reader now tears down on EOF (and on process
  termination) in all four streaming paths: container shell, machine
  shell, streamed command output, and service logs.

## [2.1.0] - 2026-07-07

### Added
- **AI log analysis (on-device)** — a new **Explain** action in the Logs
  tab of both containers and machines. It reads the current log output and
  produces a concise Markdown diagnostic — a health summary, the errors and
  warnings it found (quoted verbatim), the likely cause, and concrete
  suggested next steps — streamed live as it's generated.
  - Powered by Apple's **Foundation Models** framework: the model runs
    **entirely on-device**. Your logs — which routinely carry secrets,
    tokens and connection strings — **never leave your Mac**. No cloud, no
    API keys, **no subscription**.
  - Sends only a relevance-filtered slice of the log (the recent tail plus
    lines that look like errors or warnings) to fit the on-device model's
    context window, and marks omitted stretches so nothing is misread as
    continuous.
  - Requires **Apple Intelligence** enabled on a supported Mac (macOS 26+);
    the app explains clearly when it isn't available and why.

### Notes
- Verified compatible with Apple `container` CLI **1.1.0** (no breaking CLI
  changes despite the release-notes legend; JSON shapes unchanged from
  1.0.0). Full parser regression + unit suite passed.

## [2.0.2] - 2026-06-26

### Added
- "Reveal in Finder" button next to the Data Root path in the Apple
  container service Info tab, opening the data directory in Finder.

### Fixed
- Settings window no longer blanks out when changing the app theme from
  inside it (a macOS 26 live-appearance-flip bug). The window now follows
  the app theme and is recreated only when the effective appearance
  actually changes, so neutral toggles don't flicker.
  Thanks to [@it4nodummies](https://github.com/it4nodummies) for the
  original report (#2).
- The `container` CLI path is now resolved from a single shared helper
  (replacing four duplicated copies) and chosen by **version** across the
  known install locations, so a stale binary in one path can't shadow a
  newer install in another (in either direction). A custom path in
  Settings still wins. Thanks to [@it4nodummies](https://github.com/it4nodummies) (#3).

## [2.0.1] - 2026-06-26

### Fixed
- Container Logs now show the initial log snapshot immediately and always
  clear the loading spinner after refresh, instead of treating the first
  response only as a hidden delta baseline. The snapshot/delta logic now
  lives in a pure, unit-tested `ContainerLogAccumulator`.
  Thanks to [@it4nodummies](https://github.com/it4nodummies) (#1).

## [2.0.0] - 2026-06-23

### Added
- **Container machines** — full management of Apple's container machines
  (the Linux VMs that host containers), introduced at WWDC 2026:
  - A dedicated **Machines** sidebar section (between Containers and
    Images) listing machines with status, an inline start/stop button,
    and a subtitle showing `CPU · RAM · IP` (IP shown when running).
  - Per-machine detail with **Info / Shell / Logs** tabs:
    - **Info**: status, configuration (CPUs, memory, disk, home mount),
      network (IP with a copy button, when running), image reference and
      platform, created date, and user (with uid/gid).
    - **Shell**: a persistent interactive session
      (`container machine run -n <id> -i`), mirroring the container Shell
      tab; it boots the machine if stopped.
    - **Logs**: `container machine logs` with the same layout as the
      container Logs tab (filter, Follow, refresh/clear/copy, terminal
      font/contrast).
  - **Create** machines (image, name with live validation, cpus, memory,
    home-mount, boot toggle), **edit configuration** (cpus/memory/
    home-mount, with a "restart to apply" prompt), start, stop, and
    delete — from the sidebar, the detail view, the menu bar, and the
    dashboard.
  - Status filter (All / Running / Stopped) on the Machines section,
    matching Containers.
  - `Machine` / `MachineDetails` models and
    `CLIParsers.parseMachineList` / `parseMachineDetails`, unit-tested.
- Unified creation: the toolbar **+** is now a menu offering *New
  Container…* and *New Machine…*; the dashboard has both a Create
  Container and a Create Machine action.
- Dashboard "Available" area split into two columns — containers on the
  left, machines on the right — plus a Machines metric tile, with
  Running/Stopped counts now spanning containers and machines.
- Menu bar extra lists machines in their own labelled section alongside
  containers, with the same homogeneous action menu
  (`MachineActionsMenuItems`).
- Reorderable sidebar sections (Containers / Machines / Images) via a
  header context menu, with the order persisted; the section
  expand/collapse state and the status filters are persisted too.

### Changed
- Container sidebar rows keep the box icon in the subtitle even when
  showing the IP, so they still read as "containers" at a glance.

### Fixed
- Logs tabs (container and machine): the reload spinner now occupies a
  fixed-size slot, so it no longer resizes the toolbar row or nudges the
  terminal output while following.

## [1.6.0] - 2026-06-16

### Added
- `AppReleaseChecker`, a sibling of `ContainerReleaseChecker` that polls
  `https://api.github.com/repos/nico81/iContainer/releases/latest` (cached
  for one hour) and compares the running bundle's
  `CFBundleShortVersionString` against the latest published GitHub tag.
- In-app update notice for iContainer itself: a banner in
  `WelcomeDashboardView` and a one-shot per-version alert in `ContentView`,
  mirroring the existing CLI update flow. **iContainer ▸ Check for
  Updates…** menu item triggers an on-demand check and shows an
  "up to date" confirmation when no newer release is found.
- `ReleaseNotesSheet`, a modal sheet that renders the GitHub release
  `body` as markdown. Reachable from a "What's new" link in the update
  banner and a "Release Notes" button added to the iContainer update
  alert; the sheet exposes the same Download action.
- `Casks/icontainer.rb` Homebrew Cask formula plus the
  [`nico81/homebrew-icontainer`](https://github.com/nico81/homebrew-icontainer)
  tap, documented in the README. Homebrew strips the quarantine flag
  automatically, which works around the Gatekeeper warning the
  ad-hoc-signed bundle would otherwise trigger on first launch.

## [1.5.4] - 2026-06-15

### Added
- `AccentTabPicker`, a custom accent-tinted segmented control used for
  the detail toolbars (per-container Info/Stats/Shell/Logs and service
  Info/Stats/Logs). The native segmented picker can't be tinted — SwiftUI
  ignores `.tint` on `.segmented`, and `NSSegmentedControl`'s selection
  color is overridden by Liquid Glass — so the selected segment is drawn
  as an accent-filled pill inside the toolbar's own capsule.
- `circular` option on `actionButtonStyle(...)` for icon-only action
  buttons (start/stop, delete, service controls), rendering them as round
  buttons.

### Removed
- The "Use Liquid Glass buttons" preference (added in 1.5.3) and its
  `settings.glassButtons` key. Action buttons now consistently use the
  standard bordered style; the glass toggle didn't earn its keep before
  the public release.

## [1.5.3] - 2026-06-14

### Added
- "Use Liquid Glass buttons" appearance preference (General ▸
  Appearance, default on). Action buttons use the Liquid Glass button
  style via a new `actionButtonStyle(prominent:glass:)` modifier; turning
  it off falls back to the standard bordered/`borderedProminent` style
  for higher contrast. Backed by `settings.glassButtons`, read by each
  view through `@AppStorage`.

### Changed
- The sidebar accent wash now respects the system **Reduce Transparency**
  accessibility setting: when that is on, the tint is dropped (it's brand
  decoration on the Liquid Glass layer, exactly what the setting strips).

### Documentation
- Documented the Stats chart conventions (shared `StatTimelineChart`,
  fixed time window, gap splitting, single-sample point, accent fill,
  cleared-on-stop history) in `docs/UI_UX_GUIDELINES.md`.

## [1.5.2] - 2026-06-13

### Changed
- Extracted a small design-system module (`DesignSystem.swift`) as the
  single source of truth for visual tokens that were previously
  duplicated with slight inconsistencies across views:
  - `AppRadius` (`card` = 12, `small` = 8) corner radii.
  - `Color.hairline` and a `cardOutline(_:)` view modifier replacing the
    repeated `.overlay(RoundedRectangle(...).stroke(...))`.
  - `StatusDot`, one definition of the running/stopped indicator dot
    (sidebar service row, container rows, welcome dashboard), with a
    configurable `size`.
  No behavior change — purely visual consistency and de-duplication.

## [1.5.1] - 2026-06-13

### Added
- "Tint the sidebar with the accent color" appearance preference
  (General ▸ Appearance, default on). A flat accent wash is laid over
  the whole sidebar — search field included — via a non-hit-testing
  overlay applied after `.searchable`; turning it off restores the plain
  system sidebar material. Backed by the `settings.sidebarTinted`
  preference, mirrored into `ContentView` through `@AppStorage` so the
  toggle updates the sidebar live.

## [1.5.0] - 2026-06-13

### Added
- Service-wide Stats tab in the Apple container service detail view.
  Shows aggregate CPU / memory / network across every running container
  (build workers included), with CPU normalized against the host core
  count (Activity-Monitor style). Sampled in the background via
  `container stats --no-stream` and stored in `ContainerStatsStore`'s
  `ServiceHistory`, so the chart is already populated on open.
- "Build Infrastructure" section in the Service detail view that surfaces
  the infrastructure containers Apple's CLI manages itself (currently the
  BuildKit shim). These are filtered out of the sidebar into a separate
  `systemContainers` list so they don't mix with the user's containers.
- Live build output: `container build` now streams progress
  (`--progress plain`) line-by-line into a scrollable, auto-scrolling
  panel in the create sheet instead of freezing until completion. Backed
  by a new `runCommandStreaming` helper.
- "Start after creation" checkbox in the create sheet. When enabled the
  new container is started and selected automatically; `createContainer`
  now returns the created id so the app can navigate to it.
- "Hide noisy XPC connection errors" setting (Logs section, default on).
  Filters the repetitive `Connection invalid` lifecycle errors Apple's
  `container` daemons emit on every CLI disconnect from the service logs
  view. Display-only — the underlying system logs are untouched.

### Changed
- Logs tab consolidates the separate "Auto Refresh" and "Auto Scroll"
  toggles into a single "Follow" switch (they always moved together):
  following polls for new lines and pins the scroll to the latest entry;
  off means manual refresh and free scrolling.

## [1.4.0] - 2026-06-13

### Added
- Support for the Apple Container CLI 1.0.0 JSON formats (released
  alongside WWDC 2026), kept backward compatible with older CLIs:
  - `container list` now reads the nested `status` object
    (`{state, networks, startedDate}`) in addition to the legacy
    plain-string `status` and top-level `networks` array; IP addresses
    are read from `ipv4Address` (CIDR form, prefix stripped) or the
    legacy `address`.
  - `container inspect` parsing (typed model and untyped fallback)
    accepts the same nested `status` shape.
  - `container image list` reads the nested `configuration` object
    (`name`, `descriptor`, `creationDate`) in addition to the legacy
    top-level `reference`/`descriptor`.
- Background per-container stats history (`ContainerStatsStore`): the
  polling loop samples `container stats` for every running container, so
  the Stats tab chart is already populated when opened. History lives in
  a dedicated `ObservableObject` so frequent samples don't re-render the
  sidebar, list, or menu bar; it is pruned/cleared when a container
  stops or is removed.

### Fixed
- Pipe deadlock on large CLI output. `runCommandBlocking` (in both
  `ContainerizationWrapper` and `ServiceManager`) now drains the output
  pipe before `waitUntilExit()`. The CLI 1.0.0 image list (~140 KB)
  exceeded the 64 KB pipe buffer, so the child blocked on write while
  the app blocked on exit — the images list silently stayed empty.

### Changed
- Sidebar rows are less cluttered:
  - image rows show only the size under the name (the creation date was
    removed).
  - container rows show a single subtitle — the IP address when the
    container is running and has one, otherwise the image reference.

## [1.3.4] - 2026-06-12

### Added
- MIT `LICENSE` and a proper English `README.md` (features,
  requirements, getting started with a first-launch Gatekeeper note,
  build-from-source instructions, documentation links). The old
  Italian `readme.txt` is gone; its install notes moved into the
  README.
- `scripts/make-release.sh`: builds the Release configuration, ad-hoc
  signs the app, and packages `dist/iContainer-v<version>.zip` ready to
  attach to a GitHub release. `SIGN_IDENTITY` is overridable for a
  future Developer ID + notarization flow.

### Changed
- All remaining Italian user-facing strings, log messages, and code
  comments translated to English (CLI-not-found errors, registry login
  hints, required-field validation, `logger.error` calls).

### Removed
- Design sources (`Logo/`), `.DS_Store` files, `xcuserdata/`, the
  `container_data/web-test` Dockerfile, and `docs/RECENT_CHANGES.md`
  (kept as local working notes) are no longer tracked; `.gitignore`
  extended accordingly.

## [1.3.3] - 2026-05-23

### Added
- Container status filter in the sidebar. A funnel icon next to the
  "Containers" group title opens a small popover with `All`, `Running`,
  and `Stopped` options. The icon switches to its filled variant when
  any filter other than `All` is active, so the current state is
  visible at a glance. The status filter is `AND`ed with the existing
  search query, and the existing "No matching containers" caption now
  shows whenever either input narrows the list to zero.

## [1.3.2] - 2026-05-23

### Fixed
- Detail pane no longer shows a "cannot load" error for a container that
  was just deleted. `ContentView` now watches
  `containerManager.containers` and falls back to the overview when the
  currently-selected container id disappears from the list, covering
  deletes triggered from the sidebar row, the Container menu, or the
  menu bar extra.

### Removed
- Plain-text `AppVersion.displayString` row from the menu bar extra
  (`MenuBarContainersView`). The version is still visible in the
  welcome dashboard header, so the duplicate row was just noise.

## [1.3.1] - 2026-05-23

### Added
- "Settings…" entry in the menu bar extra (`MenuBarContainersView`),
  placed above the existing "Quit" item. Opens the same `Window(id:
  "settings")` scene as ⌘, and the App ▸ Settings… menu item, via
  `@Environment(\.openWindow)` and `AppNavigation.activateApp()`.

## [1.3.0] - 2026-05-23

### Added
- Native macOS menu bar commands with keyboard shortcuts, exposed through
  a `.commands { … }` block on the main `Window` scene:
  - **App**: `Settings…` (⌘,) — opens the custom Settings window.
  - **File**: `New Container…` (⌘N), `Pull Image…` (⇧⌘P) — both disabled
    when the container service is stopped.
  - **View**: `Show Overview` (⌘0), `Show Container Service` (⇧⌘0),
    `Refresh` (⌘R, disabled when service stopped).
  - **Container**: `Start` (⌘↩), `Stop` (⇧⌘.), `Restart` (⇧⌘R), `Show
    Info/Stats/Shell/Logs` (⌘1–⌘4), `Edit Settings…` (⌘E), `Delete`
    (⌘⌫). Items react to the current sidebar selection and the
    container's running/stopped status.
  - **Registry**: `Login…` (⇧⌘L).
- `ContainerCommand` enum and `ContainerCommandRequest` token in
  `AppNavigation`, so menu items publish one-shot intents that
  `ContentView` resolves against the live selection. `AppNavigation`
  also mirrors the sidebar selection (`selectedContainerID`) so command
  items can be enabled/disabled correctly.
- Confirmation dialogs for menu-triggered `Stop` and `Delete` matching
  the inline sidebar row behaviour (same titles, copy, and destructive
  styling).
- Full Settings system (`Settings.swift`, `SettingsView.swift`) backed
  by `UserDefaults` and exposed through a dedicated `Window("Settings",
  id: "settings")` scene with a `NavigationSplitView` sidebar. Sections:
  - **General**: theme (System/Light/Dark), menu bar icon toggle,
    launch at login (via `SMAppService`), auto-start container service
    on app open, quit behavior (Ask / Always stop / Always leave
    running).
  - **Notifications**: master toggles for "Container stopped" and
    "Action failed" notifications.
  - **Behavior**: refresh interval (Manual / 2s / 5s / 10s),
    confirmation toggles for Stop, Delete, and Prune.
  - **Terminal**: default in-container shell (`sh` / `bash` / `zsh`),
    monospaced font name and size, force-black terminal background.
  - **Advanced**: custom `container` CLI path (with executable check)
    and default registry host. Includes a "Reset all settings"
    confirmation dialog.
- `NotificationService` wrapping `UNUserNotificationCenter` with lazy
  permission request. Emits:
  - **Container stopped** — triggered when a container that was
    previously seen running flips to stopped (covers both explicit user
    stops and crashes); driven by a `lastKnownStatuses` diff inside
    `ContainerizationWrapper.refreshContainers`.
  - **Action failed** — fired from Start/Stop/Delete failures with the
    underlying error message.
- "Container service on quit" preference is now honored by
  `AppQuitDelegate`, which skips the confirmation dialog when the user
  has chosen *Always stop* or *Always leave running*.
- Configurable polling cadence: `ContainerizationWrapper` and
  `ServiceManager` now read `settings.refreshIntervalSeconds` at
  `startPolling` time and disable the timer entirely when the user
  picks **Manual**.
- Terminal customization (`ContainerLogsView`, `ContainerShellView`)
  honors the user's monospaced font, font size, and an optional
  high-contrast black background.
- Persistent `ContainerShellSession` now prefers the user's default
  shell (`/bin/bash` / `/bin/zsh` / `/bin/sh`) and falls back to
  `/bin/sh` if the preferred binary isn't available in the container.
- Custom CLI path: `ServiceManager`, `ContainerizationWrapper`, and
  `ContainerShellSession` check `settings.customCliPath` before the
  built-in `/usr/local/bin/container` and `/opt/homebrew/bin/container`
  candidates.
- Default registry host: the Registry Login sheet and the "Copy
  command" fallback both source the default host from
  `settings.defaultRegistry`.

### Changed
- Sidebar Stop and Delete buttons skip their confirmation dialog when
  the matching `confirmStop` / `confirmDelete` preference is off.
- `AppQuitDelegate` informative copy switched to English to match the
  rest of the UI.

### Fixed
- macOS 26 publish-during-view-update loop that caused a 100% CPU spin:
  - Settings is now a regular `Window` scene (not the SwiftUI
    `Settings` scene) accessed through a `CommandGroup(replacing:
    .appSettings)` so ⌘, and the App menu still work.
  - `MenuBarExtra(isInserted:)` is driven by a get-only `Binding`
    over `@AppStorage("settings.showMenuBarIcon")` so macOS can't
    feed the binding's value back into `UserDefaults`.
  - `SettingsManager.init` writes initial values via
    `_property = Published(initialValue:)` to skip `objectWillChange`
    publishes during scene installation.

## [1.2.0] - 2026-05-22

### Added
- `ContainerReleaseChecker`, a lightweight `ObservableObject` that polls
  `https://api.github.com/repos/apple/container/releases/latest` (cached
  for one hour) and compares the latest GitHub release tag against the
  container CLI version reported by `container system status`.
- Update-available banner in `WelcomeDashboardView`, shown beneath the
  header when the installed CLI is older than the latest published
  release. Surfaces installed/latest versions and a direct link to the
  release page.
- "Latest release" row in the Service detail Info tab plus an inline
  "Download" link that appears only when an update is available.
- Native alert (popup) presented at most once per detected version per
  app session, with **Download** (opens the release URL) and **Later**
  actions.

## [1.1.0] - 2026-05-22

### Added
- Sidebar search field that filters containers and images by name or
  image reference (case-insensitive). The field is hidden while the
  container service is stopped — both lists are empty then — and any
  leftover query is cleared on stop so the next session starts clean.
- `CLIParsers.swift`, a single namespace that centralises every pure
  parser used to read `container` CLI output (image list, registry hosts,
  inspect → editable settings, system status, log truncation, error
  classifiers).
- `iContainerTests/` folder with about 45 XCTest cases that cover the new
  parser layer end-to-end. The test bundle itself is not yet wired into
  the Xcode project — see `iContainerTests/README.md` for the one-time
  UI step to add it.
- `View.applyIf` extension for conditional modifier chains, used to drive
  the sidebar searchable visibility.
- Visible app version/build information in the app UI (from the previous
  Unreleased section).

### Changed
- Split `ContentView.swift` (1752 → 1117 lines) into dedicated files:
  `WelcomeDashboardView.swift`, `SheetEditors.swift`,
  `SidebarComponents.swift`, `WindowResizeConfigurator.swift`.
- Split `ContainerDetailView.swift` (1660 → 141 lines, now a thin
  TabView host) into one file per tab plus shared chrome:
  `ContainerInfoView.swift`, `ContainerStatsView.swift`,
  `ContainerShellView.swift`, `ContainerLogsView.swift`,
  `ContainerInspectFallback.swift`, `DetailRowComponents.swift`.
- `ContainerizationWrapper` and `ServiceManager` are now thin proxies
  over `CLIParsers`; behaviour is identical but the parsing surface is
  finally unit-testable.
- Started app versioning and changelog tracking in earnest (moved from
  the previous Unreleased section).

### Fixed
- `splitReference` no longer mistakes the port of a registry reference
  like `localhost:5000/myapp` for a tag. Fully qualified references and
  references with an explicit tag continue to work.

## [1.0.0] - 2026-05-19

### Added
- Initial versioning baseline for the current app state.

