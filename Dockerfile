# 黄氏家族寻根平台后端 - Dockerfile
# 使用 DaoCloud 镜像源

# ============================================
# 生产环境
# ============================================
FROM docker.m.daocloud.io/library/node:22-bookworm-slim

# 设置环境变量
ENV NODE_ENV=production
ENV PORT=3000

# 安装 dumb-init 用于正确处理信号
# 2026-12-31：由 node:18-alpine（musl）换 node:22-bookworm-slim（glibc），
# 原因是 hxfund-api 在 musl+V8 下连续五天凌晨 SIGSEGV（无固定崩溃点），
# 升级 Node LTS 并换 glibc 运行时治本。纯 JS 依赖、无 native 模块，迁移风险低。
RUN apt-get update && \
    apt-get install -y --no-install-recommends dumb-init && \
    rm -rf /var/lib/apt/lists/*

# 创建非 root 用户
RUN groupadd -g 1001 nodejs && \
    useradd -r -u 1001 -g nodejs nodejs

WORKDIR /app

# 复制 package 文件
COPY package.json package-lock.json ./

# 安装生产环境依赖
RUN npm ci --omit=dev && \
    npm cache clean --force

# 复制应用代码
COPY server/ ./server/
COPY scripts/qwen-code.js ./scripts/qwen-code.js

# 复制前端入口与静态文件（server/index.js 的根路由与 express.static 要用到）
# 注意：之前漏拷这两项，导致镜像里没有 /app/index.html 与 /app/public，
# 线上 GET / 返回 403、静态资源全部 404（2026-11-08 在 lh 容器上实测确认）
COPY index.html ./
COPY public/ ./public/

# 设置文件权限
RUN chown -R nodejs:nodejs /app

# 切换到非 root 用户
USER nodejs

# 暴露端口
EXPOSE 3000

# 健康检查
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD node -e "require('http').get('http://localhost:3000/api/health', (r) => {process.exit(r.statusCode === 200 ? 0 : 1)})"

# 使用 dumb-init 启动应用
ENTRYPOINT ["dumb-init", "--"]
CMD ["node", "server/index.js"]
