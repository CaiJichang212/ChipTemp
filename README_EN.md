<div align="center">
  <img src="docs/brand/kit/macos/chiptemp-macos-appicon-1024.png" alt="ChipTemp Logo" width="120" />
  <h1>ChipTemp</h1>
  <p>
    <strong>Lightweight local temperature monitor for Apple Silicon MacBook Air — offline-first, read-only, native macOS.</strong>
  </p>
  <p>
    <em>Zero network calls, zero privileged helpers, honest sensor states, and instant bilingual SwiftUI UX.</em>
  </p>

  <p>
    <a href="./README.md">简体中文</a> | <strong>English</strong>
  </p>

  <p>
    <a href="https://github.com/CaiJichang212/ChipTemp/releases"><img src="https://img.shields.io/badge/Version-v0.2-blue?style=flat-square" alt="Version" /></a>
    <a href="./LICENSE"><img src="https://img.shields.io/badge/License-MIT-green?style=flat-square" alt="License" /></a>
    <a href="https://github.com/CaiJichang212/ChipTemp/stargazers"><img src="https://img.shields.io/github/stars/CaiJichang212/ChipTemp?style=flat-square&logo=github" alt="GitHub Stars" /></a>
    <a href="https://github.com/CaiJichang212/ChipTemp/network/members"><img src="https://img.shields.io/github/forks/CaiJichang212/ChipTemp?style=flat-square&logo=git" alt="GitHub Forks" /></a>
    <img src="https://img.shields.io/badge/macOS-13%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 13+" />
    <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 5.9+" />
    <img src="https://img.shields.io/badge/Arch-Apple%20Silicon-4E9A06?style=flat-square" alt="Apple Silicon" />
  </p>

  <p>
    <a href="#screenshots">Screenshots</a> •
    <a href="#features">Features</a> •
    <a href="#architecture">Architecture</a> •
    <a href="#comparison">Comparison</a> •
    <a href="#quick-start">Quick Start</a> •
    <a href="#cli-reference">Toolchain</a> •
    <a href="#boundaries">MVP Boundaries</a> •
    <a href="#releases">Releases</a> •
    <a href="#license">License</a>
  </p>
</div>

---

> **One-liner**: Read-only Apple Silicon temperature telemetry → validated, scheduled, and gap-aware via `MacWatchCore` → presented cleanly in the macOS menu bar, Popup, and Dashboard.

<a id="screenshots"></a>
## 🖼️ Screenshots

<table>
  <tr>
    <td align="center" width="60%">
      <img src="assets/App界面-总览.png" alt="ChipTemp Dashboard Overview" width="100%" />
      <br />
      <sub><strong>Dashboard Overview</strong>: Hottest reading, per-domain cards, and 1-hour trend at a glance</sub>
    </td>
    <td align="center" width="40%">
      <img src="assets/App界面-主弹窗.png" alt="ChipTemp Menu Bar Popup" width="240" />
      <br />
      <sub><strong>Menu Bar Popup</strong>: Compact status-bar popover for instant thermal checks</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="assets/App界面-设备-CPU.png" alt="CPU Temperature Detail & Trend" width="100%" />
      <br />
      <sub><strong>CPU Detail &amp; Trend</strong>: Hottest/average toggle, peak stats, raw SMC key, and time-range chart</sub>
    </td>
    <td align="center">
      <img src="assets/App界面-设备-电池.png" alt="Battery Temperature Detail & Trend" width="100%" />
      <br />
      <sub><strong>Battery Detail &amp; Trend</strong>: Read-only IORegistry telemetry with interval and sample metadata</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="assets/App界面-兼容性.png" alt="Compatibility & Capability Detection" width="100%" />
      <br />
      <sub><strong>Compatibility</strong>: Mac model &amp; chip detection, sensor sources, raw keys, and live status</sub>
    </td>
    <td align="center">
      <img src="assets/App界面-设置.png" alt="ChipTemp Settings" width="380" />
      <br />
      <sub><strong>Settings</strong>: Instant language/appearance switching, units, refresh interval, and session history reset</sub>
    </td>
  </tr>
</table>

<a id="features"></a>
## ✨ Features

- **Read-Only Multi-Domain Telemetry**: Monitors CPU, GPU, internal SSD/NAND, battery, system hottest, and raw sensor temperatures through an isolated `StatsAdapter` and minimal `StatsAdapterIOHID` bridge referencing `Vendor/Stats` — **no privileged helper, no SMC writes, and no fan control**.
- **Honest States & Gap Semantics**: Unavailable or invalid metrics surface explicitly as `unsupported`, `readFailed`, or `stale` (`0°C` readings are rejected and the valid upper bound is `128°C`). Missing intervals from sleep, wake, or pause are never fabricated or bridged across chart gaps.
- **Native macOS UX & Instant Localization**: Features a native system menu, standard shortcuts (`⌘W`, `⌘,`, `⌘Q`), streamlined Popup/Dashboard cards, and instant switching between **System / Simplified Chinese / English** via a bundled SwiftPM localization resource bundle.
- **Offline & Private by Default**: Zero network access and zero telemetry uploads. Never logs file names, network content, window titles, or process lists. Session history is scoped to the current run inside Application Support (`MacWatch/session-history.sqlite`), with automatic in-memory fallback.
- **Acceptance CLI & Boundary Gate**: Ships with `--probe-temperature-once`, 9 automated `--acceptance-run` scenarios, and `scripts/verify_stats_boundary.sh` to enforce clean upstream isolation.

