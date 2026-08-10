from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.api_deps import require_admin
from app.core.security import create_invite_token, decode_invite_token, hash_password
from app.db.models import Capitulo, Notificacao, Usuario
from app.db.session import get_db
from app.schemas import (
    TIPOS_CONTA_VALIDOS,
    CapituloPublicOut,
    ConviteInfoOut,
    ConviteOut,
    ConviteRegisterIn,
    MembroConviteOut,
    UsuarioOut,
)

router = APIRouter()


@router.get("/capitulos", response_model=list[CapituloPublicOut])
def list_public_chapters(db: Session = Depends(get_db)):
    """Endpoint público: lista os capítulos para o seletor da tela de
    cadastro externo, permitindo trocar o capítulo sugerido pelo convite."""
    return db.query(Capitulo).order_by(Capitulo.nome).all()


@router.post("", response_model=ConviteOut)
def create_invite(
    capitulo_id: UUID | None = None,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_admin),
):
    """Gera um link de convite para o capítulo ativo do admin (ou para o
    capítulo escolhido, no caso do admin sem capítulo fixo). Qualquer
    pessoa com o link pode se cadastrar; o cadastro entra como "Pendente"
    até um administrador aprovar."""
    resolved_capitulo_id = capitulo_id if current_user.perfil_acesso == "admin" and capitulo_id else current_user.capitulo_id
    if resolved_capitulo_id is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Selecione um capítulo para gerar o convite",
        )

    capitulo = db.get(Capitulo, resolved_capitulo_id)
    if capitulo is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Capítulo não encontrado")

    token = create_invite_token(str(capitulo.id))
    return ConviteOut(token=token, capitulo_id=capitulo.id, capitulo_nome=capitulo.nome)


@router.get("/{token}", response_model=ConviteInfoOut)
def get_invite_info(token: str, db: Session = Depends(get_db)):
    """Endpoint público: usado pela tela de cadastro para confirmar que o
    link é válido e mostrar qual capítulo a pessoa está entrando."""
    capitulo_id = decode_invite_token(token)
    if capitulo_id is None:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Convite inválido ou expirado")

    capitulo = db.get(Capitulo, UUID(capitulo_id))
    if capitulo is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Capítulo não encontrado")
    return ConviteInfoOut(capitulo_id=capitulo.id, capitulo_nome=capitulo.nome)


@router.get("/{token}/membros", response_model=list[MembroConviteOut])
def list_invite_chapter_members(token: str, capitulo_id: UUID, db: Session = Depends(get_db)):
    """Endpoint público: lista os Demolays ativos do capítulo escolhido no
    formulário de cadastro, para o seletor "vincular ao meu filho" de quem
    está se cadastrando como mãe/pai/responsável. `token` só confirma que
    veio de um convite válido; `capitulo_id` é o capítulo já escolhido no
    formulário (pode ser diferente do sugerido pelo link)."""
    if decode_invite_token(token) is None:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Convite inválido ou expirado")

    return (
        db.query(Usuario)
        .filter(
            Usuario.capitulo_id == capitulo_id,
            Usuario.tipo_conta == "membro",
            Usuario.status == "Ativo",
        )
        .order_by(Usuario.nome)
        .all()
    )


def _notificar_admins_cadastro_pendente(db: Session, usuario: Usuario, capitulo: Capitulo) -> None:
    """Avisa os administradores (do capítulo escolhido, mais os admins sem
    capítulo fixo, que supervisionam todos) que há um cadastro novo
    aguardando aprovação."""
    admins = (
        db.query(Usuario)
        .filter(
            Usuario.perfil_acesso == "admin",
            (Usuario.capitulo_id == capitulo.id) | (Usuario.capitulo_id.is_(None)),
        )
        .all()
    )
    if not admins:
        return

    mensagem = f'Novo cadastro pendente de aprovação: "{usuario.nome}" ({capitulo.nome})'
    db.add_all(
        [
            Notificacao(usuario_id=admin.id, tipo="cadastro_pendente", mensagem=mensagem)
            for admin in admins
        ]
    )
    db.commit()


@router.post("/{token}/register", response_model=UsuarioOut, status_code=status.HTTP_201_CREATED)
def register_via_invite(token: str, payload: ConviteRegisterIn, db: Session = Depends(get_db)):
    """Cadastro público via link de convite. O usuário nasce com
    status "Pendente" — só passa a poder logar depois que um administrador
    aprovar (ver PATCH /users/{id}). O capítulo sugerido pelo convite pode
    ser trocado por qualquer outro através de `payload.capitulo_id`."""
    token_capitulo_id = decode_invite_token(token)
    if token_capitulo_id is None:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Convite inválido ou expirado")

    capitulo_id = payload.capitulo_id or UUID(token_capitulo_id)
    capitulo = db.get(Capitulo, capitulo_id)
    if capitulo is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Capítulo não encontrado")

    if payload.tipo_conta not in TIPOS_CONTA_VALIDOS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"tipo_conta deve ser um de: {', '.join(TIPOS_CONTA_VALIDOS)}",
        )

    dependentes: list[Usuario] = []
    if payload.tipo_conta == "responsavel":
        if not payload.dependentes_ids:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Selecione ao menos um Demolay para vincular como responsável",
            )
        dependentes = (
            db.query(Usuario)
            .filter(Usuario.id.in_(payload.dependentes_ids), Usuario.capitulo_id == capitulo.id)
            .all()
        )
        if len(dependentes) != len(set(payload.dependentes_ids)):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Um ou mais Demolays selecionados são inválidos para este capítulo",
            )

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

    usuario = Usuario(
        nome=payload.nome,
        email=email,
        nickname=nickname,
        senha_hash=hash_password(payload.senha),
        perfil_acesso="membro",
        capitulo_id=capitulo.id,
        cep=payload.cep,
        cidade=payload.cidade,
        estado=payload.estado,
        status="Pendente",
        tipo_conta=payload.tipo_conta,
        dependentes=dependentes,
        # `nivel` não é definido aqui de propósito: cai no default do
        # modelo ("iniciatico") — quem se cadastra pelo convite ainda não
        # fez o Grau DeMolay; o admin/Mestre promove depois em Editar Usuário.
    )
    db.add(usuario)
    db.commit()
    db.refresh(usuario)

    _notificar_admins_cadastro_pendente(db, usuario, capitulo)
    return usuario
