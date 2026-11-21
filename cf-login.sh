#!/usr/bin/env bash
# 打开浏览器完成 Cloudflare 授权（回调会打到本机 8976 端口）
export PATH="$HOME/node/bin:$HOME/node/lib/node_modules/wrangler/bin:$PATH"
exec wrangler login
