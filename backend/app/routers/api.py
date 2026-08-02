from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.api_deps import get_current_user, require_admin, require_mestre_ou_admin
from app.core.security import hash_password
from app.db.models import Aviso, Capitulo, Mensalidade, Usuario
from app.db.session import get_db
from app.schemas import (
    NIVEIS_VALIDOS,
    PERFIS_VALIDOS,
    AvisoOut,
    CapituloIn,
    CapituloLogoUpdate,
    CapituloOut,
    MensalidadeOut,
    UsuarioIn,
    UsuarioOut,
    UsuarioPhotoUpdate,
    UsuarioUpdate,
)

router = APIRouter()


@router.get("/users", response_model=list[UsuarioOut])
def get_users(
    capitulo_id: UUID | None = None,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    query = db.query(Usuario)
    if capitulo_id is not None and current_user.perfil_acesso == "admin":
        # Só o admin pode consultar membros de um capítulo que não é o seu
        # (ex.: ao gerenciar um capítulo específico sem estar vinculado a
        # nenhum em particular).
        query = query.filter(Usuario.capitulo_id == capitulo_id)
    elif current_user.capitulo_id is not None:
        query = query.filter(Usuario.capitulo_id == current_user.capitulo_id)
    return query.order_by(Usuario.nome).all()


@router.post("/users", response_model=UsuarioOut, status_code=status.HTTP_201_CREATED)
def create_user(
    payload: UsuarioIn,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_admin),
):
    """Cadastro de novos usuários: restrito ao perfil administrador
    ('master'), que é quem atribui o perfil de acesso de cada membro."""
    if payload.perfil_acesso not in PERFIS_VALIDOS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"perfil_acesso deve ser um de: {', '.join(PERFIS_VALIDOS)}",
        )
    if payload.nivel is not None and payload.nivel not in NIVEIS_VALIDOS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"nivel deve ser um de: {', '.join(NIVEIS_VALIDOS)}",
        )

    # E-mails são sempre normalizados para minúsculo, tanto para evitar
    # contas duplicadas que só diferem em caixa quanto para permitir o
    # login sem diferenciar maiúsculas/minúsculas.
    email = payload.email.strip().lower()
    nickname = payload.nickname.strip().lower() if payload.nickname else None

    if db.query(Usuario).filter(Usuario.email == email).first() is not None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail="Já existe um usuário com este e-mail"
        )

    if nickname is not None and db.query(Usuario).filter(Usuario.nickname == nickname).first() is not None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail="Já existe um usuário com este apelido"
        )

    if payload.capitulo_id is not None and db.get(Capitulo, payload.capitulo_id) is None:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Capítulo inválido")

    usuario = Usuario(
        nome=payload.nome,
        email=email,
        nickname=nickname,
        senha_hash=hash_password(payload.senha),
        perfil_acesso=payload.perfil_acesso,
        capitulo_id=payload.capitulo_id,
        cargo=payload.cargo,
        cep=payload.cep,
        cidade=payload.cidade,
        estado=payload.estado,
        cid_demolay=payload.cid_demolay,
        telefone=payload.telefone,
        profissao=payload.profissao,
        nivel=payload.nivel or "iniciatico",
        foto_url=payload.foto_url,
        status="Ativo",
    )
    db.add(usuario)
    db.commit()
    db.refresh(usuario)
    return usuario


@router.patch("/users/me/photo", response_model=UsuarioOut)
def update_own_photo(
    payload: UsuarioPhotoUpdate,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    """Permite que o próprio usuário troque sua foto de perfil, sem
    precisar de permissão de administrador."""
    current_user.foto_url = payload.foto_url
    db.commit()
    db.refresh(current_user)
    return current_user


@router.patch("/users/{user_id}", response_model=UsuarioOut)
def update_user(
    user_id: UUID,
    payload: UsuarioUpdate,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_admin),
):
    """Edita um usuário já cadastrado (perfil de acesso, capítulo, dados
    pessoais, status, senha). Restrito ao administrador."""
    usuario = db.get(Usuario, user_id)
    if usuario is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Usuário não encontrado")

    dados = payload.model_dump(exclude_unset=True)

    if "perfil_acesso" in dados and dados["perfil_acesso"] not in PERFIS_VALIDOS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"perfil_acesso deve ser um de: {', '.join(PERFIS_VALIDOS)}",
        )
    if "nivel" in dados and dados["nivel"] not in NIVEIS_VALIDOS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"nivel deve ser um de: {', '.join(NIVEIS_VALIDOS)}",
        )

    if "email" in dados:
        email = dados["email"].strip().lower()
        existente = db.query(Usuario).filter(Usuario.email == email, Usuario.id != user_id).first()
        if existente is not None:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST, detail="Já existe um usuário com este e-mail"
            )
        dados["email"] = email

    if "nickname" in dados and dados["nickname"] is not None:
        nickname = dados["nickname"].strip().lower()
        existente = db.query(Usuario).filter(Usuario.nickname == nickname, Usuario.id != user_id).first()
        if existente is not None:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST, detail="Já existe um usuário com este apelido"
            )
        dados["nickname"] = nickname

    if "capitulo_id" in dados and dados["capitulo_id"] is not None:
        if db.get(Capitulo, dados["capitulo_id"]) is None:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Capítulo inválido")

    nova_senha = dados.pop("nova_senha", None)
    if nova_senha:
        usuario.senha_hash = hash_password(nova_senha)

    for field, value in dados.items():
        setattr(usuario, field, value)

    db.commit()
    db.refresh(usuario)
    return usuario


