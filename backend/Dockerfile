FROM node:22-slim

WORKDIR /app
COPY package.json package-lock.json* ./

COPY src ./src

ENV NODE_ENV=production
ENV HOST=0.0.0.0
ENV PORT=8080
ENV DB_PATH=/app/data/desa_cibinuang.db
ENV UPLOAD_DIR=/app/uploads

RUN mkdir -p /app/data /app/uploads

EXPOSE 8080
CMD ["node", "src/server.js"]
