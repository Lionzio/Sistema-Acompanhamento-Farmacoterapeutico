# Backend — Etapa 3

Stack: **Python 3.12 + FastAPI + SQLAlchemy + PostgreSQL 16**. O banco oficial é PostgreSQL. O SQLite só é usado pelo pytest com base temporária.

- `app/schema.py`: definição das 20 relações, PKs/FKs/UNIQUE/CHECK.
- `app/db.py`: conexão e aplicação das triggers na inicialização.
- `app/main.py`: CRUD genérico, prontuário, metadados e relatórios.
- `app/seed_demo.py`: exemplos inteiramente fictícios.
- `app/check_postgres.py`: teste transacional das regras do PostgreSQL.
- `sql/01_schema_postgres.sql`: DDL do esquema físico.
- `sql/02_integrity.sql`: triggers de subclasses e coerência consulta/atendimento.
- `sql/03_consultas_academicas.sql`: 8 consultas com JOIN, agrupamento e filtros.
- `examples/requisicoes.http`: exemplos para REST Client e Swagger.
- `tests/`: testes automatizados com SQLite auxiliar.

Execute pela raiz com `docker compose up --build -d`. Abra `/docs` ou `/api/meta` pela porta local do frontend. O backend não é exposto diretamente na máquina por padrão.
