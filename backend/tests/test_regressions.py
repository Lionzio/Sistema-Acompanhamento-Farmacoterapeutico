"""Regression tests for clinical values, reports and deployment configuration."""
import os
import subprocess
import sys
from datetime import date, timedelta
from pathlib import Path


def test_invalid_numbers_rejected_before_database(client):
    res = client.post('/api/medicao_clinica', json={
        'valor': 'NaN', 'data_hora':'2026-10-31T10:00:00',
        'cpf_paciente': 1, 'id_tipo_parametro': 1})
    assert res.status_code == 422, res.text
    assert 'finito' in res.json()['detail']
    res = client.post('/api/medicao_clinica', json={
        'valor': 'Infinity', 'data_hora':'2026-10-31T10:00:00',
        'cpf_paciente': 1, 'id_tipo_parametro': 1})
    assert res.status_code == 422, res.text


def test_timezone_aware_timestamps_rejected(client):
    # Database stores local wall time without timezone, so silently dropping a timezone is unsafe.
    r = client.post('/api/consulta', json={'data_realizacao':'2026-10-31T09:00:00Z',
        'cpf_paciente':1,'cpf_profissional':1,'id_estabelecimento':1})
    assert r.status_code == 422, r.text


def test_finished_treatment_is_not_active(client):
    def post(table, data):
        r=client.post('/api/'+table,json=data)
        assert r.status_code == 201, r.text
        return r.json()
    p=post('paciente',{'nome_completo':'Regressão Fictícia', 'data_nascimento':'1990-05-01','cpf':'10000000001'})
    m=post('medicamento',{'nome_medicamento':'Exemplo regressão'})
    common={'cpf_paciente':p['cpf'],'id_medicamento':m['id_medicamento'],
            'dose_prescrita':'1', 'forma_farmaceutica':'comprimido',
            'via_administracao':'oral','frequencia_uso':'diária',
            'data_inicio':str(date.today()-timedelta(days=10))}
    finished=post('uso_medicamento', {**common,'data_termino_efetiva':str(date.today()+timedelta(days=1))})
    ongoing=post('uso_medicamento', common)
    active=client.get('/api/relatorios/tratamentos-ativos').json()['items']
    keys={v['id_uso'] for v in active}
    assert finished['id_uso'] not in keys
    assert ongoing['id_uso'] in keys


def test_no_implicit_sqlite_database_when_unconfigured():
    # Run in a separate interpreter to avoid cached import from other tests.
    env={k:v for k,v in os.environ.items() if k not in {'DATABASE_URL','DB_HOST'}}
    result=subprocess.run([sys.executable,'-c','import app.db'],env=env,
                          cwd=Path(__file__).parents[1],capture_output=True,text=True)
    assert result.returncode != 0
    assert 'Banco não configurado' in result.stderr


def test_age_is_derived_from_birth_date(client):
    """Age must not be persisted as a redundant attribute on PACIENTE."""
    p = client.post('/api/paciente', json={
        'nome_completo':'Idade demonstrativa', 'data_nascimento':'2001-11-03',
        'cpf':'19999999998'})
    assert p.status_code == 201, p.text
    from datetime import date
    data = client.get('/api/prontuario/' + str(p.json()['cpf']))
    assert data.status_code == 200, data.text
    birthday = date(2001, 11, 3)
    today = date.today()
    age = today.year - birthday.year - ((today.month, today.day)<(birthday.month, birthday.day))
    assert data.json()['idade'] == age
    assert 'idade' not in p.json()
