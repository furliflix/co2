---
version: alpha
name: CO2-design-system
based-on: DESIGN-apple.md
description: Canvas of Our Own (CO2) 的界面设计系统。继承 Apple 设计文档的骨架——单一蓝色强调、SF Pro 字阶、发丝线分隔、无装饰渐变、仅一种投影——但把它从"产品摄影优先的营销页"改造成"作品优先的绘画工具"。核心法则：画布周围的一切都是深色的，只有作品是亮的；UI 靠明度分层而不是描边和投影；强调色只在"当前激活"的东西上出现。

colors:
  # 表面 —— 深色主导，按明度递进分层
  void: "#121214"            # 画布外的工作台底色，比任何面板都暗
  surface-panel: "#1c1c1e"   # 工具栏、面板基色
  surface-raised: "#272729"  # 浮起的面板、弹出菜单（沿用原文档 tile-1）
  surface-pressed: "#2a2a2c" # 按下态（沿用原文档 tile-2）
  surface-sheet: "#3a3a3c"   # 滑杆轨道、输入框填充
  # 文字
  ink: "#f5f5f7"             # 标题、数值
  ink-body: "#e8e8ed"        # 正文
  ink-muted: "#a1a1a6"       # 次级说明、未选中标签
  ink-disabled: "#6e6e73"    # 禁用
  # 强调 —— 原文档规则：深色表面用 Sky Link Blue
  accent: "#2997ff"          # 当前工具、选中图层、焦点环
  accent-pressed: "#0071e3"  # 按下（原文档 primary-focus）
  # 线条
  hairline: "#3a3a3c"        # 面板分隔线 / 1dp
  hairline-soft: "#2c2c2e"   # 面板内部分组
  # 语义色（唯一允许的非品牌色，仅用于破坏性动作与错误）
  danger: "#ff453a"
  # 作品相关
  paper: "#ffffff"           # 新建画布默认底色
  checker-a: "#2c2c2e"       # 透明棋盘格
  checker-b: "#232325"

typography:
  # 移动端单位：sp。屏幕越大越收敛，不追求营销页的巨大字阶。
  display:
    fontSize: 34
    fontWeight: 600
    lineHeight: 1.15
    letterSpacing: -0.374
  title:
    fontSize: 21
    fontWeight: 600
    lineHeight: 1.19
    letterSpacing: 0.231
  body:
    fontSize: 17
    fontWeight: 400
    lineHeight: 1.47
    letterSpacing: -0.374
  label:
    fontSize: 14
    fontWeight: 600
    lineHeight: 1.29
    letterSpacing: -0.224
  caption:
    fontSize: 12
    fontWeight: 400
    lineHeight: 1.33
    letterSpacing: -0.12
  micro:
    fontSize: 10
    fontWeight: 400
    lineHeight: 1.3
    letterSpacing: -0.08

rounded:
  xs: 5
  sm: 8
  md: 11
  lg: 18
  pill: 9999

spacing:
  xxs: 4
  xs: 8
  sm: 12
  md: 16
  lg: 24
  xl: 32
  section: 48

components:
  top-bar:
    backgroundColor: "{colors.surface-panel}"
    height: 52
    title: "{typography.label}"
    action: "{typography.caption}"
  tool-bar:
    backgroundColor: "{colors.surface-panel}"
    height: 64
    item-size: 44
    item-radius: "{rounded.md}"
    item-active: "{colors.surface-sheet}"
    icon-active: "{colors.accent}"
    icon-idle: "{colors.ink-muted}"
  tool-dock:                  # 笔刷/橡皮等工具的参数浮动条
    backgroundColor: "{colors.surface-raised}"
    rounded: "{rounded.lg}"
    padding: 12
    shadow: "0 8 24 rgba(0,0,0,0.35)"
  mask-banner:                # 蒙版编辑时常驻在画布顶部
    backgroundColor: "{colors.surface-raised}"
    rounded: "{rounded.md}"
    icon: "{colors.accent}"
    padding: "8 12"
  brush-drawer:
    backgroundColor: "{colors.surface-raised}"
    width: 312
    scrim: "rgba(0,0,0,0.54)"
    row-height: 56
    row-active: "{colors.surface-sheet}"
    preview-tile: "{colors.paper}"
  brush-chip:
    backgroundColor: transparent
    backgroundColor-active: "{colors.surface-sheet}"
    textColor: "{colors.ink-muted}"
    textColor-active: "{colors.accent}"
    height: 30
    rounded: "{rounded.md}"
    padding: "0 12"
  color-well:                 # 当前笔色：浅色槽 + 内部色点
    size: 26
    well: "{colors.surface-sheet}"
    dot-size: 16
  slider:
    track-height: 4
    track: "{colors.surface-sheet}"
    track-active: "{colors.accent}"
    thumb: 22
    thumb-color: "{colors.ink}"
  color-swatch:
    size: 44
    rounded: "{rounded.pill}"
    ring: 2px "{colors.ink}"
  layers-panel:
    backgroundColor: "{colors.surface-raised}"
    rounded: "{rounded.lg}"
    row-height: 56
    row-active: "{colors.surface-sheet}"
    row-active-bar: 3px "{colors.accent}"
  layer-thumb:
    size: 40
    rounded: "{rounded.sm}"
  button-primary:
    backgroundColor: "{colors.accent}"
    textColor: "#ffffff"
    rounded: "{rounded.pill}"
    height: 44
    padding: "0 22"
  button-ghost:
    backgroundColor: transparent
    textColor: "{colors.ink}"
    rounded: "{rounded.md}"
    height: 44
  canvas-frame:
    backgroundColor: "{colors.void}"
    artwork-shadow: "0 10 40 rgba(0,0,0,0.5)"
  sheet:
    backgroundColor: "{colors.surface-raised}"
    rounded: "18 18 0 0"
    scrim: "rgba(0,0,0,0.5)"
