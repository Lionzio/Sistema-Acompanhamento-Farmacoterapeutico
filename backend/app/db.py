import os
from pathlib import Path
from sqlalchemy import create_engine, event, text
from sqlalchemy.engine import URL
from sqlalchemy.orm import sessionmaker
from .schema import metadata

database_url = os.environ.get('DATABASE_URL')
if database_url:
    url = database_url
elif os.environ.get('DB_HOST'):
    # URL.create safely handles passwords containing @, /, :, or other reserved characters.
    url = URL.create('postgresql+psycopg',
        username=os.environ.get('POSTGRES_USER', 'grupo3'),
        password=os.environ.get('POSTGRES_PASSWORD', ''),
        host=os.environ['DB_HOST'],
        port=int(os.environ.get('DB_PORT', '5432')),
        database=os.environ.get('POSTGRES_DB', 'farmacoterapia'))
else:
    # Do not silently start an unrelated SQLite database in a real deployment.
    # Tests may set DATABASE_URL=sqlite:///..., but a normal installation requires PostgreSQL.
    raise RuntimeError('Banco não configurado: defina DATABASE_URL ou DB_HOST/POSTGRES_* (PostgreSQL).')

is_sqlite = str(url).startswith('sqlite')
connect_args = {'check_same_thread': False} if is_sqlite else {}
engine = create_engine(url, pool_pre_ping=True, connect_args=connect_args)

if is_sqlite:
    @event.listens_for(engine, 'connect')
    def enable_sqlite_fk(dbapi_connection, _):
        dbapi_connection.execute('PRAGMA foreign_keys=ON')

SessionLocal = sessionmaker(bind=engine, autoflush=False, autocommit=False)

def initialize():
    metadata.create_all(engine)
    if engine.dialect.name == 'postgresql':
        # Idempotent function/trigger definitions, executed after table creation.
        sql = (Path(__file__).resolve().parent.parent / 'sql' / '02_integrity.sql').read_text()
        with engine.begin() as conn:
            for statement in sql.split('-- STATEMENT --'):
                executable = '\n'.join(line for line in statement.splitlines()
                                       if not line.lstrip().startswith('--')).strip()
                if executable:
                    # SQLAlchemy compila %% do PL/pgSQL para o paramstyle do psycopg.
                    conn.execute(text(executable))
