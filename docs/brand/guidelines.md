# 芯温 · ChipTemp — 品牌标志使用规范（Logo Guidelines）

## 1. 标志核心与版本矩阵

- **核心概念（Silicon Degree `°C`）**：以带 45° 晶圆定位倒角的 Apple Silicon 封装轮廓构成字母 **`C`**，右上角 Pin-1 位置嵌入温标圆环 **`°`**——将 **Chip（芯片）**、**`°C`（摄氏度）**与**核心热源测点**凝练为单一几何图形。
- **标准版式**：
  - **横版主组合标（Horizontal Lockup）**：用于 GitHub `README.md` / `README_EN.md`、官网顶栏及宽幅文档封面。
  - **竖版组合标（Stacked Lockup）**：用于居中开屏、关于弹窗、方形海报或社交媒体卡片。
  - **独立图形标（Symbol）**：用于 macOS App Icon、菜单栏图标（Template Image）、Favicon 及社交头像。
  - **独立字标（Wordmark）**：用于空间受限且已有图形曝光的横条标题。

| 应用场景 | 浅色背景推荐文件 | 深色背景（Dark Mode）推荐文件 |
| :--- | :--- | :--- |
| **GitHub README / 网页顶栏** | `kit/source/chiptemp-logo-horizontal-color.svg` | `kit/source/chiptemp-logo-horizontal-on-dark.svg` |
| **居中弹窗 / 竖版封面** | `kit/source/chiptemp-logo-stacked-color.svg` | `kit/source/chiptemp-logo-stacked-on-dark.svg` |
| **通用独立图形（≥ 28 px）** | `kit/source/chiptemp-symbol-color.svg` | `kit/source/chiptemp-symbol-on-dark.svg` |
| **macOS 菜单栏（16–18 px 单色）** | `kit/source/chiptemp-symbol-menubar-template.svg`（配合 `isTemplate = true` 自动适配明暗菜单栏） | 同左 |
| **macOS 应用打包图标** | `kit/macos/AppIcon.icns`（含 16 px 至 1024 px 全尺寸 Retina 图层） | 同左 |
| **浏览器 Favicon / PWA** | `kit/web-icons/favicon.ico` · `favicon.svg` · `apple-touch-icon.png` | 同左（自带硅晶黑圆角底板，明暗标签栏通吃） |
| **单色印刷 / 激光蚀刻** | `kit/digital/chiptemp-symbol-black.svg` | `kit/digital/chiptemp-symbol-white.svg`（已做 4% 反白防晕微缩补偿） |

---

## 2. 安全留白（Clear Space）

四周最小安全留白为 **`1 × D`**（其中 `D` 为图形右上角 **`°` 温标圆环的外径**，在 `256` 标准画布中等同于 `92` 单位；横版组合标亦可以字标大写高度 `Cap Height` 的 **`0.5 × H`** 为基准）。留白随标志等比缩放，禁止紧贴容器边缘或其他文字勋章。

---

## 3. 最小使用尺寸（Minimum Size）

| 版式 | 屏幕显示（Screen） | 印刷物料（Print） | 备注 |
| :--- | :--- | :--- | :--- |
| **横版组合标** | 最小宽度 `110 px`（高度 `≈ 30 px`） | 最小宽度 `26 mm` | 小于此尺寸请改用独立图形标 |
| **竖版组合标** | 最小宽度 `84 px` | 最小宽度 `20 mm` | 保障 `ChipTemp` 字标孔洞清晰 |
| **独立图形标** | `16 px × 16 px` | `5 mm × 5 mm` | `16–24 px` 场景优先使用像素对齐专修版 `chiptemp-symbol-small-color.svg` 或 `menubar-template` |

---

## 4. 品牌标准色（Colour Palette）

