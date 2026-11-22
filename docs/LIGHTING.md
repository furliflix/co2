# 光照与 2.5D 渲染路线

目标：视觉上是 2D 画布，内部带高度与光照；把「光影」做成 CO2 的卖点。

## 已落地

- 文档级方向光/径向光（已有）
- **分色阶**：2–4 阶硬分色，形成三渲二的硬边明暗；0 为平滑光
- 光照参数随 `.co2` 保存，导出时烘焙

### glTF 灯光

「滤镜与光影」底部可导入 `.gltf`，解析 `KHR_lights_punctual`：方向灯取节点旋转后的方向，点光/聚光映射为径向光；灯的线性颜色、强度直接映射到光照参数。几何与材质不参与，只取灯光。

## P1 高度通道（下一步）

- `BrushSettings.height`：铅笔 0、马克笔 0.2、刷子 0.5、粉笔 0.6、厚涂 1.0
- 每层维护一张 8 位高度图，落笔同时写入颜色与高度
- 合成时由高度梯度算法线：
  `normal = normalize(vec3(-dhdx, -dhdy, 1))`
- 方向光 + 分色阶量化 + 高光/边缘光，全部在一个 fragment shader 里完成
- 无光照时走现有快速路径，零额外成本

## 已落地：Impeller 法线光照

- `shaders/lighting.frag`：从画面亮度梯度估法线，方向光 + 分色阶量化 + 浮雕强度，
  颜色/强度来自光照参数（含 glTF 导入）
- `ImageFilter.shader` 包裹图层合成；GLES 后端按官方要求翻转 UV
- 仅 Impeller 生效（`ImageFilter.isShaderFilterSupported`）；网页/桌面自动回退到高度浮雕
- shader 加载失败或不可用时静默回退，不影响绘画

## Shader 的现实约束（已确认）

`ImageFilter.shader` 只在 Impeller 下可用，Skia（网页 CanvasKit、Linux 桌面默认）会抛
`UnsupportedError`。因此 shader 法线光照必须：

- Android/iOS：Impeller（Vulkan / Metal，OpenGL ES 为 Impeller 后端备选）
- 网页/桌面：保留当前高度图偏移浮雕作为回退，或走 CanvasKit SkSL 的独立实现

## 渲染后端

| 平台 | 首选 | 备选 |
|---|---|---|
| Android | Impeller + Vulkan（默认） | Impeller OpenGL / Skia OpenGL |
| 网页 | CanvasKit（SkSL） | — |
| OpenHarmony | Impeller（跟随 Flutter-OH） | OpenGL ES |

OpenGL 明确作为**备选后端**：通过构建变体（EnableImpeller / ImpellerBackend）切换，不做运行时开关；shader 同时维护 SkSL 与 Impeller 两个版本。

## P2 阴影与边缘光

- 层间高度差近似投影（屏幕空间）
- 环境遮蔽（高度图的低频模糊反相）
- 边缘光：法线与视线夹角阈值

## P3 2.5D 相机

- 图层 Z 偏移 + 轻微倾斜预览
- 导出仍按正视图，倾斜仅预览；选区/笔刷坐标保持在画布平面

## 风险

1. 高度图内存：每层 +1 通道，纳入休眠/压缩策略
2. shader 双后端维护成本
3. 真 3D 相机需要重写输入映射，P3 之前不碰