Supported temperature metrics:
- `cpu.temperature.hottest` / `cpu.temperature.average`
- `gpu.temperature.hottest` / `gpu.temperature.average`
- `ssd.temperature.internal`
- `battery.temperature`
- `system.temperature.hottest`
- `sensor.temperature.raw`

<a id="architecture"></a>
## 📐 Architecture & Data Flow

```mermaid
flowchart LR
    S1["StatsAdapter\nHID / SMC / NVMe / Battery"] --> S2["MacWatchCore\nValidation / Scheduler / Capability"]
    S2 --> S3["SampleBus &\nSQLite Session History"]
    S3 --> S4["MacWatchApp\nMenu Bar / Popup / Trends"]
    S2 -.->|Isolation Gate| S5["verify_stats_boundary.sh\nStatic Boundary Scan"]
```

- **UI Layer (`MacWatchApp`)** accesses only ChipTemp's own runtime, store, repository, and settings — never IOKit, SMC, IOReport, DiskArbitration, SQLite, networking, or `Vendor/Stats` (external branding is **ChipTemp** / **芯温** in Simplified Chinese, while internal SwiftPM target names remain `MacWatchApp` / `MacWatchCore`).
- **Core Layer (`MacWatchCore`)** stores all temperatures internally in Celsius and converts at presentation time; one failing probe never crashes the app or impacts other metrics.
- **Adapter Layer (`StatsAdapter` + `StatsAdapterIOHID`)** is strictly read-only: no database writes, no notifications, no networking, and no UI state.

<a id="comparison"></a>
## ⚡ Design Comparison

| Aspect | Full-Featured System Suites | ChipTemp |
| :--- | :--- | :--- |
| **Scope** | Heavy CPU/RAM/network/process monitors running constantly | Focused Apple Silicon temperature pipeline (5 / 10 / 30s intervals) |
| **Privileges** | Often installs privileged helpers, SMC write tools, or daemons | **Strictly read-only**: no helper, no fan control, no SMC writes |
| **Privacy** | May include updaters, external IP checks, sync, or telemetry | **Offline by default**: current-session local history only |
| **Error Handling** | Often falls back to `0°C`, stale values, or connected trend gaps | Explicit `unsupported` / `readFailed` / `stale`, `0°C` filtering, honest gaps |
| **Localization & UX** | Cluttered menus and restart-required language switches | Streamlined Popup / Dashboard, `⌘W`/`⌘,`/`⌘Q`, instant EN/ZH switching |

<a id="quick-start"></a>
## 🚀 Quick Start

### 1. Prerequisites
- macOS 13 Ventura or later (Apple Silicon MacBook Air is the MVP acceptance target; other Macs rely on runtime capability detection).
- Xcode Command Line Tools and Swift 5.9 toolchain.
- (Optional) Node.js `>= 20.19.0` and `npm` if using OpenSpec workflows.

### 2. Clone & initialize submodule
```bash
git clone https://github.com/CaiJichang212/ChipTemp.git
cd ChipTemp
git submodule update --init --recursive
```

### 3. Build, test & run
```bash
./scripts/build.sh
./scripts/test.sh
./scripts/run.sh
```

### 4. One-shot hardware probe (JSON Lines)
```bash
./scripts/probe_temperature_once.sh
```

<a id="cli-reference"></a>
## 🔧 Toolchain, Acceptance & Structure

<details>
<summary><strong>Click to expand: scripts, acceptance scenarios, OpenSpec & directory tree</strong></summary>

#### Common Scripts

| Script | Purpose |
| :--- | :--- |
| `./scripts/build.sh` | Run `swift build` |
| `./scripts/test.sh` | Run `swift test` followed by `./scripts/verify_stats_boundary.sh` |
| `./scripts/run.sh` | Package and launch release `dist/ChipTemp.app` (supports `--configuration debug`) |
| `./scripts/package_app.sh` | Build `dist/ChipTemp.app` bundle (`--configuration debug\|release`, `--skip-build`, `--binary`, `--output`) |
| `./scripts/probe_temperature_once.sh` | Run one real hardware temperature probe emitting JSON Lines |
| `./scripts/run_stage7_acceptance.sh` | Execute Stage 7 acceptance suite and write `dist/stage7-summary.json` |
| `./scripts/preflight_distribution.sh` | Verify signing, notarization config, and Gatekeeper status (`--identity`, `--notary-profile`) |
| `./scripts/openspec.sh` | Manage local OpenSpec runtime (`enable` / `disable` / `status` / `update`) |

