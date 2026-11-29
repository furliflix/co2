# CO2 鸿蒙（OpenHarmony / HarmonyOS NEXT）移植方案

## 结论

走 Flutter-OH（OpenHarmony 版 Flutter），Dart 业务代码基本不动。
目标产物是 `.hap`，最终上架华为应用市场。

2026-11-22 已在 Linux 命令行环境跑通 **debug / release 两种 HAP 的编译与签名**，
产物 23.9 MB（arm64，含 libapp.so + libflutter.so）。详见第 4 节。

不要选的两条路：

- **ArkTS 重写**：等于重做一个软件，画布渲染、笔刷引擎、ABR 解析全部要重写。
- **WebView/PWA 套壳**：审核容易被打回（纯网页壳），性能也撑不起笔刷。

## 版本策略

Flutter-OH 由 CPF-Flutter 组织维护，仓库已从 Gitee 迁到 GitCode/AtomGit，
与上游 Flutter 有约 4 个月滞后。截至 2026 年 11 月：

| 分支 / tag | 状态 |
|---|---|
| 3.22.3+ohos-1.1.6 | 最成熟，三方插件兼容最好 |
| 3.27.4+ohos-1.0.9 | 稳定 |
| 3.35.7+ohos-1.0.5 | 稳定 |
| **3.41.10-ohos-1.0.1** | **本次实测版本（Flutter 3.41.9 / Dart 3.11.5）** |
| 3.44.9+ohos-0.0.1-canary1 | 预览 |

上游 CO2 用 Flutter 3.50，移植到 3.41 是「降版本」。差异已收敛到一处：
`lib/ui_kit.dart` 改为导出 framework 自带的 `package:flutter/material.dart`，
`pubspec.yaml` 删除 `material_ui`，其余 Dart 代码在 3.41 上直接通过编译。

## 代码侧已完成的准备

- **`lib/ui_kit.dart` 单点导出**：全工程 19 个文件只 import `package:co2/ui_kit.dart`，
  现在它导出 `package:flutter/material.dart`（3.50 里该库仍存在，只是标记 deprecated，
  仓库里用 `// ignore_for_file: deprecated_member_use` 压掉提示）。两个版本通吃。
- `pubspec.yaml` 的 SDK 约束放宽到 `^3.11.0`，便于同一套代码在 3.11（鸿蒙）与 3.14（上游）上解析依赖。
- `archive`、`image` 是纯 Dart，鸿蒙上直接可用；ABR 解析器不依赖平台。
- 平台相关代码已隔离：
  - `lib/paint/document/document_store.dart`（dart:io + path_provider）
  - `lib/paint/paint_screen.dart` 里的 `kIsWeb` 分支
  - `lib/main.dart` 里的系统栏样式

## 4. 实测记录（2026-11-22，Ubuntu 22.04 / Linux 命令行）

### 4.1 工具链（全部公网可下载，无需华为账号）

```bash
# Flutter-OH 3.41.10-ohos-1.0.1
git clone --depth 1 -b 3.41.10-ohos-1.0.1 \
  https://gitcode.com/CPF-Flutter/flutter_flutter.git ~/ohos/flutter_flutter

# HarmonyOS 命令行工具（node / ohpm / hvigor / JDK 依赖 / SDK 5.1）
curl -O https://repo.huaweicloud.com/harmonyos/ohpm/5.1.0/commandline-tools-linux-x64-5.1.0.840.zip
# 解压到 ~/ohos/commandline-tools，得到 command-line-tools/{bin,ohpm,hvigor,sdk,tool}

# 公开的 OpenHarmony 6.0 SDK（API 20），补 3.41 嵌入层需要的 ArkTS API
curl -O https://repo.huaweicloud.com/harmonyos/os/6.0-Release/ohos-sdk-windows_linux-public.tar.gz
# 解压后把 linux/{ets,js,native,previewer,toolchains}-*.zip 覆盖进
#   command-line-tools/sdk/default/openharmony/
```