---

## Overview

CO2 把 Apple 文档的核心审美搬进绘画工具：**UI 退后，作品说话**。区别在于 Apple 让"产品渲染图"成为主角，CO2 让"用户正在画的画"成为主角。所以工作区必须整体压暗——近黑的面板、比面板更暗的工作台、只有画布本身是亮的。眼睛不该在调色时被 UI 干扰。

原文档的三条硬规则在 CO2 里继续生效，且是我们和普通"安卓工具 App"拉开差距的地方：

1. **只有一个强调色。** 所有"当前激活"的状态（选中的工具、选中的图层、焦点环、滑杆已填充段）都是 `{colors.accent}`。不是两种强调色、不是五种状态色。
2. **没有阴影，只有浮层有阴影。** 面板之间靠 `{colors.hairline}` 一条 1dp 线隔开，或用 `surface-panel` → `surface-raised` 的明度差分开。投影只给真正浮在画布之上的东西：工具参数条、弹出菜单、图层滑出面板。
3. **不做装饰性渐变。** 没有渐变背景、没有发光按钮、没有彩色阴影。

原文档里"Action Blue (#0066cc) 用于浅色表面"这条规则在这里自动切换成它的深色变体 `{colors.accent}` = `#2997ff`（原文档的 `primary-on-dark`）。这是文档自己写明的规则，不是我们新增的。

## 与营销页的关键差异：密度

原文档的 80px 区块内边距、56px 标题、每屏一个产品，在工具里完全不能照搬。CO2 的密度规则：

| 场景 | 密度 |
|---|---|
| 欢迎 / 空状态 / 关于 | 宽松。`display` 34sp 标题、48dp 边距、17sp 正文 |
| 顶栏 / 面板标签 | 紧凑。12–14sp，行高 1.29 |
| 工具参数（数值、滑杆） | 最紧凑。12sp 数值 + 10sp 单位 |
| 触控目标 | 视觉 40–44dp，可点区域不低于 44dp |
| 面板内边距 | 12dp；面板间距 8dp |
| 分组间距 | 4dp（紧）/ 12dp（松） |

一句话：**叙述性文字用原文档的节奏，控件用工具的节奏。**

## 两套配色

主界面右上角切换外观，三档：跟随系统 / 浅色 / 深色。两套不是简单反色：

- **深色**：工作台 `#121214`、面板 `#1C1C1E`、浮层 `#272729`，强调色用深色专用的 `#2997FF`。
- **浅色**：工作台 `#E8E8EB`（不是纯白，白纸才浮得起来）、面板与浮层 `#FFFFFF`，强调色回到原文档的 Action Blue `#0066CC`；浅色下浮层靠发丝线而不是阴影分层，投影透明度从 35% 降到 12%。

**字号必须随主题微调**：同样的 14px，浅色字压在深底上会视觉「发胀」，看起来比浅色模式大一号。所以深色模式字号收回 2%、字距加 0.06px，两边看上去才一致。这是两套配色唯一不能共用的一组数值。

## Colors

- `{colors.void}` —— 画布外的工作台。整个 App 最暗的一层，让白纸"浮"起来。
- `{colors.surface-panel}` —— 顶栏、工具栏、常驻面板。大面积出现，必须够暗但不至于死黑。
- `{colors.surface-raised}` / `{colors.surface-sheet}` —— 浮层与按下态。明度差一档就够读出层次，永远不需要描边。
- `{colors.accent}` —— 只出现在"当前"三处：激活工具图标、选中图层左侧 3dp 竖条、滑杆已填充段。
- `{colors.danger}` —— 全局唯一的语义色，只给删除图层、清空画布这类不可逆动作的确认按钮。它不属于品牌，是系统语义。

