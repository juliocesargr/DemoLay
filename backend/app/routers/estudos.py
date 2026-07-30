from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.api_deps import get_current_user
from app.db.models import MaterialEstudo, Usuario
from app.db.session import get_db
from app.schemas import CATEGORIAS_ESTUDO, EstudoIn, EstudoOut, EstudoUpdate

router = APIRouter()


def _pode_gerenciar_estudos(current_user: Usuario) -> bool:
    """Conteúdo de estudos é curado — só Mestre Conselheiro ou admin
    publicam/editam, mas qualquer membro autenticado pode ler."""
    return current_user.perfil_acesso in ("admin", "mestre_conselheiro")


@router.get("/categorias", response_model=list[str])
def list_categorias():
    return list(CATEGORIAS_ESTUDO)


@router.get("", response_model=list[EstudoOut])
def list_estudos(
    categoria: str | None = None,
    q: str | None = None,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    query = db.query(MaterialEstudo)
    if categoria:
        query = query.filter(MaterialEstudo.categoria == categoria)
    if q:
        termo = f"%{q}%"
        query = query.filter((MaterialEstudo.titulo.ilike(termo)) | (MaterialEstudo.conteudo.ilike(termo)))
    return query.order_by(MaterialEstudo.criado_em.desc()).all()


@router.get("/{estudo_id}", response_model=EstudoOut)
def get_estudo(
    estudo_id: UUID,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    estudo = db.get(MaterialEstudo, estudo_id)
    if estudo is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Material não encontrado")
    return estudo


@router.post("", response_model=EstudoOut, status_code=status.HTTP_201_CREATED)
def create_estudo(
    payload: EstudoIn,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    if not _pode_gerenciar_estudos(current_user):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Apenas o Mestre Conselheiro ou administrador podem publicar material de estudo",
        )
    if payload.categoria not in CATEGORIAS_ESTUDO:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Categoria deve ser uma de: {', '.join(CATEGORIAS_ESTUDO)}",
        )
    estudo = MaterialEstudo(
        categoria=payload.categoria,
        titulo=payload.titulo,
        conteudo=payload.conteudo,
        arquivo_url=payload.arquivo_url,
        arquivo_nome=payload.arquivo_nome,
        autor_id=current_user.id,
    )
    db.add(estudo)
    db.commit()
    db.refresh(estudo)
    return estudo


@router.patch("/{estudo_id}", response_model=EstudoOut)
def update_estudo(
    estudo_id: UUID,
    payload: EstudoUpdate,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    if not _pode_gerenciar_estudos(current_user):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Sem permissão")
    estudo = db.get(MaterialEstudo, estudo_id)
    if estudo is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Material não encontrado")

    dados = payload.model_dump(exclude_unset=True)
    if "categoria" in dados and dados["categoria"] not in CATEGORIAS_ESTUDO:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Categoria deve ser uma de: {', '.join(CATEGORIAS_ESTUDO)}",
        )
    for campo, valor in dados.items():
        setattr(estudo, campo, valor)
    db.commit()
    db.refresh(estudo)
    return estudo


@router.delete("/{estudo_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_estudo(
    estudo_id: UUID,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    if not _pode_gerenciar_estudos(current_user):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Sem permissão")
    estudo = db.get(MaterialEstudo, estudo_id)
    if estudo is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Material não encontrado")
    db.delete(estudo)
    db.commit()
