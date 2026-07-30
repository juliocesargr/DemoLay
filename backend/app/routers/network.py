from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.api_deps import get_current_user
from app.db.models import ServicoProfissional, Usuario
from app.db.session import get_db
from app.schemas import CATEGORIAS_SERVICO, MembroRedeOut, ServicoIn, ServicoOut, ServicoUpdate

router = APIRouter()


def _pode_editar_servico(current_user: Usuario, servico: ServicoProfissional) -> bool:
    return current_user.perfil_acesso == "admin" or current_user.id == servico.usuario_id


def _enriquecer(servico: ServicoProfissional) -> ServicoProfissional:
    """Anexa nome/logo do capítulo do Demolay que oferece o serviço (fora
    do modelo, calculado na hora de montar a resposta) — dá contexto de
    rede sem precisar de uma chamada extra no cliente."""
    capitulo = servico.usuario.capitulo if servico.usuario else None
    servico.capitulo_nome = capitulo.nome if capitulo else None
    servico.capitulo_logo_url = capitulo.logo_url if capitulo else None
    return servico


@router.get("/categorias", response_model=list[str])
def list_categorias():
    return list(CATEGORIAS_SERVICO)


@router.get("/members", response_model=list[MembroRedeOut])
def search_members(
    q: str = "",
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    """Busca de Demolays em toda a rede, independente do capítulo — usado
    para encontrar um irmão de outro capítulo pelo nome."""
    termo = q.strip()
    if not termo:
        return []

    membros = (
        db.query(Usuario)
        .filter(Usuario.status == "Ativo")
        .filter(Usuario.nome.ilike(f"%{termo}%"))
        .order_by(Usuario.nome)
        .limit(30)
        .all()
    )
    return [
        MembroRedeOut(
            id=m.id,
            nome=m.nome,
            nickname=m.nickname,
            email=m.email,
            foto_url=m.foto_url,
            cargo=m.cargo,
            cid_demolay=m.cid_demolay,
            cidade=m.cidade,
            estado=m.estado,
            telefone=m.telefone,
            profissao=m.profissao,
            capitulo_nome=m.capitulo.nome if m.capitulo else None,
            capitulo_numero=m.capitulo.numero if m.capitulo else None,
        )
        for m in membros
    ]


@router.get("/services", response_model=list[ServicoOut])
def list_services(
    categoria: str | None = None,
    q: str | None = None,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    """Serviços ativos oferecidos por Demolays — visível a todos os
    capítulos (é uma rede entre membros, não algo restrito ao próprio
    capítulo, como o feed do Rolê DeMolay)."""
    query = db.query(ServicoProfissional).filter(ServicoProfissional.ativo.is_(True))
    if categoria:
        query = query.filter(ServicoProfissional.categoria == categoria)
    if q:
        termo = f"%{q}%"
        query = query.filter(
            (ServicoProfissional.titulo.ilike(termo)) | (ServicoProfissional.descricao.ilike(termo))
        )
    servicos = query.order_by(ServicoProfissional.criado_em.desc()).all()
    return [_enriquecer(s) for s in servicos]


@router.get("/services/mine", response_model=list[ServicoOut])
def list_my_services(
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    """Os próprios serviços do usuário logado, incluindo os inativos."""
    servicos = (
        db.query(ServicoProfissional)
        .filter(ServicoProfissional.usuario_id == current_user.id)
        .order_by(ServicoProfissional.criado_em.desc())
        .all()
    )
    return [_enriquecer(s) for s in servicos]


@router.post("/services", response_model=ServicoOut, status_code=status.HTTP_201_CREATED)
def create_service(
    payload: ServicoIn,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    if payload.categoria not in CATEGORIAS_SERVICO:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Categoria deve ser uma de: {', '.join(CATEGORIAS_SERVICO)}",
        )
    servico = ServicoProfissional(
        usuario_id=current_user.id,
        categoria=payload.categoria,
        titulo=payload.titulo,
        descricao=payload.descricao,
        contato=payload.contato,
    )
    db.add(servico)
    db.commit()
    db.refresh(servico)
    return _enriquecer(servico)


@router.patch("/services/{service_id}", response_model=ServicoOut)
def update_service(
    service_id: UUID,
    payload: ServicoUpdate,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    servico = db.get(ServicoProfissional, service_id)
    if servico is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Serviço não encontrado")
    if not _pode_editar_servico(current_user, servico):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Sem permissão")

    dados = payload.model_dump(exclude_unset=True)
    if "categoria" in dados and dados["categoria"] not in CATEGORIAS_SERVICO:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Categoria deve ser uma de: {', '.join(CATEGORIAS_SERVICO)}",
        )
    for campo, valor in dados.items():
        setattr(servico, campo, valor)
    db.commit()
    db.refresh(servico)
    return _enriquecer(servico)


@router.delete("/services/{service_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_service(
    service_id: UUID,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    servico = db.get(ServicoProfissional, service_id)
    if servico is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Serviço não encontrado")
    if not _pode_editar_servico(current_user, servico):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Sem permissão")
    db.delete(servico)
    db.commit()
