"""Isolated test database shared across modules; app imports happen after configuration."""
import os
import pytest
from fastapi.testclient import TestClient

@pytest.fixture(scope='session')
def client(tmp_path_factory):
    database = tmp_path_factory.mktemp('grupo3_suite') / 'suite.sqlite'
    os.environ['DATABASE_URL'] = f'sqlite:///{database}'
    from app.main import app
    with TestClient(app) as client:
        yield client
