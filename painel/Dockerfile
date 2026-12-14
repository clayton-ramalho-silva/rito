FROM node:24-bookworm-slim AS painel-build

WORKDIR /workspace/painel

COPY painel/package.json painel/package-lock.json ./
RUN npm ci --no-audit --no-fund

COPY painel/ ./
RUN npm run build

FROM caddy:2-alpine

COPY --from=painel-build /workspace/painel/dist/ /srv/painel/
COPY landing/ /srv/landing/
COPY deploy/Caddyfile /etc/caddy/Caddyfile

EXPOSE 80 443
