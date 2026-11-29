# CO2 动画模块（手书逐帧）

> 目标：在手机上画 meme、小动画和手书分镜。界面按剪辑软件组织：预览、传输条、时间线轨道、播放头。

## 1. 能力

| 项 | 现状 |
|---|---|
| 绘制 | 每帧一套完整图层栈，直接复用绘画控制器；笔刷、图层、选区、调色全部可用 |
| 时间线 | 传输条（上一帧 / 播放 / 下一帧）、全局进度条、刻度尺、画面轨道、音频轨道、可拖播放头 |
| 帧操作 | 添加、复制、删除、长按帧或「停留帧」按钮设置 1–12 拍停留 |
| 洋葱皮 | 前 0–3 帧、后 0–3 帧，红/蓝着色，透明度可调 |
| 参考 | 导入图片序列作为描改底图，按文件名排序；可一键补帧 |
| 音频 | 导入 mp3 / m4a / wav / aac / ogg；按音频时间定位画面，支持打标记 |
| 播放 | 循环 / 一次 / 往返；播放时按性能档位隐藏洋葱皮、参考和部分效果 |
| 工程 | `.co2m`（ZIP：project.json + frames/*.co2 + references/*.png + audio/track.*） |
| 导出 | 序列帧 ZIP、GIF、APNG、Android MP4（H.264，MediaCodec） |

骨骼动画已从产品中移除，不再保留模型、编辑器或工程字段。动画模块专注手书逐帧。

## 2. 工程格式

```
project.json
frames/<n>.co2        # 每帧一份完整 .co2 文档
references/<n>.png    # 描改参考序列
audio/track.<ext>     # 原始音频
```

`project.json` 关键字段：

```json
{
  "version": 1,
  "mode": "handDrawn",
  "fps": 24,
  "width": 1080,
  "height": 1920,
  "frameCount": 12,
  "playMode": "loop",
  "onionBefore": 1,
  "onionAfter": 1,
  "onionOpacity": 0.22,
  "backgroundColor": 4294967295,
  "holds": [1, 1, 2, 1, 1, 3, 1, 1, 1, 1, 1, 1],
  "referenceCount": 0,
  "audioName": null,
  "markers": [0.5, 1.25]
}
```

## 3. 时间线模型

- 一帧占 `hold` 个 tick，tick 频率就是 fps。
- 画面轨道按 tick 累积排布，停留帧的块更宽，角标显示 `×N`。
- 播放头位置用 tick 表示；音频时间按 `seconds × fps` 映射到 tick，再按 `holds` 找到对应帧，保证音画不会因为停留帧错位。
- 全局进度条覆盖整段时间，点击或拖动可直接跳转；刻度尺按秒标号，长按删除最近的标记。
- 画面/音频两条轨道共用同一水平滚动区，播放时自动跟随播放头。

## 4. 导出

- **序列帧 ZIP**：每帧 PNG，按帧号命名。
- **GIF / APNG**：按每帧 hold 设置显示时长；APNG 保留透明和更完整的颜色。
- **MP4**：Android 端通过 `co2/video` MethodChannel 调用 MediaCodec / MediaMuxer，H.264；网页端不提供。
- 视频导出当前不含音轨，音轨保留在工程里用于卡点。

## 5. 已知限制

- 音频只用于对时和卡点，尚未混入 MP4。
- 大画布加长音频时，导出是逐帧 PNG 编码，耗时随帧数线性增长。
- 参考序列只接受图片序列，暂不直接抽视频帧。
