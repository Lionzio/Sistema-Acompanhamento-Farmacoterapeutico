#!/usr/bin/env bash
# Diagnóstico seguro: não inicia nem apaga contêineres ou dados.
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1
PORT="$(sed -n 's/^APP_PORT=//p' .env 2>/dev/null | tail -n 1)"; PORT="${PORT:-8080}"
echo '=== Diagnóstico da API /health (somente leitura) ==='
echo "Pasta: $ROOT"
echo "Endereço local esperado: http://127.0.0.1:$PORT/health"
if command -v docker >/dev/null 2>&1; then
  echo;echo '--- Estado dos três serviços ---'
  docker compose ps -a || true
  echo;echo '--- Logs recentes do backend (causa de unhealthy) ---'
  docker compose logs --no-color --tail=70 backend 2>&1 || true
  echo;echo '--- Logs recentes do frontend ---'
  docker compose logs --no-color --tail=30 frontend 2>&1 || true
  echo;echo '--- Consulta direta à API dentro do contêiner (quando ativo) ---'
  docker compose exec -T backend python -c 'import urllib.request; r=urllib.request.urlopen("http://127.0.0.1:8000/health",timeout=5); print("HTTP",r.status,r.read().decode())' 2>&1 || true
else
  echo '[ERRO] Docker não encontrado.'
fi
echo;echo '--- Resposta HTTP via Nginx no host ---'
if command -v curl >/dev/null 2>&1; then
  curl -sS -i --max-time 7 "http://127.0.0.1:${PORT}/health" || true
else echo 'curl não encontrado.';fi
echo;echo '--- Porta 8080 (ou APP_PORT) ---'
if command -v ss >/dev/null 2>&1; then
  ss -ltn "( sport = :$PORT )" 2>/dev/null || true
fi
echo;echo 'Se "connection refused": Nginx não está ouvindo. Se "502": backend inacessível. Se HTTP 200 com JSON, /health está funcionando.'
