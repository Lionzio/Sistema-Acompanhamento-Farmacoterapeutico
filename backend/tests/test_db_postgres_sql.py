"""Regression for PL/pgSQL RAISE EXCEPTION with psycopg pyformat driver."""
from pathlib import Path
from sqlalchemy import text
from sqlalchemy.dialects.postgresql.psycopg import PGDialect_psycopg


def test_trigger_function_percent_compiled_for_psycopg():
    sql = (Path(__file__).resolve().parents[1] / 'sql' / '02_integrity.sql').read_text(encoding='utf-8')
    function = next(chunk for chunk in sql.split('-- STATEMENT --')
                    if 'CREATE OR REPLACE FUNCTION validar_subclasse_profissional' in chunk)
    compiled = text(function.strip()).compile(dialect=PGDialect_psycopg())
    assert "'Profissional %% inexistente'" in compiled.string
    assert not compiled.params
