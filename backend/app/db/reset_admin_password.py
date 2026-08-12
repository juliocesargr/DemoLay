"""Redefine a senha da conta administradora principal.

Não existe fluxo de "esqueci minha senha" no app — a senha do admin só é
mostrada uma vez, na criação (ver `bootstrap.py`). Se ela for perdida, este
script é o jeito de definir uma nova diretamente no banco.

Uso (no Shell do serviço backend no Render, ou localmente com a mesma
DATABASE_URL do banco de produção):
    python -m app.db.reset_admin_password "NovaSenhaForte123!"
"""
import sys

from app.core.security import hash_password
from app.db.models import Usuario
from app.db.session import SessionLocal, init_db

ADMIN_EMAIL = "administrador@administrador.com"


def reset_admin_password(nova_senha: str) -> None:
    if len(nova_senha) < 8:
        raise SystemExit("A nova senha precisa ter pelo menos 8 caracteres.")

    init_db()
    db = SessionLocal()
    try:
        admin = db.query(Usuario).filter(Usuario.email == ADMIN_EMAIL).first()
        if admin is None:
            raise SystemExit(f"Usuário administrador não encontrado ({ADMIN_EMAIL}).")

        admin.senha_hash = hash_password(nova_senha)
        db.commit()
        print(f"Senha do administrador ({ADMIN_EMAIL}) redefinida com sucesso.")
    finally:
        db.close()


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit('Uso: python -m app.db.reset_admin_password "NovaSenha"')
    reset_admin_password(sys.argv[1])
