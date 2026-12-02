# CO2 功能缺口对照

对照 Procreate、Photoshop、Clip Studio Paint、ibisPaint 的公开功能表，只看「画画的人会找」的部分，不收录社交、商店、订阅之类的周边。工作量为单人估算：S ≤ 1 天，M 2–5 天，L 一周以上。

## 已经对齐

- 笔刷：19 种渲染方式、200+ 预设、`.abr` 采样笔尖、`.co2p` 自定义笔刷、每种笔尖独立手感。
- 图层：蒙版、剪贴蒙版、Alpha 锁定、7 种混合、组、搜索。
- 选区：套索、矩形、反选、清除内容、套索直接填充。
- 变形：当前图层的移动 / 等比缩放 / 旋转（完成时烘焙）。
- 液化：推挤 / 旋转 / 膨胀 / 收缩 / 扭曲，范围到 800。
- 文字：矢量文字，字号 / 字体 / 粗斜体 / 对齐 / 字距 / 旋转 / 透明度 / 实心·空心描边·投影·发光。
- 光影：高度图 + 三渲二，GPU → CPU → 关闭的降级链。
- 调整：色阶、自然饱和度、色彩平衡、渐变映射、色调分离、阈值。
- 图层滤镜：动感模糊、锐化、马赛克、色散、曲线（破坏性）。
- 动画：逐帧、停留帧、洋葱皮、参考描改、音轨卡点、GIF / APNG / MP4。
- 其他：对称、1/2 点透视尺规、WebDAV/NAS 备份、坐标级 AI、录屏。

## 本轮已补（P2 切片）

- 通道查看：RGB / R / G / B / A 灰度预览（只读，不影响导出）。
- 矢量蒙版：从选区生成路径裁切整层，可清除，随 `.co2` 保存，进撤销栈。
- 调整图层：亮度 / 对比度 / 饱和度 / 色相，非破坏，只影响下方图层。
- 笔迹防抖：关 / 轻 / 中 / 强，输入侧平滑，抬笔补齐终点。
- 图层样式：描边 / 投影 / 发光，非破坏，随文档保存。
- 椭圆选区：与套索/矩形并列的第三种选区手势。
- 视图翻转：水平/垂直翻转预览，输入映射同步。
- 切片导出：2×2 / 3×3 / 4×4，一次分享多张 PNG/JPEG。
- 魔棒：按颜色相近四连通扩散，选区用水平扫描段表示并随文档保存。

## 缺口

### A. 选区与变换（最影响「专业感」）

| 功能 | 大厂参考 | CO2 现状 | 工作量 |
|---|---|---|---|
| 椭圆选区 | Procreate 四种选区模式 | 已支持（与套索、矩形并列） | — |
| 魔棒 / 自动选区 | Photoshop、Procreate Automatic | 魔棒已支持；色彩范围、快速蒙版还没有 | M |
| 羽化 / 扩展 / 收缩 / 平滑 | Photoshop Select Modify | 无 | S–M |
| 选区内像素移动 / 缩放 / 旋转 | Photoshop、ibisPaint | 无（只能整体清空） | M |
| 扭曲 / 网格变形 / 透视变形 | Procreate Distort/Warp、CSP 网格变形 | 只有仿射变换 | L |
| 翻转、非等比缩放 | 全部大厂 | 视图水平/垂直翻转已支持；图层翻转、非等比缩放还没有 | S |

### B. 笔刷引擎深度

| 功能 | 大厂参考 | CO2 现状 | 工作量 |
|---|---|---|---|
| 压感 / 速度曲线 | Procreate、ibisPaint 曲线面板 | 只有线性压感透明度 | M |
| 散布、抖动、颜色动态、双重笔刷 | Photoshop Brush Dynamics | 无 | L |
| 倾斜 / 笔杆方位 / 旋转 | Apple Pencil + Procreate | 无 | M |
| 笔刷稳定器 / 防抖 | Procreate Stabilization、ibisPaint | 已支持（全局四档，输入侧平滑） | — |
| `.abr` 动态参数（散布、纹理、双笔刷） | Photoshop | 只读采样笔尖 | L |
| 混合器 / 湿边混色 | Photoshop Mixer Brush | 有涂抹工具，无混色笔 | M |

### C. 图层与合成

| 功能 | 大厂参考 | CO2 现状 | 工作量 |
|---|---|---|---|
| 调整图层（非破坏） | Photoshop | 已支持亮度/对比度/饱和度/色相；缺曲线、色阶、可选颜色等 | M |
| 图层样式：描边 / 投影 / 内发光 / 斜面和浮雕 | Photoshop | 已支持描边 / 投影 / 发光；缺内发光、斜面浮雕、自定义颜色 | M |
| 合并 / 向下合并 / 展平 / 复制 / 引用图层 | Photoshop、Procreate | 无 | S |
| 蒙版删除、反相、灰度亮度蒙版 | Photoshop | 只有 Alpha 蒙版，不能单独删 | S |
| 矢量蒙版 | Photoshop | 已支持（从选区创建） | — |
| 通道编辑 / 通道面板 | Photoshop | 只支持查看，不能单独编辑或存通道 | L |

