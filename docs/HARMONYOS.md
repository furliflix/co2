# CO2 鸿蒙（HarmonyOS NEXT）移植方案

## 结论

走 Flutter-OH（OpenHarmony 版 Flutter），**不改 Dart 业务代码**。
目标产物是 `.hap`，上架华为应用市场。

不要选的两条路：

- **ArkTS 重写**：等于重做一个软件，画布渲染、笔刷引擎、ABR 解析全部要重写。
- **WebView/PWA 套壳**：审核容易被打回（纯网页壳），性能也撑不起笔刷。

## 版本策略（重要）

Flutter-OH 由 OpenHarmony 跨平台框架 PMC 下的 CPF-Flutter SIG 维护（2026 年 1 月成立），
与上游 Flutter 有约 **4 个月滞后**。截至 2026 年 11 月：

| 分支 | 状态 |
|---|---|
| 3.22.3+ohos-1.1.6 | 最成熟，三方插件兼容最好 |
| 3.27.4+ohos-1.0.9 | 稳定 |
| 3.35.7+ohos-1.0.5 | 稳定 |
| **3.41.9+ohos-1.0.2** | **最新稳定（建议钉这里）** |
| 3.44 / 3.47 | 预览 / canary |

要求 DevEco Studio ≥ 26.0.0、compileSdk 26.0.0、runtime SDK 5.0.5(17)。

**当前代码用 Flutter 3.50**，所以移植时是「降版本」，不是升。已做的前置工作见下节。

## 代码侧已做的准备

- **`lib/ui_kit.dart` 单点导出**：所有 Widget 只 import `package:co2/ui_kit.dart`。
  - 现在：`export 'package:material_ui/material_ui.dart';`
  - 鸿蒙分支：改成 `export 'package:flutter/material.dart';`（3.41 里 Material 还在 framework 内）
  - 然后 `pubspec.yaml` 删掉 `material_ui` 依赖。**全项目只改一处**。
- 平台相关代码已经隔离：
  - `lib/paint/document/document_store.dart`（dart:io + path_provider）
  - `lib/paint/paint_screen.dart` 里的 `kIsWeb` 分支
  - `lib/main.dart` 里的系统栏样式
- `archive`、`image` 是纯 Dart，鸿蒙上直接可用；ABR 解析器不依赖平台。

## 移植步骤

### 1. 环境

1. 装 DevEco Studio（含 HarmonyOS SDK、hvigor）。
2. 装 Flutter-OH：
   ```bash
   git clone -b 3.41.9+ohos-1.0.2 https://gitcode.com/CPF-Flutter/flutter_flutter.git ~/flutter-ohos
   export PATH="$HOME/flutter-ohos/bin:$PATH"
   flutter doctor -v      # 应能看到 HarmonyOS toolchain
   ```
3. `flutter config --ohos-sdk <DevEco 里的 SDK 路径>`（具体参数以该分支 README 为准）。

### 2. 生成 ohos 平台目录

```bash
cd app
flutter create --platforms ohos .
```

生成 `app/ohos/`（entry 模块、module.json5、签名配置）。

### 3. 依赖替换

| 插件 | 鸿蒙方案 |
|---|---|
| `path_provider` | 官方 OHOS 分支（社区已适配）；目录语义与 Android 一致 |
| `file_picker` | OHOS 移植版（对应 `@ohos.file.picker`）；失败则用 ArkTS MethodChannel 自写 |
| `share_plus` | OHOS 移植版（对应 `systemShare`）；同上 |
| `material_ui` | **删除**，改 `ui_kit.dart` 一行 |

三条自写通道的兜底实现都不复杂（选文件、分享字节、取沙箱目录），接口面各 20 行左右。

### 4. 构建与签名

```bash
flutter build hap --release
```

签名需要：
- 华为开发者账号（个人/企业实名）
- p12 证书 + .cer + .p7b profile（AGC 后台生成，或用 DevEco 自动签名）
- 设备调试需在 AGC 登记设备的 UDID

### 5. 上架要求

- **应用备案**（工信部 App 备案，2023 年起强制）
- 隐私政策、权限说明（相册/文件/存储）
- 软件著作权（非强制，但审核更快）
- 应用市场素材：图标、截图、简介

## 验证清单（迁移后必测）

- [ ] 笔迹延迟：手指/笔落笔到出墨的帧数（对比 Android 版）
- [ ] 大画布（A4）连续绘制 1 分钟不掉帧
- [ ] `.co2` 保存/打开（沙箱路径、中文文件名）
- [ ] 导出 PNG/JPEG/TIFF + 系统分享
- [ ] ABR 导入（文件选择器回调）
- [ ] 返回键/手势、后台切换（对应 `didChangeAppLifecycleState`）
- [ ] 深色/浅色跟随系统
- [ ] PWA 相关代码不参与 HAP 构建（web 目录不进产物）

## 风险

1. **版本差**：3.50 → 3.41 可能有 API 差异（目前只发现 `material_ui` 一处，`lib/ui_kit.dart` 已兜住）。
2. **渲染后端**：Flutter-OH 的引擎渲染与 Android 版不同，笔刷性能需实测；如果掉帧，画布层再考虑换 `XComponent` + GLES（只换渲染后端，不动 UI）。
3. **插件缺口**：三个插件中任一没有可用的 OHOS 版本，就用 ArkTS MethodChannel 自写，工作量可控。
4. **无设备**：当前开发机没有鸿蒙真机/模拟器，以上都需要在华为设备上验证。
