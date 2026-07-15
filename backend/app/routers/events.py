from datetime import datetime, timezone
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.api_deps import get_current_user, require_mestre_ou_admin
from app.db.models import Evento, SocialPost, Usuario
from app.db.session import get_db
from app.routers.social import _to_post_out
from app.schemas import EventoIn, EventoOut, EventoRejectIn, SocialPostOut

router = APIRouter()


@router.get("", response_model=list[EventoOut])
def list_events(
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    """Lista os eventos já aprovados do capítulo (agenda pública)."""
    query = db.query(Evento).filter(Evento.status == "aprovado")
    if current_user.capitulo_id is not None:
        query = query.filter(Evento.capitulo_id == current_user.capitulo_id)
    return query.order_by(Evento.data).all()


@router.get("/mine", response_model=list[EventoOut])
def list_my_events(
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    """Lista os eventos criados pelo próprio usuário, em qualquer status,
    para que ele acompanhe se foram aprovados/rejeitados."""
    return (
        db.query(Evento)
        .filter(Evento.organizador_id == current_user.id)
        .order_by(Evento.criado_em.desc())
        .all()
    )


@router.get("/pending", response_model=list[EventoOut])
def list_pending_events(
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_mestre_ou_admin),
):
    """Fila de aprovação: eventos pendentes do capítulo, visível apenas
    para Mestre Conselheiro ou administradores."""
    query = db.query(Evento).filter(Evento.status == "pendente")
    if current_user.capitulo_id is not None:
        query = query.filter(Evento.capitulo_id == current_user.capitulo_id)
    return query.order_by(Evento.criado_em).all()


@router.post("", response_model=EventoOut, status_code=status.HTTP_201_CREATED)
def create_event(
    payload: EventoIn,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    if current_user.capitulo_id is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Usuário não está vinculado a um capítulo",
        )

    responsavel = db.get(Usuario, payload.organizador_id)
    if responsavel is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail="Responsável inválido"
        )

    # Mestre Conselheiro e administradores já têm autoridade para aprovar
    # eventos, então o próprio evento que criam nasce aprovado.
    auto_aprovado = current_user.perfil_acesso in ("admin", "mestre_conselheiro")

    evento = Evento(
        capitulo_id=current_user.capitulo_id,
        organizador_id=payload.organizador_id,
        titulo=payload.titulo,
        descricao=payload.descricao,
        data=payload.data,
        hora=payload.hora,
        local=payload.local,
        limite_participantes=payload.limite_participantes,
        tipo=payload.tipo,
        status="aprovado" if auto_aprovado else "pendente",
        aprovado_por_id=current_user.id if auto_aprovado else None,
        aprovado_em=datetime.now(timezone.utc) if auto_aprovado else None,
    )
    db.add(evento)
    db.commit()
    db.refresh(evento)
    return evento


@router.post("/{event_id}/approve", response_model=EventoOut)
def approve_event(
    event_id: UUID,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_mestre_ou_admin),
):
    evento = db.get(Evento, event_id)
    if evento is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Evento não encontrado")
    if evento.status != "pendente":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail="Este evento já foi analisado"
        )

    evento.status = "aprovado"
    evento.aprovado_por_id = current_user.id
    evento.aprovado_em = datetime.now(timezone.utc)
    evento.motivo_rejeicao = None
    db.commit()
    db.refresh(evento)
    return evento


@router.post("/{event_id}/reject", response_model=EventoOut)
def reject_event(
    event_id: UUID,
    payload: EventoRejectIn,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_mestre_ou_admin),
):
    evento = db.get(Evento, event_id)
    if evento is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Evento não encontrado")
    if evento.status != "pendente":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail="Este evento já foi analisado"
        )

    evento.status = "rejeitado"
    evento.aprovado_por_id = current_user.id
    evento.aprovado_em = datetime.now(timezone.utc)
    evento.motivo_rejeicao = payload.motivo
    db.commit()
    db.refresh(evento)
    return evento


@router.post("/{event_id}/publish", response_model=SocialPostOut, status_code=status.HTTP_201_CREATED)
def publish_event_to_feed(
    event_id: UUID,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    """Cria uma publicação no Rolê DeMolay vinculada ao evento, usada após o
    usuário confirmar 'Deseja publicar este evento no feed do Rolê DeMolay?'.
    Só é permitido para eventos já aprovados pelo Mestre Conselheiro."""
    evento = db.get(Evento, event_id)
    if evento is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Evento não encontrado")
    if evento.status != "aprovado":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Somente eventos aprovados pelo Mestre Conselheiro podem ser publicados no feed",
        )

    conteudo = (
        f"📅 Novo evento: {evento.titulo}\n"
        f"🗓️ {evento.data.strftime('%d/%m/%Y')} às {evento.hora.strftime('%H:%M')}\n"
        f"📍 {evento.local}\n\n"
        f"{evento.descricao}"
    )
    post = SocialPost(
        usuario_id=current_user.id,
        conteudo=conteudo,
        evento_id=evento.id,
    )
    db.add(post)
    db.commit()
    db.refresh(post)
    return _to_post_out(post, current_user)