环境变量：

```bash
export TOOL_HOME="$HOME/ohos/commandline-tools/command-line-tools"
export DEVECO_SDK_HOME="$TOOL_HOME/sdk"
export HOS_SDK_HOME="$TOOL_HOME/sdk/default/openharmony"
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export PATH="$JAVA_HOME/bin:$TOOL_HOME/bin:$TOOL_HOME/ohpm/bin:$TOOL_HOME/hvigor/bin:$TOOL_HOME/tool/node/bin:$HOME/ohos/flutter_flutter/bin:$PATH"
export PUB_CACHE="$HOME/ohos/pubcache"
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
```

`flutter doctor -v` 应出现：

```
[✓] HarmonyOS toolchain - develop for HarmonyOS devices
    • OpenHarmony Sdk at .../command-line-tools/sdk
    • Ohpm version 5.1.3
    • Hvigorw binary at .../bin/hvigorw
```

### 4.2 构建

```bash
cd app
flutter create --platforms ohos .     # 生成 ohos/（bundle: art.axolotl.co2）
flutter build hap --debug             # 127 MB，JIT
flutter build hap --release           # 23.9 MB，AOT（libapp.so 6 MB + libflutter.so 16 MB）
```

产物：`build/ohos/hap/entry-default-signed.hap`。

### 4.3 绕过的三个环境问题（本机记录，换机器可复现）

1. **ArkTS 编译报 `CompetitionStrategy` / `autoFillManager.*` 不存在**
   这些是华为闭源 HarmonyOS SDK（API 24+）才有的成员，公开 OpenHarmony SDK 里没有。
   处理：解开引擎缓存里的 `flutter_embedding_{debug,release}.har`（tar.gz），
   把 `OhosAutoFillHelper.ets` 里的 autoFillManager 类型换成 `ESObject`、
   `EmbeddingNodeController.ets` 的 `CompetitionStrategy.DEFAULT` 换成 `0`、
   `FlutterManager.ets` 的 `mainWindow.isInFreeWindowMode()` 换成 ESObject 动态调用。
   这些能力在运行时都有 API 版本前置检查（`AUTOFILL_SUPPORT_API = 26`），CO2 也不用自动填充/画中画。
2. **`libimage_transcoder_shared.so` 与新版 Skia 符号不匹配**
   hvigor 自带的 HMS 工具链按 API 18 编译，链接了新版 `libskia_canvaskit.so` 后
   `SkEncodeImage` 解析失败。处理：用 SDK 自带的 API 18 版本替换
   `sdk/default/openharmony/previewer/common/bin/libskia_canvaskit.so`。
3. **hvigor 要求签名密码长度 ≥ 32（DevEco 加密格式）**
   命令行环境没有 DevEco 的加密流程，处理：在
   `hvigor/hvigor-ohos-plugin/src/tasks/sign/command-builder-impl/common-sign-command-builder.js`
   里把两处 `DecipherUtil.decryptPwd(..., password)` 改为直接使用 `password`。

### 4.4 签名

命令行签名用的是 OpenHarmony 测试证书体系 + 自建链（不需要华为账号）：

```bash
# 1) 自建 EC 根 CA → App CA → App 证书，导出 PKCS12（co2.p12, 别名 co2debug）
# 2) 把 App 证书写进 UnsgnedDebugProfileTemplate.json 的 development-certificate，
#    bundle-name 改成 art.axolotl.co2
# 3) 用 SDK 工具链自带的 OpenHarmonyProfileDebug.pem + OpenHarmony.p12
#    （密码 123456）签 profile：
java -jar hap-sign-tool.jar sign-profile \
  -keyAlias "openharmony application profile debug" \
  -signAlg SHA256withECDSA -mode localSign \
  -profileCertFile OpenHarmonyProfileDebug.pem \
  -inFile co2-profile-unsigned.json -outFile co2-profile.p7b \
  -keystoreFile OpenHarmony.p12 -keyPwd 123456 -keystorePwd 123456
# 4) ohos/build-profile.json5 的 signingConfigs 指向 co2.p12 / co2-chain.pem / co2-profile.p7b
```

