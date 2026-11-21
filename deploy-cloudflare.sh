#!/usr/bin/env bash
# 部署到 Cloudflare Pages，并绑定 co2.clarusvita.com
set -euo pipefail
export PATH="$HOME/node/bin:$HOME/node/lib/node_modules/wrangler/bin:$PATH"
cd "$(dirname "$0")"

# 支持两种认证：wrangler login 的 OAuth 会话，或 CLOUDFLARE_API_TOKEN
if ! wrangler whoami >/dev/null 2>&1; then
  if [ -z "${CLOUDFLARE_API_TOKEN:-}" ]; then
    if [ -f "$HOME/.cf_token" ]; then
      export CLOUDFLARE_API_TOKEN="$(tr -d '\n' < "$HOME/.cf_token")"
    else
      echo "未认证：先 export CLOUDFLARE_API_TOKEN=...，或把 token 存到 ~/.cf_token，或跑一次 wrangler login"
      exit 1
    fi
  fi
fi

echo "== 创建项目（已存在会跳过） =="
wrangler pages project create co2 --production-branch=main 2>&1 | tail -3 || true

echo "== 上传产物 =="
wrangler pages deploy dist/cf-pages --project-name=co2 --branch=main --commit-dirty=true

echo "== 完成。下一步在 Pages 项目里绑定 co2.clarusvita.com =="
