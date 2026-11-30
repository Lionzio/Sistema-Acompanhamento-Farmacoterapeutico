"""Regressão final para CPF como chave e execução das oito consultas acadêmicas."""
from pathlib import Path
from sqlalchemy import text


def test_cpf_as_natural_key_and_validation(client):
    meta = client.get('/api/meta').json()
    for name in ('paciente','profissional_saude','estagiario'):
        assert meta[name]['primary_key'] == ['cpf']
        assert meta[name]['fields'][0]['name'] != 'id_paciente'
    assert meta['contato_emergencia']['primary_key'] == ['cpf_paciente']
    assert meta['medico']['primary_key'] == ['cpf_profissional']
    r = client.post('/api/paciente',json={'nome_completo':'Inválido',
                    'data_nascimento':'1990-01-01','cpf':'abcdefghijk'})
    assert r.status_code == 422, r.text
    r = client.post('/api/paciente',json={'nome_completo':'Inválido',
                    'data_nascimento':'1990-01-01','cpf':'123.456.789-00'})
    assert r.status_code == 422, r.text
    r = client.post('/api/paciente',json={'nome_completo':'Válido fictício',
                    'data_nascimento':'1990-01-01','cpf':'92222222222'})
    assert r.status_code == 201, r.text
    assert client.get('/api/paciente/92222222222').status_code == 200
    assert client.get('/api/paciente/92222222223').status_code == 404
    assert client.post('/api/consulta',json={
        'cpf_paciente':12345678901,'cpf_profissional':'22222222222',
        'id_estabelecimento':1,'data_realizacao':'2026-11-04T10:00:00'
    }).status_code==422


def test_eight_academic_sql_queries_are_executable(client):
    """Run SQL from delivery against the same SQLite schema used by API tests."""
    from app.db import engine
    sql = (Path(__file__).resolve().parents[1]/'sql/03_consultas_academicas.sql').read_text()
    no_comments = '\n'.join(line for line in sql.splitlines() if not line.lstrip().startswith('--'))
    statements = [part.strip() for part in no_comments.split(';') if part.strip()]
    assert len(statements) == 8, len(statements)
    with engine.connect() as conn:
        for statement in statements:
            result = conn.execute(text(statement))
            assert result.returns_rows
            result.fetchall()