> `package_app.sh` automatically copies `MacWatch_MacWatchApp.bundle` generated by SwiftPM. When using `--binary`, the bundle must exist beside that binary.

#### Acceptance CLI

```bash
swift run MacWatchApp --probe-temperature-once
swift run MacWatchApp --acceptance-run probe-status
```

Supported `--acceptance-run` scenarios: `probe-status`, `dashboard-open`, `popup-open`, `trend-query`, `sleep-wake-simulated`, `first-run-guide`, `launch-main-window-on-start-enabled`, `launch-main-window-on-start-disabled`, `resources-steady-state`.

Distribution preflight checks require Developer ID credentials and notarization profiles; missing credentials report `blocked` rather than indicating a temperature pipeline failure.

#### OpenSpec Workflow (for Codex)

- `./scripts/openspec.sh enable | disable | status | update`
- Core commands: `/opsx:explore` → `/opsx:propose <change-name>` → `/opsx:apply <change-name>` → `/opsx:sync <change-name>` → `/opsx:archive <change-name>`.

#### Repository Structure

```text
MacWatch/
├── Package.swift
├── Sources/
│   ├── MacWatchApp/          # App entry, menu bar, windows, Popup, localization & acceptance CLI
│   ├── MacWatchCore/         # Domain models, scheduler, live state, SQLite history & settings
│   ├── StatsAdapter/         # Isolated read-only adapter layer referencing Stats
│   └── StatsAdapterIOHID/    # Minimal Objective-C HID Sensors read-only bridge
├── Tests/
│   ├── MacWatchAppTests/
│   ├── MacWatchCoreTests/
│   └── StatsAdapterTests/
├── Vendor/
│   └── Stats/                # Read-only upstream reference (Git submodule)
├── assets/                   # App interface screenshots
├── docs/
│   ├── brand/                # Brand guidelines, vector Logo Kit & macOS AppIcon.icns
│   ├── origin/               # Requirements, architecture, retrospective & Stats reuse strategy
│   ├── architecture/         # Boundary rules & temperature source audit
│   └── superpowers/plans/    # Stage implementation plans
├── openspec/                 # OpenSpec configuration & specs
└── scripts/                  # Build, test, package, run, acceptance & boundary scripts
```

</details>

<a id="boundaries"></a>
## 🔒 MVP Boundaries & Privacy

| Area | Details |
| :--- | :--- |
| **In Scope** | Local temperature telemetry, capability detection, menu bar/Popup/Dashboard/compatibility/detail trend views, first-run guide, basic settings, current-session history, gap handling, offline privacy |
| **Settings** | Launch main window on start, unit (°C / °F), refresh interval (5 / 10 / 30s), default trend range, menu bar metric (hottest/CPU/GPU/SSD/battery), language (System/Chinese/English), appearance (System/Light/Dark) |
| **Out of Scope** | Non-temperature resource monitoring, memory temperature metric, process stats, alerts, export, cloud sync, remote monitoring, Widgets, cross-session history, fan control, privileged helpers, SMC writes |
| **Blocked Stats Paths** | `Reader` / `Module` lifecycle, `DB.shared`, LevelDB, Remote, Updater, notifications, external networking |

<a id="releases"></a>
## 📈 Releases

| Version | Highlights |
| :--- | :--- |
| **`v0.2`** | Instant bilingual localization (System/ZH/EN) with bundled SwiftPM resources; streamlined Popup/Dashboard UI; refactored native macOS menu bar with `⌘W` / `⌘,` / `⌘Q` shortcuts; fixed `0°C` invalid-value validation and persisted history cleanup; raised valid upper temperature bound to `128°C`; added OpenSpec support and engineering retrospective |
| **`v0.1.0-friends-test.1`** | MVP stages 1–7 end-to-end pipeline and friends-test build; fixed cross-domain metric selection and sensor classification issues |

## 🤝 Contributing & Support

Run the full test suite and Stats boundary verification:

```bash
./scripts/test.sh
```

Run a targeted test suite or test case:

```bash
swift test --filter MacWatchCoreTests
swift test --filter TemperatureSchedulerTests/testName
```

Key documentation:
- [MVP Requirements (ZH)](./docs/origin/MacWatch_MVP版需求文档.md)
- [Technical Architecture (ZH)](./docs/origin/MacWatch_技术架构文档.md)
- [Stats Reuse Strategy (ZH)](./docs/origin/Stats复用策略.md)
- [Stats Boundary Notes (ZH)](./docs/architecture/stats-boundary.md)
- [Engineering Retrospective (ZH)](./docs/origin/MacWatch_开发复盘与可复用工程经验.md)

If ChipTemp is useful to you, consider giving it a **Star ⭐**!

[![Star History Chart](https://api.star-history.com/svg?repos=CaiJichang212/ChipTemp&type=Date)](https://star-history.com/#CaiJichang212/ChipTemp&Date)

---

<a id="license"></a>
## 📄 License

This project is licensed under the [MIT License](./LICENSE).