`signing/` 目录（私钥、证书、profile）已在 `.gitignore` 中，不进仓库。

## 5. 现在这个 HAP 能做什么、不能做什么

- **能**：在 OpenHarmony 开发板或允许侧载的调试设备上安装运行，验证画布、笔刷、UI、多语言。
  应用名 CO2、包名 `art.axolotl.co2`、最低 API 5.1.0(18)。
  Android 与当前自签 HAP 都使用 `art.axolotl.co2`；如果 AGC 要求与 Android 区分，
  上架前在 `ohos/AppScope/app.json5` 改 bundleName 并重签 profile。
- **不能**：装到零售版 HarmonyOS NEXT 手机。华为设备只信任 AGC 签发的证书，
  必须用华为开发者账号做正式签名；上架应用市场也只认这种签名。
- **还不能用**：`.co2` 保存/打开、ABR 导入、导出分享——`path_provider`、`file_picker`、
  `share_plus` 都还没有 OHOS 端实现，运行时会抛 `MissingPluginException`（界面本身不受影响）。
  语言/外观偏好在鸿蒙上暂时不落盘（同一原因，异常被捕获）。

## 6. 依赖替换（下一步）

| 插件 | 鸿蒙方案 |
|---|---|
| `path_provider` | openharmony-sig/flutter_packages 的 OHOS 实现；目录语义与 Android 一致 |
| `file_picker` | OHOS 移植版（对应 `@ohos.file.picker`）；失败则用 ArkTS MethodChannel 自写 |
| `share_plus` | OHOS 移植版（对应 `systemShare`）；同上 |

三条自写通道的兜底实现都不复杂（选文件、分享字节、取沙箱目录），接口面各 20 行左右。

## 7. 上架要求（以后的事）

- **应用备案**（工信部 App 备案）：跟着「在国内哪个商店上架 / 是否有联网服务」走
- 华为开发者账号实名（成年主体），AGC 生成正式签名证书与 profile
- 隐私政策、权限说明（文件/相册）
- 应用市场素材：图标、截图、简介

## 8. 验证清单（拿到设备后）

- [ ] 笔迹延迟：手指/笔落笔到出墨的帧数（对比 Android 版）
- [ ] 大画布（A4）连续绘制 1 分钟不掉帧
- [ ] `.co2` 保存/打开（等 path_provider / file_picker 的 OHOS 实现接入后）
- [ ] 导出 PNG/JPEG + 系统分享
- [ ] ABR 导入（文件选择器回调）
- [ ] 返回键/手势、后台切换（对应 `didChangeAppLifecycleState`）
- [ ] 深色/浅色跟随系统、五语切换
- [ ] PWA 相关代码不参与 HAP 构建（web 目录不进产物）

## 9. 风险

1. **版本差**：3.50 → 3.41 目前只发现 `material_ui` 一处差异，已在 `ui_kit.dart` 收敛；
   后续若用到 3.42+ 的新 API，需要单独分支或等 Flutter-OH 追上。
2. **渲染后端**：鸿蒙引擎与 Android 版不同，笔刷性能需真机实测；
   若掉帧，画布层可换 `XComponent` + GLES（只换渲染后端，不动 UI）。
3. **公开 SDK 的边界**：本次用 OpenHarmony 公开 SDK + 修补嵌入层编译通过，
   正式上架仍需华为 SDK 与 AGC 签名；这条路径只保证「代码能编、能跑在开发设备上」。
4. **插件缺口**：三个插件是保存/导入/导出的关键，必须在接入 OHOS 实现后，
   `.co2` 与 ABR 相关功能才算真正可用。
