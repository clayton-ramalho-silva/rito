FROM node:24-bookworm-slim

ENV NODE_ENV=production \
    HOST=0.0.0.0 \
    PORT=3000 \
    DOCS_PASTA=/data/documentos \
    WA_PASTA=/data/whatsapp-sessoes

WORKDIR /app

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl gnupg tar \
    && install -d /usr/share/postgresql-common/pgdg \
    && curl --fail --silent --show-error --location https://www.postgresql.org/media/keys/ACCC4CF8.asc \
      | gpg --dearmor --output /usr/share/postgresql-common/pgdg/apt.postgresql.org.gpg \
    && printf '%s\n' \
      'deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.gpg] https://apt.postgresql.org/pub/repos/apt bookworm-pgdg main' \
      > /etc/apt/sources.list.d/pgdg.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends postgresql-client-16 \
    && apt-get purge -y --auto-remove curl gnupg \
    && rm -rf /var/lib/apt/lists/*

COPY --chown=node:node api/package.json api/package-lock.json ./
RUN npm ci --omit=dev --no-audit --no-fund
RUN mkdir -p /data/documentos /data/whatsapp-sessoes /data/backups \
    && chown -R node:node /data

COPY --chown=node:node api/ ./

USER node
EXPOSE 3000

CMD ["node", "server.js"]
