#!/usr/bin/env bash
# Prepara a entrega e imagens Docker sem iniciar aplicação, banco ou frontend.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
section(){ echo;echo "=== $* ==="; }
section '1/5 - Conferir comandos locais'
for cmd in python3 docker curl; do command -v "$cmd" >/dev/null || { echo "[ERRO] Ausente: $cmd" >&2;exit 1;}; done
docker info >/dev/null || { echo '[ERRO] Docker inacessível; confira o daemon e suas permissões.' >&2;exit 1; }
docker compose version
section '2/5 - Configuração sem expor a senha'
if [ ! -f .env ]; then
 python3 - <<'PY'
from pathlib import Path
import secrets,os
content=Path('.env.example').read_text().replace('trocar-esta-senha-antes-de-expor',secrets.token_urlsafe(24))
fd=os.open('.env',os.O_CREAT|os.O_EXCL|os.O_WRONLY,0o600)
with os.fdopen(fd,'w') as f:f.write(content)
print('[OK] Novo .env com senha aleatória, não exibida.')
PY
fi
chmod 600 .env
python3 - <<'PY'
from pathlib import Path
v={}
for line in Path('.env').read_text().splitlines():
 if not line.strip() or line.lstrip().startswith('#') or '=' not in line:continue
 k,p=line.split('=',1);v[k.strip()]=p.strip()
for field in ('POSTGRES_USER','POSTGRES_DB','POSTGRES_PASSWORD'):
 assert v.get(field),f'{field} ausente/sem valor'
assert v['POSTGRES_PASSWORD'] != 'trocar-esta-senha-antes-de-expor','Senha de exemplo não permitida'
port=v.get('APP_PORT','8080');assert port.isdecimal() and 1<=int(port)<=65535,'APP_PORT inválida'
print('[OK] .env conferido. Porta:',port)
PY
section '3/5 - Preparar testes locais e validar diagramas'
python3 -m venv backend/.venv
backend/.venv/bin/python -m pip install -q -r backend/requirements-dev-local.txt
backend/.venv/bin/python scripts/validar_entrega.py
python3 - <<'PY'
from pathlib import Path
for folder in ('backend/app','backend/tests','scripts'):
 for path in Path(folder).glob('*.py'):
  compile(path.read_text(encoding='utf-8'),str(path),'exec')
print('[OK] Sintaxe Python validada sem executar a aplicação.')
PY
for f in scripts/*.sh;do bash -n "$f";done
if command -v node >/dev/null 2>&1;then node --check frontend/app.js;fi
echo '[OK] Python, Bash e diagramas semânticos validados.'
section '4/5 - Verificar configuração e preparar imagens Docker, sem executar'
docker compose config -q
docker compose build backend
docker compose pull db frontend
section '5/5 - Resultado'
echo '[PRONTO] O projeto está preparado; serviços não foram iniciados por este script.'
echo 'Para apresentar: bash scripts/EXECUTAR_E_VALIDAR_FEDORA.sh'
echo 'Se a API não responder: bash scripts/DIAGNOSTICAR_HEALTH_FEDORA.sh'