@router.delete("/users/{user_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_user(
    user_id: UUID,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_admin),
):
    """Exclui um usuário. Usado principalmente para recusar um cadastro
    feito via link de convite (status "Pendente"), mas funciona para
    qualquer usuário. Restrito ao administrador."""
    usuario = db.get(Usuario, user_id)
    if usuario is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Usuário não encontrado")
    db.delete(usuario)
    db.commit()


@router.get("/chapter", response_model=CapituloOut)
def get_chapter(
    capitulo_id: UUID | None = None,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    """Retorna o capítulo do usuário logado. Administradores sem capítulo
    fixo (ex.: a conta principal) podem consultar um capítulo específico
    passando `?capitulo_id=`."""
    if capitulo_id is not None and current_user.perfil_acesso == "admin":
        capitulo = db.get(Capitulo, capitulo_id)
    else:
        capitulo = current_user.capitulo

    if capitulo is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Nenhum capítulo vinculado a este usuário. Selecione ou cadastre um capítulo.",
        )
    return capitulo


@router.get("/chapters", response_model=list[CapituloOut])
def list_chapters(
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_admin),
):
    """Lista todos os capítulos cadastrados, usado pelo admin ao criar
    novos usuários ou capítulos."""
    return db.query(Capitulo).order_by(Capitulo.nome).all()


@router.post("/chapters", response_model=CapituloOut, status_code=status.HTTP_201_CREATED)
def create_chapter(
    payload: CapituloIn,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_admin),
):
    if db.query(Capitulo).filter(Capitulo.numero == payload.numero).first() is not None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail="Já existe um capítulo com este número"
        )

    capitulo = Capitulo(**payload.model_dump())
    db.add(capitulo)
    db.commit()
    db.refresh(capitulo)
    return capitulo


@router.patch("/chapters/{capitulo_id}", response_model=CapituloOut)
def update_chapter(
    capitulo_id: UUID,
    payload: CapituloIn,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_mestre_ou_admin),
):
    """Edita os dados do capítulo (história, contatos, etc.). Restrito ao
    Mestre Conselheiro/admin do próprio capítulo ou a qualquer admin."""
    capitulo = db.get(Capitulo, capitulo_id)
    if capitulo is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Capítulo não encontrado")
    if current_user.perfil_acesso != "admin" and current_user.capitulo_id != capitulo.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Você só pode editar o capítulo ao qual pertence",
        )

    for field, value in payload.model_dump().items():
        setattr(capitulo, field, value)
    db.commit()
    db.refresh(capitulo)
    return capitulo


@router.patch("/chapters/{capitulo_id}/logo", response_model=CapituloOut)
def update_chapter_logo(
    capitulo_id: UUID,
    payload: CapituloLogoUpdate,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_mestre_ou_admin),
):
    """Troca a logo do capítulo. Mesma regra de acesso do restante da
    edição do capítulo: admin de qualquer capítulo, ou Mestre Conselheiro
    do próprio."""
    capitulo = db.get(Capitulo, capitulo_id)
    if capitulo is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Capítulo não encontrado")
    if current_user.perfil_acesso != "admin" and current_user.capitulo_id != capitulo.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Você só pode editar o capítulo ao qual pertence",
        )

    capitulo.logo_url = payload.logo_url
    db.commit()
    db.refresh(capitulo)
    return capitulo


@router.get("/dues", response_model=list[MensalidadeOut])
def get_dues(
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    return (
        db.query(Mensalidade)
        .filter(Mensalidade.usuario_id == current_user.id)
        .order_by(Mensalidade.mes_referencia.desc())
        .all()
    )


@router.get("/announcements", response_model=list[AvisoOut])
def get_announcements(
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    return db.query(Aviso).order_by(Aviso.data_publicacao.desc()).all()
