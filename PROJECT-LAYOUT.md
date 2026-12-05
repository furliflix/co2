# 项目目录规则

仓库根目录：`/home/furliflix/Canvas of Our Own`

| 目录 / 文件 | 放什么 |
|---|---|
| `app/` | Flutter 源码。`lib/` 业务代码，`android/` 安卓壳，`ohos/` 鸿蒙壳 |
| `docs/` | 设计、动画、鸿蒙、云、AI 历史文档，功能缺口与整包计划 |
| `marketing/` | 商店宣传图、图标、生成脚本 |
| `release/` | 构建产物与发布说明。`private-signing/` 含签名私钥，禁止外发 |
| `web_site/` | 官网和网页版静态页 |
| `dist/` | 临时分发产物 |
| 根目录 | README、许可证、第三方声明、部署脚本 |

## 规则

- 代码只进 `app/`，文档只进 `docs/` 或根目录，宣传物料只进 `marketing/`
- `release/`、`dist/`、`web_site/` 按产物类型分目录，不混源码
- `release/private-signing/` 永不提交、永不上传
- 新功能在 `docs/BATCH-PLAN.md` 按整包登记，完成后更新状态
