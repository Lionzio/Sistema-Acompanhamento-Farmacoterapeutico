#!/usr/bin/env bash
# Grupo 3 UFPE — reinicia os serviços da demonstração e coleta logs, sem excluir o volume do banco.
set -Eeuo pipefail
umask 077
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || { echo '[ERRO] Projeto não encontrado. Execute o comando PREPARAR primeiro.' >&2; exit 1; }
[[ -f .env ]] || { echo '[ERRO] .env não existe. Execute: bash scripts/PREPARAR_FEDORA.sh' >&2; exit 1; }
EVID="$ROOT/evidencias/VALIDACAO_CORRIGIDA_$(date +%Y%m%d_%H%M%S)"
mkdir -p "$EVID"
WARN=0
PORT="$(sed -n 's/^APP_PORT=//p' .env | tail -1)"; PORT="${PORT:-8080}"
[[ "$PORT" =~ ^[0-9]+$ ]] && (( 10#$PORT >= 1 && 10#$PORT <= 65535 )) || { echo '[ERRO] APP_PORT inválida no .env.' >&2; exit 1; }
section(){ printf '\n========= %s =========\n' "$*"; }
warning(){ printf '[AVISO] %s\n' "$*"; WARN=$((WARN+1)); }
show_logs() {
    echo
    echo '[DIAGNÓSTICO] Estados dos contêineres:'
    docker compose ps -a 2>&1 || true
    echo '[DIAGNÓSTICO] Últimas 100 linhas do backend:'
    docker compose logs --no-color --tail=100 backend 2>&1 | tee "$EVID/backend_erro.log" || true
    echo '[DIAGNÓSTICO] Últimas 40 linhas do banco:'
    docker compose logs --no-color --tail=40 db 2>&1 | tee "$EVID/postgres_erro.log" || true
    echo "[DIAGNÓSTICO] Evidências em: $EVID"
}
on_error() {
    code=$?
    trap - ERR
    printf '\n[FALHA] Execução interrompida na linha %s (código %s).\n' "$1" "$code" >&2
    show_logs
    echo 'Nada foi apagado: o volume pgdata e o .env foram preservados.' >&2
    exit "$code"
}
trap 'on_error "$LINENO"' ERR

section '1/7 — Conferir ferramentas e arquivos'
if [[ -x backend/.venv/bin/python ]]; then backend/.venv/bin/python scripts/validar_entrega.py; else echo '[AVISO] Validador local não executado: execute primeiro scripts/PREPARAR_FEDORA.sh.'; fi
command -v docker >/dev/null || { echo 'Docker ausente.' >&2; exit 1; }
command -v curl >/dev/null || { echo 'curl ausente.' >&2; exit 1; }
command -v python3 >/dev/null || { echo 'python3 ausente.' >&2; exit 1; }
docker info >/dev/null 2>&1 || { echo 'Docker inacessível. Inicie o serviço Docker e confira permissões.' >&2; exit 1; }
docker compose config -q
printf '[OK] Arquivos preservados; evidências em %s\n' "$EVID"

# docker compose up -d com dependência healthcheck falha cedo e esconde a causa.
# Aqui subimos cada componente de forma independente para guardar logs úteis.
wait_healthy() {
    local svc="$1" max="$2" cid state i
    cid="$(docker compose ps -aq "$svc" | head -n 1)"
    [[ -n "$cid" ]] || { printf '[ERRO] Nenhum contêiner para %s.\n' "$svc" >&2; return 1; }
    for ((i=1; i<=max; i++)); do
        state="$(docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "$cid" 2>/dev/null || true)"
        if (( i % 5 == 0 )); then
            printf '[INFO] Aguardando %s: estado=%s (verificação %s/%s).\n' "$svc" "$state" "$i" "$max"
        fi
        case "$state" in
          healthy) printf '[OK] %s saudável.\n' "$svc"; return 0 ;;
          exited|dead) printf '[ERRO] %s parou (%s).\n' "$svc" "$state" >&2; return 1 ;;
          unhealthy) : ;;
        esac
        sleep 2
    done
    printf '[ERRO] %s não ficou saudável após %s verificações; estado: %s.\n' "$svc" "$max" "$state" >&2
    return 1
}

section '2/7 — Iniciar só PostgreSQL, sem modificar seu volume'
# Guarda o erro da tentativa anterior ANTES de recriar qualquer contêiner.
docker compose ps -a > "$EVID/compose_antes_da_correcao.txt" 2>&1 || true
docker compose logs --no-color --tail=200 backend > "$EVID/backend_antes_da_correcao.log" 2>&1 || true
docker compose up -d db
wait_healthy db 45

section '3/7 — Recriar apenas o contêiner do backend e verificar saúde'
# --no-deps evita que o Compose pare no antigo erro de dependência e oculta logs.
# --force-recreate corrige estados ruins do contêiner, sem excluir dados PostgreSQL.
docker compose up -d --build --no-deps --force-recreate backend
wait_healthy backend 70
# Verifica se a API está realmente respondendo no contêiner.
docker compose exec -T backend python -c "import json,urllib.request; x=json.load(urllib.request.urlopen('http://127.0.0.1:8000/health',timeout=8)); assert x['status']=='ok' and x['database']=='postgresql',x; print('[OK] FastAPI e PostgreSQL conectados:', x)"

