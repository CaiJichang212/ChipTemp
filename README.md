<div align="center">
  <img src="docs/brand/kit/macos/chiptemp-macos-appicon-1024.png" alt="ChipTemp (芯温) Logo" width="120" />
  <h1>芯温 · ChipTemp</h1>
  <p>
    <strong>面向 Apple Silicon MacBook Air 的轻量级本机温度监控工具 · 零联网、纯本地、只读采集</strong>
  </p>
  <p>
    <em>Lightweight local temperature monitor for Apple Silicon MacBook Air — offline-first, read-only sensor telemetry, and native macOS SwiftUI UX.</em>
  </p>

  <p>
    <strong>简体中文</strong> | <a href="./README_EN.md">English</a>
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
    <a href="#screenshots">界面预览</a> •
    <a href="#features">核心特性</a> •
    <a href="#architecture">架构流程</a> •
    <a href="#comparison">设计对比</a> •
    <a href="#quick-start">快速开始</a> •
    <a href="#cli-reference">工具链与结构</a> •
    <a href="#boundaries">MVP 边界</a> •
    <a href="#releases">版本演进</a> •
    <a href="#license">开源协议</a>
  </p>
</div>

---

> **一句话定位**：只读采集 Apple Silicon 硬件温度传感器 → 经 `MacWatchCore` 校验、调度与缺口感知存储 → 在原生 macOS 菜单栏、Popup 与 Dashboard 中低能耗实时呈现与趋势回看。

<a id="screenshots"></a>
## 🖼️ 界面预览

<table>
  <tr>
    <td align="center" width="60%">
      <img src="assets/App界面-总览.png" alt="芯温总览 Dashboard" width="100%" />
      <br />
      <sub><strong>总览（Dashboard）</strong>：实时汇总最高温度、各硬件域读数与近 1 小时趋势</sub>
    </td>
    <td align="center" width="40%">
      <img src="assets/App界面-主弹窗.png" alt="芯温菜单栏主弹窗 Popup" width="240" />
      <br />
      <sub><strong>菜单栏弹窗（Popup）</strong>：常驻菜单栏，一键速览全域温度</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="assets/App界面-设备-CPU.png" alt="CPU 温度详情与趋势" width="100%" />
      <br />
      <sub><strong>CPU 详情与趋势</strong>：最高/平均切换、峰值统计、原始 SMC 键与多时段曲线</sub>
    </td>
    <td align="center">
      <img src="assets/App界面-设备-电池.png" alt="电池温度详情与趋势" width="100%" />
      <br />
      <sub><strong>电池详情与趋势</strong>：IORegistry 只读采集、采样间隔与区间统计</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="assets/App界面-兼容性.png" alt="兼容性与传感器能力检测" width="100%" />
      <br />
      <sub><strong>兼容性检测</strong>：机型与芯片识别、各温度源原始键与可用状态一览</sub>
    </td>
    <td align="center">
      <img src="assets/App界面-设置.png" alt="芯温设置窗口" width="380" />
      <br />
      <sub><strong>偏好设置</strong>：语言/外观即时切换、单位、刷新间隔、菜单栏指标与会话历史清理</sub>
    </td>
  </tr>
</table>

<a id="features"></a>
## ✨ 核心特性

- **跨域只读温度采集**：覆盖 CPU、GPU、内置 SSD/NAND、电池、系统最热与原始传感器温度；基于 `StatsAdapter` 与最小 `StatsAdapterIOHID` 桥接隔离上游 `Vendor/Stats` 只读思路，**零 privileged helper、零 SMC 写操作、零风扇控制**。
- **诚实状态与缺口语义**：不可读或异常指标明确显示为 `unsupported`、`readFailed` 或 `stale`（自动过滤 `0°C` 等无效值，合法温度上限提升至 `128°C`），**绝不伪造 `0°C`、空白、旧值或估算值**；睡眠、唤醒、暂停造成的数据缺口在趋势图中不补造、不跨缺口连线。
- **原生 macOS 体验与双语切换**：内置原生系统应用菜单与标准窗口快捷键（`⌘W`、`⌘,`、`⌘Q`）；支持**跟随系统 / 简体中文 / English** 应用内即时切换，打包 SwiftPM 本地化资源 bundle。
- **默认本地隐私保护**：不联网、不上传，不记录用户文件名、网络内容、窗口标题或进程列表；会话历史仅限本次运行，写入用户 Application Support 下的 `MacWatch/session-history.sqlite`，异常时自动退回内存仓库。
- **完整验收与边界门禁**：提供单次温度诊断 CLI（`--probe-temperature-once`）、9 大验收场景（`--acceptance-run`）以及自动化 Stats 边界扫描脚本 `verify_stats_boundary.sh`。

当前支持的温度指标：
- `cpu.temperature.hottest` / `cpu.temperature.average`
- `gpu.temperature.hottest` / `gpu.temperature.average`
- `ssd.temperature.internal`
- `battery.temperature`
- `system.temperature.hottest`
- `sensor.temperature.raw`

