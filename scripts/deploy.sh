#!/bin/sh
# Deploy do Entrega Pra Mim na VPS (Docker Compose).
# Rodar no servidor, na pasta do app:   ./scripts/deploy.sh
#
# Passos: atualiza o código (só avanço rápido da main), valida o compose, faz
# backup do banco e dos arquivos, sobe a versão nova (as migrations rodam na
# subida do contêiner) e espera o /api/health/ready responder.
# Qualquer falha interrompe o deploy; a versão anterior continua no ar até o
# `docker compose up` trocar o contêiner.
set -eu

cd "$(dirname "$0")/.."

log() { echo "[deploy $(date '+%H:%M:%S')] $*"; }

[ -f .env ] || { log "ERRO: .env não encontrado (copie de .env.production.example)"; exit 1; }
if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
  log "ERRO: há alterações locais em arquivos versionados; resolva antes do deploy"
  exit 1
fi

anterior=$(git rev-parse --short HEAD)
log "atualizando o código (versão atual: $anterior)"
git fetch --quiet origin main
git merge --ff-only --quiet origin/main
nova=$(git rev-parse --short HEAD)

log "validando o docker-compose.yml"
docker compose config --quiet

# Antes das migrations. No primeiro deploy ainda não há banco para copiar.
if [ -n "$(docker compose ps --quiet db 2>/dev/null)" ]; then
  log "backup antes de subir"
  docker compose run --rm backup agora
else
  log "banco ainda não existe: backup ignorado (primeiro deploy)"
fi

log "subindo a versão $nova"
docker compose up -d --build

log "esperando o app ficar pronto"
pronto=0
for _ in $(seq 1 40); do
  if docker compose exec -T app node -e "fetch('http://127.0.0.1:3000/api/health/ready').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))" 2>/dev/null; then
    pronto=1
    break
  fi
  sleep 5
done

if [ "$pronto" != 1 ]; then
  log "ERRO: o app não respondeu em /api/health/ready. Últimas linhas do log:"
  docker compose logs --tail 40 app
  log "para voltar: git checkout $anterior && docker compose up -d --build (o banco tem backup em ./backups)"
  exit 1
fi

log "ok: $anterior -> $nova no ar"
docker compose ps
