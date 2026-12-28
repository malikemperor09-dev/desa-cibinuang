FROM node:22-slim

WORKDIR /app

COPY package.json package-lock.json* ./
COPY src ./src

ENV NODE_ENV=production
ENV HOST=0.0.0.0
ENV PORT=8080
ENV DB_PATH=/app/data/desa_cibinuang.db
ENV BACKUP_DIR=/app/data/backups
ENV UPLOAD_DIR=/app/uploads

RUN mkdir -p /app/data/backups /app/uploads && chown -R node:node /app

USER node

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:' + (process.env.PORT || 8080) + '/api/health').then(r => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"

CMD ["node", "src/server.js"]
