#!/usr/bin/env bash
set -euo pipefail
# Validação de código em ambiente virtual local, sem VPN, dnf ou Docker.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
command -v python3 >/dev/null || { echo 'Python 3 necessário.' >&2; exit 1; }
if [ ! -x backend/.venv/bin/python ]; then
  python3 -m venv backend/.venv
fi
backend/.venv/bin/python -m pip install -q -r backend/requirements-dev-local.txt
(cd backend && .venv/bin/python -m pytest -q)
backend/.venv/bin/python scripts/validar_entrega.py
if command -v node >/dev/null; then
  node --check frontend/app.js
else
  echo 'Node.js indisponível; sintaxe JavaScript não validada aqui.'
fi
echo 'Validação local concluída (PostgreSQL/Docker exigem verificação separada).'
