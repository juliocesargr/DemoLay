from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

from app.core.config import settings
from app.db.models import Base

# Por padrão usa SQLite localmente (zero configuração). Para usar Postgres
# (recomendado em produção), defina DATABASE_URL no `.env`, por exemplo:
#   DATABASE_URL=postgresql+psycopg://demolay:demolay@localhost:5432/demolay
# Um `docker-compose.yml` com um Postgres já configurado para esse exemplo
# está disponível na raiz do backend.
SQLALCHEMY_DATABASE_URL = settings.database_url or "sqlite:///./demolay.db"

if SQLALCHEMY_DATABASE_URL.startswith("sqlite"):
    connect_args = {"check_same_thread": False}
else:
    # O Supabase (assim como outros Postgres gerenciados) recomenda usar o
    # connection pooler em modo *transaction* (PgBouncer). Nesse modo, cada
    # transação pode ser servida por uma conexão física diferente, o que
    # quebra prepared statements do lado do servidor — por isso desligamos
    # esse cache do psycopg aqui.
    connect_args = {"prepare_threshold": None}

engine = create_engine(SQLALCHEMY_DATABASE_URL, connect_args=connect_args)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)


def init_db() -> None:
    Base.metadata.create_all(bind=engine)


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