### D. 文字与排版

| 功能 | 大厂参考 | CO2 现状 | 工作量 |
|---|---|---|---|
| 导入字体（ttf/otf） | Procreate、ibisPaint | 只用系统字体 | M |
| 沿路径文字 / 区域文字 / 竖排 | Photoshop、CSP、ibisPaint | 只有横排文本框 | L |
| 行距 / 基线 / OpenType / 大小写 | Photoshop 字符面板 | 有字距和固定行高 | S–M |
| 文字转曲 / 转图层 | Illustrator、CSP | 无 | S |

### E. 滤镜与色彩

| 功能 | 大厂参考 | CO2 现状 | 工作量 |
|---|---|---|---|
| 高斯模糊 / 镜头模糊 / 透视模糊 | Photoshop、Procreate | 只有文档级模糊 | S |
| 噪点 / 半调 / 色差 / 发光 | Procreate、CSP | 有颗粒、色散、发光，无半调 | S–M |
| HSL / 通道混合器 / 曝光 / 照片滤镜 | Photoshop | 无 | S–M |
| 曲线进调整面板、调整图层 | Photoshop、Procreate | 曲线只在破坏性图层滤镜里 | M |
| ICC / CMYK 校样 / 专色 | Photoshop、CSP | 只有潘通 sRGB 近似 | L |
| 图案、材质、网点 | CSP、ibisPaint 漫画工具 | 无 | M |

### F. 绘制辅助

| 功能 | 大厂参考 | CO2 现状 | 工作量 |
|---|---|---|---|
| 快速形状（长按吸附直线 / 圆 / 多边形） | Procreate QuickShape、ibisPaint | 无 | S |
| 形状工具与钢笔路径编辑 | Photoshop、CSP 矢量层 | 无 | L |
| 网格 / 等距 / 圆形 / 平行线尺规 | Procreate、CSP | 只有 1/2 点透视 | M |
| 画布旋转 / 翻转视图 | Procreate、ibisPaint | 不能旋转画布 | S |
| 参考窗口 / 图钉参考 | ibisPaint、Procreate Reference | 无 | M |
| 吸管取色后保留色板、拖拽落色 | Procreate ColorDrop | 有潘通和记忆色，无拖拽落色 | S |

### G. 动画

| 功能 | 大厂参考 | CO2 现状 | 工作量 |
|---|---|---|---|
| 摄像机运动 / 关键帧 / 缓动曲线 | CSP、Procreate Dreams | 无 | L |
| 音频波形对齐、音量曲线 | CSP | 只有卡点标记 | M |
| 帧标签 / 循环区间 / 洋葱皮范围 | CSP、Procreate | 部分 | S |

### H. 工程与生态

| 功能 | 大厂参考 | CO2 现状 | 工作量 |
|---|---|---|---|
| PSD 导入 / 导出图层 | Photoshop | 无 | L |
| 剪贴板复制粘贴图层 | Photoshop、Procreate | 无 | S |
| 批量导出图层 / 切片 | Photoshop 导出为 | 切片导出已支持；图层批量导出、导出预设还没有 | M |
| 版本历史 / 自动快照 | Procreate、CSP | 只有自动保存 | M |
| PDF / 印刷导出、ICC 嵌入 | Photoshop、CSP | PNG/JPEG/TIFF/SVG | M |
| 数位板倾斜、键盘快捷键、原生桌面窗口 | Photoshop、CSP | 手机/平板 + 浏览器 | L |
| 协作画布、评论 | Procreate Dreams、CSP | 无 | L |

## 建议路线

**P0（下一版，补专业底线）**
1. 椭圆选区、魔棒、羽化 / 扩展 / 收缩（A）
2. 选区内容变换（A）
3. 快速形状 + 画布旋转 / 翻转（F）
4. 图层合并 / 复制 / 引用（C）
5. 曲线进调整面板（E）
6. 导入字体 + 行距 / 基线（D）

**P1（竞争力）**
1. 扭曲 / 网格变形（A）
2. 图层样式（C）
3. 笔刷稳定器、倾斜 / 方位、散布与双重笔刷（B）
4. 参考窗口 + 图案 / 网点（F、E）
5. PSD 导入导出（H）

**P2（长线）**
1. 调整图层、通道、矢量蒙版（C）
2. 漫画分格 / 对话框 / 集中线（E）
3. 动画摄像机与关键帧（G）
4. ICC / CMYK / 印刷链路（E、H）
5. 协作与版本历史（H）

## 参考来源

- Procreate Handbook：<https://help.procreate.com/procreate/handbook>
- Procreate 入门课程（工具范围）：<https://education.procreate.com/beginners-series>
- Clip Studio Paint 功能页：<https://www.clipstudio.net/en/features/>
- ibisPaint 功能对照（搜索结果汇总，含笔刷、选区、矢量、滤镜、漫画、动画）
- Photoshop 绘画与画笔动态（Adobe 帮助中心，需登录；按公开功能表整理）
