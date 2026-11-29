# App Store assets

六张 1080 × 1920（9:16）应用商店宣传图，PNG。

| 文件 | 主题 |
|---|---|
| `01-hero.png` | 主视觉：画布属于你自己 |
| `02-brushes.png` | 216 支笔刷：岩石到厚涂 |
| `03-lighting.png` | 2.5D 光影与三渲二 |
| `04-animation.png` | 手书动画时间线 |
| `05-cloud.png` | WebDAV / NAS 云备份 |
| `06-ai.png` | 坐标级 AI 助手 |

这些是宣传海报，不是应用内的原始截图。需要商店要求的真实设备截图时，应在真机上重新截取画布、图层和动画界面。

重新生成：`python3 marketing/generate.py`（需要 Pillow 和 Noto Sans CJK）。

## PC / 2in1 横向版

`landscape/` 下是六张 1920 × 1080 横图，用于 AGC 的 PC/2in1 应用介绍截图：

| 文件 | 主题 |
|---|---|
| `landscape/01-hero.png` | 主视觉 |
| `landscape/02-brushes.png` | 216 支笔刷 |
| `landscape/03-lighting.png` | 2.5D 光影 |
| `landscape/04-animation.png` | 手书动画（逐帧/洋葱皮，不再写“剪辑软件/轨道”） |
| `landscape/05-cloud.png` | 云备份 |
| `landscape/06-ai.png` | AI 助手 |

## 补充三张：免费无广 / 光影 / 兼容性

`extra/` 下是三张 1080 × 1920 竖版，`extra/landscape/` 是对应的 1920 × 1080 横版。编号为 01–03，是独立的一组。

| 文件 | 主题 |
|---|---|
| `extra/01-free.png` | 免费，也没有广告：完整功能直接可用 |
| `extra/02-light.png` | 一盏灯照亮每一笔厚度：高度图 + 三渲二 |
| `extra/03-compat.png` | 手机、平板、2in1 同一张画布：降级链与性能档位 |

重新生成：`python3 marketing/generate_extra.py`。`extra/co2-extra-promos.zip` 是六个文件的打包。
