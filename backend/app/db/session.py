from sqlalchemy import create_engine, inspect, text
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
    _run_light_migrations()


def _run_light_migrations() -> None:
    """`create_all` só cria tabelas que ainda não existem — não adiciona
    colunas novas em tabelas já existentes. Para não precisar de um sistema
    de migração completo (Alembic) só por causa de colunas pontuais, cada
    coluna nova adicionada depois do lançamento inicial é registrada aqui,
    de forma idempotente (segura rodar em todo startup)."""
    inspector = inspect(engine)
    if "lancamentos_financeiros" not in inspector.get_table_names():
        return

    colunas = {c["name"] for c in inspector.get_columns("lancamentos_financeiros")}
    is_pg = engine.dialect.name == "postgresql"

    with engine.begin() as conn:
        if "usuario_id" not in colunas:
            if is_pg:
                conn.execute(
                    text(
                        "ALTER TABLE lancamentos_financeiros "
                        "ADD COLUMN IF NOT EXISTS usuario_id UUID REFERENCES usuarios(id)"
                    )
                )
            else:
                conn.execute(text("ALTER TABLE lancamentos_financeiros ADD COLUMN usuario_id CHAR(32)"))

        if "parcela_grupo_id" not in colunas:
            if is_pg:
                conn.execute(
                    text(
                        "ALTER TABLE lancamentos_financeiros "
                        "ADD COLUMN IF NOT EXISTS parcela_grupo_id UUID"
                    )
                )
                conn.execute(
                    text(
                        "ALTER TABLE lancamentos_financeiros "
                        "ADD COLUMN IF NOT EXISTS parcela_numero INTEGER"
                    )
                )
                conn.execute(
                    text(
                        "ALTER TABLE lancamentos_financeiros "
                        "ADD COLUMN IF NOT EXISTS parcela_total INTEGER"
                    )
                )
            else:
                conn.execute(text("ALTER TABLE lancamentos_financeiros ADD COLUMN parcela_grupo_id CHAR(32)"))
                conn.execute(text("ALTER TABLE lancamentos_financeiros ADD COLUMN parcela_numero INTEGER"))
                conn.execute(text("ALTER TABLE lancamentos_financeiros ADD COLUMN parcela_total INTEGER"))


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
