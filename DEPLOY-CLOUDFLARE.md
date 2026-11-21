# 部署到 Cloudflare Pages（co2.clarusvita.com）

本机已装好：Node 20 (`~/node`)、wrangler 4.86、产物目录 `dist/cf-pages`（含 `_headers`）。

## 认证（二选一）

**A. 浏览器授权（不需要任何口令进对话）**

```bash
cd /home/furliflix/.zcode/workspace/default
./cf-login.sh
```

会自动打开 Cloudflare 登录/授权页，点 Allow 即可，回调打到本机 8976 端口。

**B. API Token（更稳，适合无人值守）**

Cloudflare → My Profile → API Tokens → Create Token → Custom token：

- Permissions：`Cloudflare Pages: Edit`
- Account Resources：你的账号
- Zone Resources：`clarusvita.com`

把 token **保存到文件**（不要贴进对话）：

```bash
printf '%s' '你的token' > ~/.cf_token && chmod 600 ~/.cf_token
```

## 部署

```bash
cd /home/furliflix/.zcode/workspace/default
./deploy-cloudflare.sh
```

脚本会：创建项目 `co2`（已存在则跳过）→ 上传 `dist/cf-pages` → 生成 `co2.pages.dev` 地址。

## 绑定域名

Cloudflare → Workers & Pages → `co2` → Custom domains → Set up a custom domain → `co2.clarusvita.com`。
因为 zone 就在 Cloudflare，它会自动写入指向 `co2.pages.dev` 的 CNAME，替换掉现在指向 `furliflix.github.io` 的那条。

完成后再验证：

```bash
curl -sI https://co2.clarusvita.com | head -3
```
