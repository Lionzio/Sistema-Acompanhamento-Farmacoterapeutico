#!/usr/bin/env bash
# Iniciador geral da entrega revisada. Não remove volumes, credenciais ou arquivos do banco.
set -Eeuo pipefail
umask 077
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
MODO="${1:-tudo}"
mkdir -p evidencias
DIAG="$ROOT/evidencias/SUPER_MEGA_DIAGNOSTICO_$(date +%Y%m%d_%H%M%S).log"
falha() {
  local estado=$?
  trap - ERR
  printf '\n[FALHA] Interrompido (saída %s). Gravando diagnóstico em %s\n' "$estado" "$DIAG" >&2
  bash scripts/DIAGNOSTICAR_HEALTH_FEDORA.sh 2>&1 | tee "$DIAG" || true
  printf '[PRESERVAÇÃO] O volume do PostgreSQL e seu .env não foram excluídos.\n' >&2
  exit "$estado"
}
trap falha ERR
case "$MODO" in
  preparar)
    echo '[1/1] Verificar e preparar sem iniciar os serviços'
    bash scripts/PREPARAR_FEDORA.sh
    ;;
  apresentar)
    echo '[1/1] Iniciar PostgreSQL, FastAPI, frontend, testes e consultas'
    bash scripts/EXECUTAR_E_VALIDAR_FEDORA.sh
    ;;
  tudo)
    echo '[1/2] Preparar ambiente e imagens Docker'
    bash scripts/PREPARAR_FEDORA.sh
    echo '[2/2] Iniciar os serviços, validar e abrir demonstração'
    bash scripts/EXECUTAR_E_VALIDAR_FEDORA.sh
    ;;
  diagnosticar)
    bash scripts/DIAGNOSTICAR_HEALTH_FEDORA.sh
    ;;
  *)
    echo 'Uso: bash scripts/SUPER_MEGA_FEDORA.sh [tudo|preparar|apresentar|diagnosticar]' >&2
    exit 2
    ;;
esac
if [[ "$MODO" == 'tudo' || "$MODO" == 'apresentar' ]]; then
  PORT="$(sed -n 's/^APP_PORT=//p' .env | tail -1)"
  PORT="${PORT:-8080}"
  printf '\n[CONCLUÍDO] Interface: http://127.0.0.1:%s\n' "$PORT"
  printf '[CONCLUÍDO] Saúde (JSON): http://127.0.0.1:%s/health\n' "$PORT"
  printf '[CONCLUÍDO] Documentação da API: http://127.0.0.1:%s/docs\n' "$PORT"
  printf '[ENCERRAR DEPOIS] cd "%s" && docker compose down\n' "$ROOT"
fi