| 色名 | 角色 | HEX | RGB | CMYK | Pantone（近似参考） | 对比度参考 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Silicon Obsidian（硅晶黑）** | 主深色 / `C` 封装 / 字标 / 图标底板 | `#16191D` | `22, 25, 29` | `78, 68, 58, 76` | `Pantone Black 6 C` | 对纯白 `17.5 : 1` |
| **Thermal Copper（芯温琥珀铜）** | 浅底主强调色 / `°` 温标环 | `#E85D2A` | `232, 93, 42` | `0, 74, 88, 4` | `Pantone 1655 C` | 对纯白 `3.51 : 1` |
| **Luminous Copper（暗夜亮铜）** | 深底 UI 提亮色 / Dark Mode `°` 环 | `#FF6B35` | `255, 107, 53` | `0, 66, 84, 0` | `Pantone 1645 C` | 对硅晶黑 `6.82 : 1` |
| **Ceramic White（陶瓷白）** | 深底反白主图形与字标 | `#F5F7FA` | `245, 247, 250` | `3, 2, 1, 0` | — | 对硅晶黑 `16.4 : 1` |
| **Anodized Rim（阳极边框灰）** | macOS 图标圆角微边框 | `#2C323B` | `44, 50, 59` | `71, 60, 48, 48` | `Pantone 432 C` | 暗色壁纸边界分离 |

> **光学抗光晕说明（Irradiation Compensation）**：白色图形在深色背景上会因视网膜光渗显得更粗。凡在深色背景（`#16191D`、`#0D1117` 等）展示，务必使用 `*-on-dark.svg` 或 `chiptemp-symbol-white.svg`（已将 `C` 线宽由 `46` 微缩至 `44` 单位、温标环内孔由 `r=19` 扩大至 `r=20.5`），切勿直接把浅底文件强行反色。

---

## 5. 品牌配套字体（Typography）

- **标志字标**：`ChipTemp` 字标为全路径独立几何绘制（三次贝塞尔曲线 + 水平笔画光学减细 + 圆形越界补偿），**零外部字体文件依赖，无任何商业字库侵权风险**。
- **界面与文档配套字体**：
  - macOS 原生界面：系统 `SF Pro` / 温度数值使用 `SF Mono`（或 `.monospacedDigit()` 等宽数字，防止温度跳变时布局抖动）。
  - 网页与开源文档：英文标题/正文推荐 `Inter`（SIL OFL 开源授权），代码与 CLI 输出推荐 `JetBrains Mono`（SIL OFL），中文回退 `PingFang SC`。

---

## 6. 禁止事项（Don'ts）

1. **禁止拉伸或改变比例**：不得非等比缩放图形或单独放大/缩小右上角 `°` 圆环。
2. **禁止随意改色或添加廉价特效**：不得使用刺眼警报正红（`#FF0000`）、高饱和霓虹渐变、外发光或投影。
3. **禁止用普通打字替代字标**：不得用现成字库直接敲出 `ChipTemp` 替代组合标中的定制字标路径。
4. **禁止破坏左下 45° 定位倒角**：左下倒角是硅晶封装（Silicon Package）的核心识别特征，不得将其改成普通圆角或直角。
5. **禁止在复杂图片上裸放无底板彩色标**：杂乱背景上请使用带 `#16191D` 圆角容器的 `chiptemp-app-tile-color.svg` 或纯白反白版。

---

## 7. 移交与合规核验清单（Handover Notes）

- **SVG 质量审计**：全套核心矢量母版经 `svg_audit.py` 检测均为 **100/100**（纯闭合 `<path>`、无 `<text>`、无滤镜、无位图嵌入、真实 `evenodd` 镂空孔洞）。
- **上线前建议事项**：
  - 如计划申请注册商标，建议在目标法域（CNIPA / USPTO 等）进行图形与文字商标近似检索。
  - 如需制作实体周边（贴纸、金属铭牌、印刷品），印刷前请以实体 Pantone 色卡对 `1655 C` / `Black 6 C` 进行打样校色。