**禁止**：为笔刷颜色提供任何 UI 色。颜色只存在于色板与画布上；UI 永远是中性+单一蓝。

## Typography

继承原文档的字阶比例，但只保留 6 档（营销页的 15 档在 6 英寸屏上没有意义）：

- `{typography.display}` 34/600 —— 欢迎页标题、空状态标题。
- `{typography.title}` 21/600 —— 对话框标题、面板大标题。
- `{typography.body}` 17/400 —— 对话框正文、设置项说明、空状态副文。**不降到 16**，这是原文档定下的阅读节奏。
- `{typography.label}` 14/600 —— 顶栏文件名、面板分组标题、按钮文字。
- `{typography.caption}` 12/400 —— 数值、提示、图层名。
- `{typography.micro}` 10/400 —— 单位（px、%）、角标。

负字距只用在 17sp 及以上（沿用原文档"17px 以下是 0 或更小幅度"的原则）。中文字符不要额外加负字距，交给系统字体处理。

字体族：Flutter 默认的 Roboto 在中文环境会回退到系统字体。CO2 的字体策略是**用系统 UI 字体**（Android 上是 Roboto + 机型的 Cinese 字体），不打包第三方字体——保证体积、保证中文字形正确，也和原文档"用系统字体代替 SF Pro"的思路一致。

## 主界面

主界面只有一件事：新建画布。上面是 CO2 字标和一句话副标题，下面分三段：

- **纸张**（A5–A2）：给打印用，卡上标毫米和实际像素。A3/A2 降低 dpi，把像素量压在手机内存能承受的范围。
- **数字**（插画 3:4 / 方图 1:1 / 屏幕 9:16）：屏幕用。
- **像素画**：打开自选分辨率面板，常用方图一键选，也能自己填宽高（8–2048）。

标题右侧是**竖 / 横**切换，整体交换宽高——同一张 A4 竖构图和横构图是两种用途，不该要求用户自己心算。方形画布不受切换影响。

每张卡里有一个按真实比例缩小的白纸预览，比写数字更快认出来。

不要在主界面堆最近文件、模板、教程——没有持久化之前那些都是假的。

## 工具与笔刷

底栏五个位置：画笔、橡皮、填充、吸管、颜色。图层入口在顶栏，不重复占位。

- **画家类工具**（画笔/橡皮）浮出一条参数卡：当前笔刷（带笔迹预览）+ 大小 + 不透明度。橡皮没有笔尖可选，卡片收起笔刷入口。
- **笔刷库是左侧抽屉**，由参数卡上的当前笔刷按钮打开。笔刷会不断增加（尤其导入 .abr 之后），排成一行的胶囊条撑不住，也没法给预览。抽屉里按「内置 / 导入」分组，每支笔显示真实笔迹预览和一句特征说明。**不要用边缘滑动打开**——安卓返回手势占着屏幕边缘，会和画布双指手势打架。
- **填充**只浮出容差一行（16% 默认）。容差按可见合成结果取样，不是按当前图层。
- **吸管**不浮卡片，点按或拖动直接取色，取到的颜色立刻成为当前笔色。
- **当前笔色**在工具栏里是"浅色槽 + 内部色点"的同心圆，不只是一圈描边——近黑的笔色在深色底上只靠描边会被读成一个空心的圆。

笔尖的视觉签名必须彼此可辨，否则等于只有一种笔：钢笔是硬边等宽，铅笔有颗粒且偏浅，书法笔是 45° 平头（横细竖粗），刷子是软边。导入的 .abr 笔尖沿用同一套参数条，只在笔尖行多出若干条目。

**蒙版入口**：图层面板里是一行显式的「蒙版 / 状态 / 添加蒙版」，不再只靠一个对比度图标——图标认不出、也没有文字说明。

**蒙版编辑提示条**：蒙版里画笔和橡皮的语义是反的（画笔遮住、橡皮恢复）。这个反直觉的状态必须在画布上常驻提示，否则用户会以为画笔坏了——所以它不是 toast，是一条带退出按钮的浮条。

**取色面板**：一个输入框同时接受十六进制和潘通色号——用户不应该为了输入一个颜色去数色块；下面一条潘通近似色横条给的是「看着选」，输入框给的是「知道要哪个」。潘通色值必须标注为近似，不能假装是官方数据。