section '4/7 — Iniciar frontend Nginx e validar URLs'
docker compose up -d --no-deps frontend
ready=0
for ((i=1; i<=45; i++)); do
    if curl -fsS --max-time 3 "http://127.0.0.1:$PORT/health" -o "$EVID/health.json" 2>/dev/null && curl -fsS --max-time 3 "http://127.0.0.1:$PORT/" -o /dev/null 2>/dev/null; then
        ready=1; break
    fi
    sleep 2
done
if (( ready == 0 )); then echo '[ERRO] Nginx não apresentou interface/API na porta configurada.' >&2; false; fi
python3 -m json.tool < "$EVID/health.json"
curl -fsS --max-time 8 "http://127.0.0.1:$PORT/openapi.json" -o "$EVID/openapi.json"
echo '[OK] Interface web, API e OpenAPI respondendo.'
echo "[HEALTH] http://127.0.0.1:$PORT/health (JSON, não página visual)"

section '5/7 — Dados fictícios, integridade e 8 consultas SQL'
if docker compose exec -T backend python -m app.seed_demo > "$EVID/seed.log" 2>&1; then
    cat "$EVID/seed.log"
else
    echo "[ERRO] Carga de dados fictícios falhou. Veja $EVID/seed.log" >&2; tail -n 30 "$EVID/seed.log" >&2; false
fi
if docker compose exec -T backend python -m app.check_postgres > "$EVID/integridade_postgres.log" 2>&1; then
    echo '[OK] Testes de integridade PostgreSQL executados.'
else
    echo "[ERRO] Teste de integridade falhou. Veja $EVID/integridade_postgres.log" >&2; tail -n 30 "$EVID/integridade_postgres.log" >&2; false
fi
if docker compose exec -T db sh -c 'psql -X -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' < backend/sql/03_consultas_academicas.sql > "$EVID/consultas_academicas.txt" 2>&1; then
    echo '[OK] Oito consultas SQL executadas e salvas.'
else
    echo "[ERRO] Consultas SQL falharam. Veja $EVID/consultas_academicas.txt" >&2; tail -n 30 "$EVID/consultas_academicas.txt" >&2; false
fi

section '6/7 — Testes locais e evidências'
if [[ -x backend/.venv/bin/python ]] && backend/.venv/bin/python -m pytest --version >/dev/null 2>&1; then
    if (cd backend && .venv/bin/python -m pytest -q) > "$EVID/pytest.log" 2>&1; then
        cat "$EVID/pytest.log"
    else
        warning "Testes Python locais falharam. Veja $EVID/pytest.log"; tail -n 30 "$EVID/pytest.log"
    fi
else
    warning 'Pytest local não preparado. Testes de PostgreSQL e API foram executados; testes locais opcionais não executados.'
fi
docker compose ps -a | tee "$EVID/compose_ps.txt"
docker compose logs --no-color --tail=120 > "$EVID/logs_servicos.txt" 2>&1 || true
curl -fsS "http://127.0.0.1:$PORT/api/stats" -o "$EVID/estatisticas.json" || warning 'Falha ao obter estatísticas da API.'
curl -fsS "http://127.0.0.1:$PORT/api/prontuario/00000000001" -o "$EVID/prontuario_ficticio.json" || warning 'CPF fictício não encontrado (banco possivelmente já tinha dados).'

section '7/7 — Abrir apresentação'
if command -v xdg-open >/dev/null 2>&1 && { [[ -n "${DISPLAY:-}" ]] || [[ -n "${WAYLAND_DISPLAY:-}" ]]; }; then
    xdg-open "http://127.0.0.1:$PORT" >/dev/null 2>&1 || warning 'Não foi possível abrir navegador automaticamente.'
    xdg-open "http://127.0.0.1:$PORT/health" >/dev/null 2>&1 || true
    xdg-open "http://127.0.0.1:$PORT/docs" >/dev/null 2>&1 || warning 'Não foi possível abrir Swagger automaticamente.'
    for pdf in relatorios/ETAPA_1_MODELO_EER_FINAL.pdf relatorios/ETAPA_2_MAPEAMENTO_RELACIONAL_FINAL.pdf; do
        [[ -f "$pdf" ]] && xdg-open "$ROOT/$pdf" >/dev/null 2>&1 || true
    done
else
    warning 'Sessão gráfica indisponível; abra os endereços manualmente.'
fi
printf '\n[PRONTO] Interface: http://127.0.0.1:%s\n' "$PORT"
printf '[PRONTO] API interativa: http://127.0.0.1:%s/docs\n' "$PORT"
printf '[PRONTO] Evidências: %s\n' "$EVID"
printf '[PRONTO] Avisos em testes/dados: %s\n' "$WARN"
echo '[SEGURANÇA] Volume PostgreSQL e senha .env preservados. Para encerrar depois: docker compose down'
