#!/usr/bin/env bash
# Demonstração SQL estritamente de leitura no PostgreSQL, sem seed nem mudanças no banco.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
command -v docker >/dev/null || { echo '[ERRO] Docker ausente.' >&2; exit 1; }
docker info >/dev/null 2>&1 || { echo '[ERRO] Docker indisponível.' >&2; exit 1; }
[[ -f backend/sql/03_consultas_academicas.sql ]] || { echo '[ERRO] SQL acadêmico ausente.' >&2; exit 1; }
mkdir -p evidencias
OUT="evidencias/CONSULTAS_TERMINAL_$(date +%Y%m%d_%H%M%S).txt"
run_sql() {
    docker compose exec -T db sh -c 'exec psql -X -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" "$@"' _ "$@"
}
{
 echo '=== ESTADO DO POSTGRESQL ==='
 docker compose ps db
 echo '=== TABELAS DO ESQUEMA ==='
 run_sql -c '\dt'
 echo '=== DETALHE DE ATENDIMENTO ==='
 run_sql -c '\d atendimento'
 echo '=== DETALHE DE MEDICAO_CLINICA ==='
 run_sql -c '\d medicao_clinica'
 echo '=== PACIENTES FICTÍCIOS CADASTRADOS ==='
 run_sql -c 'SELECT cpf,nome_completo FROM paciente ORDER BY nome_completo LIMIT 10;'
 echo '=== CONSULTAS OFICIAIS Q1 - Q8 ==='
 run_sql < backend/sql/03_consultas_academicas.sql
} | tee "$OUT"
echo "[OK] Consultas de leitura concluídas. Registro: $ROOT/$OUT"