<a id="architecture"></a>
## 📐 架构与数据流

```mermaid
flowchart LR
    S1["StatsAdapter\nHID / SMC / NVMe / Battery"] --> S2["MacWatchCore\n校验 / 调度 / 能力检测"]
    S2 --> S3["SampleBus &\nSQLite 会话历史"]
    S3 --> S4["MacWatchApp\n菜单栏 / Popup / 趋势"]
    S2 -.->|隔离边界| S5["verify_stats_boundary.sh\n静态边界门禁"]
```

- **UI 层（`MacWatchApp`）**仅访问自有 runtime、store、repository 与 settings，不直接接触 IOKit、SMC、IOReport、DiskArbitration、SQLite 或 `Vendor/Stats`（外显产品品牌已迁移为 **芯温 / ChipTemp**，内部 SwiftPM target 保持 `MacWatchApp` / `MacWatchCore` 既有模块名）。
- **核心层（`MacWatchCore`）**内部统一采用摄氏度，UI 层按用户设置转换摄氏/华氏；单个采集器失败不影响其他指标或 App 稳定性。
- **适配层（`StatsAdapter` + `StatsAdapterIOHID`）**仅负责只读采集，不写数据库、不发通知、不访问网络、不持有 UI 状态。

<a id="comparison"></a>
## ⚡ 设计对比

| 维度 | 传统全功能监控套件 | 芯温 (ChipTemp) |
| :--- | :--- | :--- |
| **监控范围** | CPU/内存/网络/磁盘/进程全量常驻，背景开销高 | 聚焦 Apple Silicon 本机温度主链路，低能耗采样（5/10/30 秒可调） |
| **权限与安全** | 常需安装 privileged helper、SMC 写权限或后台 daemon | **纯只读采集**，无 privileged helper、无风扇控制、无 SMC 写操作 |
| **隐私与联网** | 往往含自动更新、外部 IP、云同步或遥测路径 | **默认零联网**，仅记录本次运行会话内的本地温度数据 |
| **异常值表达** | 常见读取失败归零、静音回退旧值或跨缺口连线 | 严格区分 `unsupported` / `readFailed` / `stale`，过滤 `0°C` 无效值并保留缺口 |
| **多语言与原生感** | 配置入口分散，语言切换常需重启 | 精简 Popup / Dashboard，支持 `⌘W`/`⌘,`/`⌘Q` 与中英即时切换 |

<a id="quick-start"></a>
## 🚀 快速开始

### 1. 环境准备
- macOS 13 Ventura 或更高版本（MVP 验收目标为 Apple Silicon MacBook Air，其他 Mac 依赖运行时能力检测）。
- Xcode Command Line Tools 与 Swift 5.9 toolchain。
- （可选）如需使用 OpenSpec 规格流程，需 Node.js `>= 20.19.0` 与 `npm`。

### 2. 克隆与初始化 submodule
```bash
git clone https://github.com/CaiJichang212/ChipTemp.git
cd ChipTemp
git submodule update --init --recursive
```

### 3. 构建、测试与启动
```bash
./scripts/build.sh
./scripts/test.sh
./scripts/run.sh
```

### 4. 单次真实温度探测（JSON Lines）
```bash
./scripts/probe_temperature_once.sh
```

<a id="cli-reference"></a>
## 🔧 工具链、验收与目录结构

<details>
<summary><strong>点击展开：脚本速查、验收场景、OpenSpec 指南与目录树</strong></summary>

#### 常用脚本

| 脚本 | 核心作用 |
| :--- | :--- |
| `./scripts/build.sh` | 执行 `swift build` |
| `./scripts/test.sh` | 执行 `swift test` 并运行 `./scripts/verify_stats_boundary.sh` |
| `./scripts/run.sh` | 打包并打开优化版 `dist/ChipTemp.app`（默认 release，支持 `--configuration debug`） |
| `./scripts/package_app.sh` | 生成 `dist/ChipTemp.app`（默认 debug，支持 `--configuration release`、`--skip-build`、`--binary`、`--output`） |
| `./scripts/probe_temperature_once.sh` | 执行一次真实温度探测并输出 JSON Lines |
| `./scripts/run_stage7_acceptance.sh` | 运行阶段 7 验收并生成 `dist/stage7-summary.json` |
| `./scripts/preflight_distribution.sh` | 检查签名、公证配置和 Gatekeeper 状态（支持 `--identity`、`--notary-profile`） |
| `./scripts/openspec.sh` | 管理本地 OpenSpec 运行时（`enable` / `disable` / `status` / `update`） |

> `package_app.sh` 会自动打包 SwiftPM 生成的 `MacWatch_MacWatchApp.bundle` 本地化资源；使用 `--binary` 复用自定义二进制时，同级目录必须包含该 bundle。

#### 验收 CLI 入口

```bash
swift run MacWatchApp --probe-temperature-once
swift run MacWatchApp --acceptance-run probe-status
```

