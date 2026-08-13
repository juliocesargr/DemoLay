"""Operações administrativas de manutenção — hoje só a limpeza total da
base de dados, usada para "resetar" o app antes de um lançamento real
(mantém a estrutura de capítulos e as contas admin, apaga o resto).

Não tem nenhum botão correspondente no app — é chamado diretamente via
HTTP por quem tem acesso admin, de propósito, para não deixar uma ação tão
destrutiva exposta na interface do dia a dia.
"""
from pydantic import BaseModel
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.api_deps import require_admin
from app.db.models import (
    AtaReuniao,
    Aviso,
    Comentario,
    Evento,
    LancamentoFinanceiro,
    MaterialEstudo,
    Mensalidade,
    Notificacao,
    Presenca,
    PostLike,
    ServicoProfissional,
    SocialPost,
    Usuario,
    responsaveis_dependentes,
)
from app.db.session import get_db

router = APIRouter()

FRASE_CONFIRMACAO = "APAGAR TUDO"


class ResetDatabaseIn(BaseModel):
    confirmacao: str


@router.post("/reset-database")
def reset_database(
    payload: ResetDatabaseIn,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_admin),
):
    """Apaga TODOS os dados de Rolê, Agenda, Financeiro, Network, Estudos,
    notificações e usuários não-admin. Mantém os capítulos e as contas com
    perfil_acesso == 'admin'. Irreversível — exige a frase de confirmação
    exata no corpo da requisição."""
    if payload.confirmacao != FRASE_CONFIRMACAO:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f'Envie "confirmacao": "{FRASE_CONFIRMACAO}" para confirmar esta operação irreversível.',
        )

    contagem = {
        "comentarios": db.query(Comentario).delete(),
        "curtidas": db.query(PostLike).delete(),
        "posts": db.query(SocialPost).delete(),
        "avisos": db.query(Aviso).delete(),
        "notificacoes": db.query(Notificacao).delete(),
        "presencas": db.query(Presenca).delete(),
        "atas": db.query(AtaReuniao).delete(),
        "lancamentos_financeiros": db.query(LancamentoFinanceiro).delete(),
        "servicos_profissionais": db.query(ServicoProfissional).delete(),
        "materiais_estudo": db.query(MaterialEstudo).delete(),
        "mensalidades": db.query(Mensalidade).delete(),
    }
    db.execute(responsaveis_dependentes.delete())
    contagem["eventos"] = db.query(Evento).delete()
    contagem["usuarios_removidos"] = (
        db.query(Usuario).filter(Usuario.perfil_acesso != "admin").delete(synchronize_session=False)
    )

    db.commit()
    return {"ok": True, "removidos": contagem}