**笔刷参数面板**：间距、硬度、流量、收笔——这四个是「手感」，不是「形状」。面板里必须写清楚「只影响之后的笔迹」，否则用户会以为滑动滑杆能让已经画好的线变样。每种笔尖各自记忆参数，切回时恢复，不要求用户在两种笔刷之间来回调。

**效果面板**：滤镜和光影是「边调边看」的工具，所以抽屉高度压到 58%，画布必须留在视野里。所有参数都是非破坏性的：只影响合成，不改像素，因此不进撤销栈，靠面板里的「重置」兜底。

**导出面板**：格式用胶囊列出，选中的格式下面跟一句人话说明（"无损，带白底"/"位图内嵌，非矢量化"）。要让用户知道 SVG 不是矢量化的，而不是导出后才发现。

## Layout

- 顶栏 52dp，底部工具栏 64dp（单手可及），笔刷参数条浮在工具栏上方、画布下方 12dp。
- 画布不占满：四周留 16dp 的 `{colors.void}` 呼吸边，让"画"和"工具"之间永远有一条暗色间隙。
- 画布自身带 `{component.canvas-frame}` 的投影——这是系统里唯一给画作加的阴影，作用是让白纸和暗背景分离，对应原文档"产品图落在平面上才加投影"。
- 面板圆角：常驻面板 0，浮层 `lg`(18)，工具项 `md`(11)，按钮 `pill`。

## Elevation

| 层级 | 处理 | 使用 |
|---|---|---|
| 平 | 无阴影无描边 | 顶栏、底部工具栏、常驻面板 |
| 发丝分隔 | 1dp `{colors.hairline}` | 面板边界、列表行之间 |
| 浮层 | `0 8 24 rgba(0,0,0,0.35)` | 工具参数条、菜单、底部 sheet |
| 画作 | `0 10 40 rgba(0,0,0,0.5)` | 画布本身，唯一给内容的阴影 |

## Motion

- 按下：`scale(0.95)`，100ms（原文档的系统级微交互）。
- 面板滑出：240ms，`Curves.easeOutCubic`。
- 工具条淡入：160ms。
- 笔迹：**不插动画**。笔迹必须零延迟地跟随手指/笔尖；任何"平滑动画"在绘画工具里都是缺陷。

## 交互与笔刷规则（产品要求，非视觉）

- 单指 = 画。双指 = 平移/缩放。三指轻点 = 撤销（与 Procreate 一致），三指下滑 = 重做。
- 压感：采 Android `MotionEvent` 的 pressure，低端屏无压感时按 1.0 处理，按速度衰减宽度。
- 橡皮：不换颜色，走独立合成模式，保证擦除后能露出下方图层。
- 撤销栈上限 20 步（图像快照内存换实现简单，后续替换为笔迹重放）。

## Flutter / Android 落地对照

| 原文档 CSS | CO2 (Flutter) |
|---|---|
| px | dp（`MediaQuery` 逻辑像素） |
| 字体 px | sp |
| `backdrop-filter: blur()` | `BackdropFilter` + `ImageFilter.blur`，仅浮层用 |
| `box-shadow` | `BoxShadow`，仅浮层/画作用 |
| `border-radius: 9999px` | `BorderRadius.circular(999)` |
| `letter-spacing` | `TextStyle.letterSpacing`（单位即逻辑像素） |
| `transform: scale(.95)` | `AnimatedScale`，100ms |

## 第二期鸿蒙移植注意

- dp → vp、sp → fp 是 1:1 的概念映射，token 数值不用改。
- `BackdropFilter` 在鸿蒙上换 `backgroundBlurStyle`，效果等价且更省电。
- 顶栏、底部工具栏、面板、画布的分层结构不变；只有渲染画布的 `CustomPainter` 在鸿蒙上建议改走 `XComponent` + GLES，届时仅替换渲染后端，不动 UI 层。

## Do's and Don'ts

**Do**
- 用 `{colors.accent}` 标记"当前"，别用它装饰。
- 靠明度分层（void → panel → raised → sheet），少画线。
- 画作永远比 UI 亮；UI 永远比画作暗。
- 数值用 12sp + 10sp 单位，左对齐，避免跳动。
- 破坏性动作才用 `{colors.danger}`，并且必须二次确认。

**Don't**
- 不要在画布周围放渐变、纹理或彩色光晕。
- 不要给常驻面板加投影。
- 不要引入第二个品牌色；笔刷颜色不许渗进 UI。
- 不要把营销页的 80px 区块间距搬进面板。
- 不要给笔迹加过渡动画。
- 不要用纯黑 `#000000` 做面板；工作台 `#121214` 已是最暗，纯黑会和画作阴影糊在一起。