支持的 `--acceptance-run` 场景：`probe-status`、`dashboard-open`、`popup-open`、`trend-query`、`sleep-wake-simulated`、`first-run-guide`、`launch-main-window-on-start-enabled`、`launch-main-window-on-start-disabled`、`resources-steady-state`。

分发预检依赖本机 Developer ID 证书和公证配置；缺少凭据时返回 `blocked`，不等同于温度主链路失败。

#### OpenSpec 精简工作流（面向 Codex）

- `./scripts/openspec.sh enable | disable | status | update`
- `core` 流程常用指令：`/opsx:explore`（理清思路）→ `/opsx:propose <change-name>`（生成方案）→ `/opsx:apply <change-name>`（实现）→ `/opsx:sync <change-name>`（同步主规格）→ `/opsx:archive <change-name>`（归档收口）。

#### 项目目录结构

```text
MacWatch/
├── Package.swift
├── Sources/
│   ├── MacWatchApp/          # App 入口、菜单栏、窗口、Popup、本地化资源和验收 CLI
│   ├── MacWatchCore/         # 领域模型、采样调度、实时状态、SQLite 会话历史和设置
│   ├── StatsAdapter/         # Stats 可复用只读采集逻辑的隔离适配层
│   └── StatsAdapterIOHID/    # HID Sensors 最小 Objective-C 只读桥接
├── Tests/
│   ├── MacWatchAppTests/
│   ├── MacWatchCoreTests/
│   └── StatsAdapterTests/
├── Vendor/
│   └── Stats/                # 只读上游源码参考（Git submodule）
├── assets/                   # 应用界面截图
├── docs/
│   ├── brand/                # 品牌规范、纯矢量 Logo 套件与 macOS AppIcon.icns
│   ├── origin/               # 需求、架构、开发复盘与 Stats 复用文档
│   ├── architecture/         # 架构边界与温度源审计文档
│   └── superpowers/plans/    # 阶段计划
├── openspec/                 # OpenSpec 配置与主规格
└── scripts/                  # 构建、测试、打包、运行、验收和边界扫描脚本
```

</details>

<a id="boundaries"></a>
## 🔒 MVP 边界与隐私约束

| 范围 | 说明 |
| :--- | :--- |
| **MVP 包含** | 本机温度采集、能力检测、状态展示、菜单栏/Popup/Dashboard/兼容性页/详情趋势页/首次启动引导/基础设置、本次运行会话历史、缺口处理、默认本地隐私保护 |
| **设置项** | 启动时打开主窗口、温度单位（°C / °F）、刷新间隔（5 / 10 / 30 秒）、默认趋势范围、菜单栏显示指标（最热/CPU/GPU/SSD/电池）、语言（跟随系统/中文/English）、外观（跟随系统/浅色/深色） |
| **明确不做** | 非温度资源监控、内存温度指标、进程统计、告警、导出、云同步、远程监控、Widget、长期跨会话历史、风扇控制、privileged helper、SMC 写操作 |
| **Stats 禁用路径** | `Reader` / `Module` 完整生命周期、`DB.shared`、LevelDB、Remote、Updater、通知、外部网络路径 |

<a id="releases"></a>
## 📈 版本演进

| 版本 | 核心里程碑 |
| :--- | :--- |
| **`v0.2`** | 新增中英双语本地化与即时切换、打包本地化资源 bundle；精简 Popup/Dashboard 温度 UI；重构系统原生菜单栏并接入 `⌘W` / `⌘,` / `⌘Q` 快捷键；修复 `0°C` 无效值校验与历史数据清理逻辑，合法温度上限更新至 `128°C`；接入 OpenSpec 支持与开发复盘文档 |
| **`v0.1.0-friends-test.1`** | 完成 MVP 阶段 1–7 主链路与朋友测试包，修复温度详情页跨域指标选择与传感器分类问题 |

## 🤝 参与贡献与支持

运行完整本地测试与边界检查：

```bash
./scripts/test.sh
```

运行单个测试 target 或用例：

```bash
swift test --filter MacWatchCoreTests
swift test --filter TemperatureSchedulerTests/testName
```

更多设计与复盘文档：
- [MacWatch MVP 版需求文档](./docs/origin/MacWatch_MVP版需求文档.md)
- [MacWatch 技术架构文档](./docs/origin/MacWatch_技术架构文档.md)
- [Stats 复用策略](./docs/origin/Stats复用策略.md)
- [Stats 边界说明](./docs/architecture/stats-boundary.md)
- [MacWatch 开发复盘与可复用工程经验](./docs/origin/MacWatch_开发复盘与可复用工程经验.md)

如果这个项目对你有帮助，欢迎点一颗 **Star ⭐** 支持持续迭代！

[![Star History Chart](https://api.star-history.com/svg?repos=CaiJichang212/ChipTemp&type=Date)](https://star-history.com/#CaiJichang212/ChipTemp&Date)

---

<a id="license"></a>
## 📄 开源协议

本项目基于 [MIT License](./LICENSE) 协议开源。
