#!/bin/sh
set -eu

RAIZ=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$RAIZ"

NOME="rito-$(date -u +%Y-%m-%dT%H-%M-%SZ).ritobkp"
CAMINHO_CONTAINER="/data/backups/$NOME"
PASTA_HOST="$RAIZ/backups"
ARQUIVO_HOST="$PASTA_HOST/$NOME"

mkdir -p "$PASTA_HOST"
chmod 700 "$PASTA_HOST"

docker compose exec -T api npm run backup -- "$CAMINHO_CONTAINER"
docker compose cp "api:$CAMINHO_CONTAINER" "$ARQUIVO_HOST"
chmod 600 "$ARQUIVO_HOST"
(cd "$PASTA_HOST" && sha256sum "$NOME" > "$NOME.sha256")
chmod 600 "$ARQUIVO_HOST.sha256"
docker compose exec -T api rm -f "$CAMINHO_CONTAINER"

printf 'Backup cifrado copiado para %s\n' "$ARQUIVO_HOST"
printf 'Checksum: %s\n' "$ARQUIVO_HOST.sha256"
