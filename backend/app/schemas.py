from datetime import date, datetime, time
from uuid import UUID

from pydantic import BaseModel, ConfigDict, EmailStr


class LoginRequest(BaseModel):
    # Aceita e-mail OU apelido (nickname) no mesmo campo — por isso não é
    # tipado como EmailStr, já que um apelido não segue formato de e-mail.
    login: str
    senha: str


class Token(BaseModel):
    access_token: str
    token_type: str = "bearer"
    usuario: "UsuarioOut"


class CapituloOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    nome: str
    numero: int
    cep: str | None = None
    cidade: str
    estado: str
    historia: str | None = None
    contatos: str | None = None
    logo_url: str | None = None


class CapituloIn(BaseModel):
    nome: str
    numero: int
    cep: str | None = None
    cidade: str
    estado: str
    historia: str | None = None
    contatos: str | None = None


class CapituloLogoUpdate(BaseModel):
    logo_url: str


class DependenteOut(BaseModel):
    """Versão enxuta de um filho vinculado a uma conta de responsável —
    só o essencial para exibir a lista, sem repetir todos os dados."""

    model_config = ConfigDict(from_attributes=True)

    id: UUID
    nome: str
    foto_url: str | None = None


class UsuarioOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    nome: str
    email: str
    nickname: str | None = None
    cep: str | None = None
    cidade: str | None = None
    estado: str | None = None
    cargo: str | None = None
    foto_url: str | None = None
    perfil_acesso: str
    cid_demolay: str | None = None
    telefone: str | None = None
    profissao: str | None = None
    # Grau iniciático (distinto de perfil_acesso, que é sobre permissões).
    nivel: str = "iniciatico"
    # "membro" = o próprio Demolay; "responsavel" = conta de mãe/pai/
    # responsável (ver `dependentes` abaixo). Controla quais abas o app
    # libera para esta conta.
    tipo_conta: str = "membro"
    dependentes: list[DependenteOut] = []
    status: str
    capitulo_id: UUID | None = None


PERFIS_VALIDOS = ("admin", "mestre_conselheiro", "membro", "visitante")
NIVEIS_VALIDOS = ("iniciatico", "demolay")
TIPOS_CONTA_VALIDOS = ("membro", "responsavel")


class UsuarioIn(BaseModel):
    nome: str
    email: EmailStr
    nickname: str | None = None
    senha: str
    perfil_acesso: str  # admin | mestre_conselheiro | membro | visitante
    capitulo_id: UUID | None = None
    cargo: str | None = None
    cep: str | None = None
    cidade: str | None = None
    estado: str | None = None
    cid_demolay: str | None = None
    telefone: str | None = None
    profissao: str | None = None
    nivel: str | None = None  # iniciatico | demolay — default do modelo se omitido
    tipo_conta: str | None = None  # membro | responsavel — default do modelo se omitido
    dependentes_ids: list[UUID] | None = None  # só relevante se tipo_conta == "responsavel"
    foto_url: str | None = None


class UsuarioPhotoUpdate(BaseModel):
    foto_url: str


class UsuarioUpdate(BaseModel):
    """Todos os campos são opcionais: só os enviados são alterados."""

    nome: str | None = None
    email: EmailStr | None = None
    nickname: str | None = None
    nova_senha: str | None = None
    perfil_acesso: str | None = None
    capitulo_id: UUID | None = None
    cargo: str | None = None
    cep: str | None = None
    cidade: str | None = None
    estado: str | None = None
    cid_demolay: str | None = None
    telefone: str | None = None
    profissao: str | None = None
    nivel: str | None = None
    tipo_conta: str | None = None
    dependentes_ids: list[UUID] | None = None
    foto_url: str | None = None
    status: str | None = None


class EventoOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    titulo: str
    descricao: str
    data: date
    hora: time
    local: str
    cep: str | None = None
    cidade: str | None = None
    estado: str | None = None
    limite_participantes: int | None = None
    tipo: str
    organizador_id: UUID
    organizador: UsuarioOut
    status: str
    aprovado_por_id: UUID | None = None
    aprovado_por: UsuarioOut | None = None
    aprovado_em: datetime | None = None
    motivo_rejeicao: str | None = None
    ata: str | None = None
    # Status do ciclo de vida da reunião (agendada/cancelada/finalizada),
    # distinto do `status` acima (que é sobre aprovação).
    status_reuniao: str = "agendada"
    finalizada_em: datetime | None = None
    # Presença do próprio usuário logado neste evento (RSVP), não persistida
    # no modelo — calculada na hora de montar a resposta.
    minha_presenca: str | None = None


STATUS_REUNIAO_VALIDOS = ("agendada", "cancelada", "finalizada")


class StatusReuniaoIn(BaseModel):
    status_reuniao: str  # agendada | cancelada | finalizada


class EventoIn(BaseModel):
    titulo: str
    descricao: str
    data: date
    hora: time
    local: str
    cep: str | None = None
    cidade: str | None = None
    estado: str | None = None
    limite_participantes: int | None = None
    tipo: str = "reuniao_ordinaria"
    organizador_id: UUID


class EventoUpdate(BaseModel):
    """Todos os campos são opcionais: só os enviados são alterados."""

    titulo: str | None = None
    descricao: str | None = None
    data: date | None = None
    hora: time | None = None
    local: str | None = None
    cep: str | None = None
    cidade: str | None = None
    estado: str | None = None
    limite_participantes: int | None = None
    tipo: str | None = None
    organizador_id: UUID | None = None
    ata: str | None = None


class EventoRejectIn(BaseModel):
    motivo: str | None = None


STATUS_PRESENCA_VALIDOS = ("Presente", "Falta Justificada", "Falta Não Justificada")


class PresencaOut(BaseModel):
    usuario: UsuarioOut
    status: str | None = None  # None = ainda não registrado


class PresencaUpdate(BaseModel):
    status: str  # Presente | Falta Justificada | Falta Não Justificada


class NotificacaoOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    evento_id: UUID | None = None
    evento: EventoOut | None = None
    tipo: str
    mensagem: str
    lida: bool
    criado_em: datetime


class MensalidadeOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    usuario_id: UUID
    mes_referencia: str
    valor: float
    status: str
    data_pagamento: datetime | None = None


class AvisoOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    titulo: str
    conteudo: str
    autor_id: UUID
    data_publicacao: datetime


class ComentarioOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    post_id: UUID
    conteudo: str
    criado_em: datetime
    autor: UsuarioOut


class ComentarioIn(BaseModel):
    conteudo: str


class SocialPostIn(BaseModel):
    conteudo: str
    imagem_url: str | None = None
    evento_id: UUID | None = None


class SocialPostUpdate(BaseModel):
    """Todos os campos são opcionais: só os enviados são alterados."""

    conteudo: str | None = None
    imagem_url: str | None = None


class SocialPostOut(BaseModel):
    id: UUID
    usuario_id: UUID
    evento_id: UUID | None = None
    conteudo: str
    imagem_url: str | None = None
    data_publicacao: datetime
    autor: UsuarioOut
    curtidas_count: int
    curtido_por_mim: bool
    comentarios_count: int


class LikeToggleOut(BaseModel):
    curtidas_count: int
    curtido_por_mim: bool


class LancamentoFinanceiroOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    capitulo_id: UUID
    evento_id: UUID | None = None
    usuario_id: UUID | None = None
    usuario: UsuarioOut | None = None
    criado_por_id: UUID
    tipo: str
    categoria: str
    descricao: str
    valor: float
    status: str
    data_vencimento: date
    data_pagamento: datetime | None = None
    comprovante_url: str | None = None
    motivo_rejeicao: str | None = None
    aprovado_por_id: UUID | None = None
    aprovado_por: UsuarioOut | None = None
    criado_em: datetime
    parcela_grupo_id: UUID | None = None
    parcela_numero: int | None = None
    parcela_total: int | None = None


# Categoria que, quando é uma receita, exige vínculo com um usuário
# cadastrado (a mensalidade é sempre de alguém específico).
CATEGORIA_MENSALIDADE = "Mensalidades"


class LancamentoFinanceiroIn(BaseModel):
    tipo: str  # receita | despesa
    categoria: str
    descricao: str
    valor: float
    data_vencimento: date
    evento_id: UUID | None = None
    usuario_id: UUID | None = None
    comprovante_url: str | None = None


class LancamentoFinanceiroUpdate(BaseModel):
    status: str  # pago | recebido | pendente


class ReprovarComprovanteIn(BaseModel):
    motivo: str | None = None


class ParcelasMensalidadeIn(BaseModel):
    usuario_id: UUID
    descricao: str
    valor: float
    quantidade_parcelas: int
    mes_inicio: date  # vencimento da 1ª parcela; as seguintes somam 1 mês
    categoria: str = CATEGORIA_MENSALIDADE
    evento_id: UUID | None = None


class FinanceSummaryOut(BaseModel):
    total_receitas: float
    total_despesas: float
    saldo: float
    total_a_pagar: float
    total_a_receber: float


class CategoriaSummaryOut(BaseModel):
    tipo: str
    categoria: str
    total: float


class FinanceDashboardOut(BaseModel):
    total_receitas: float
    total_despesas: float
    saldo: float
    total_a_pagar: float
    total_a_receber: float
    por_categoria: list[CategoriaSummaryOut]


class ConviteOut(BaseModel):
    token: str
    capitulo_id: UUID
    capitulo_nome: str


class ConviteInfoOut(BaseModel):
    capitulo_id: UUID
    capitulo_nome: str


class CapituloPublicOut(BaseModel):
    """Versão enxuta de CapituloOut usada no seletor de capítulo do
    cadastro externo (endpoint público, sem autenticação)."""

    model_config = ConfigDict(from_attributes=True)

    id: UUID
    nome: str
    numero: int


class ConviteRegisterIn(BaseModel):
    nome: str
    email: EmailStr
    nickname: str | None = None
    senha: str
    cep: str | None = None
    cidade: str | None = None
    estado: str | None = None
    # Permite trocar o capítulo sugerido pelo convite por outro qualquer,
    # já que a tela de cadastro externo agora mostra um seletor.
    capitulo_id: UUID | None = None
    # "membro" = a pessoa é o próprio Demolay; "responsavel" = é mãe/pai/
    # responsável se cadastrando só para acompanhar o financeiro de um
    # filho já cadastrado (precisa de `dependentes_ids` não vazio nesse caso).
    tipo_conta: str = "membro"
    dependentes_ids: list[UUID] = []


class MembroConviteOut(BaseModel):
    """Versão bem enxuta de um membro do capítulo, usada no seletor
    'vincular ao meu filho' da tela pública de cadastro (endpoint sem
    autenticação — por isso não expõe e-mail nem outros dados sensíveis)."""

    id: UUID
    nome: str
    cid_demolay: str | None = None


class AtaReuniaoOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    evento_id: UUID
    capitulo_id: UUID
    audio_url: str | None = None
    status: str  # pendente | processando | concluido | erro
    erro_msg: str | None = None
    iniciado_por_id: UUID | None = None
    iniciado_por: UsuarioOut | None = None
    transcricao: str | None = None
    ata: str | None = None
    resumo_executivo: str | None = None
    decisoes: str | None = None
    pendencias: str | None = None
    tarefas: str | None = None
    proximos_eventos: str | None = None
    aprovada: bool
    aprovada_por_id: UUID | None = None
    aprovada_por: UsuarioOut | None = None
    aprovada_em: datetime | None = None
    criado_em: datetime
    atualizado_em: datetime
    # Dados do evento, para exibir na busca sem uma chamada extra.
    evento_titulo: str | None = None
    evento_data: date | None = None


class AtaReuniaoUpdate(BaseModel):
    """Edição manual dos artefatos gerados pela IA. Todos opcionais."""

    ata: str | None = None
    resumo_executivo: str | None = None
    decisoes: str | None = None
    pendencias: str | None = None
    tarefas: str | None = None
    proximos_eventos: str | None = None
    transcricao: str | None = None


CATEGORIAS_SERVICO = (
    "Advocacia",
    "Arquitetura",
    "Contabilidade",
    "Design",
    "Educação/Aulas particulares",
    "Elétrica",
    "Encanamento/Hidráulica",
    "Engenharia Civil",
    "Estética/Beleza",
    "Fotografia",
    "Marketing/Publicidade",
    "Mecânica automotiva",
    "Medicina",
    "Odontologia",
    "Pintura/Reformas",
    "Programação/TI",
    "Saúde/Terapias",
    "Outros",
)


class ServicoOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    usuario_id: UUID
    usuario: UsuarioOut
    categoria: str
    titulo: str
    descricao: str
    contato: str
    ativo: bool
    criado_em: datetime
    # Calculados na resposta (não persistidos no modelo), para dar contexto
    # de qual capítulo o Demolay pertence sem uma chamada extra no cliente.
    capitulo_nome: str | None = None
    capitulo_logo_url: str | None = None


class ServicoIn(BaseModel):
    categoria: str
    titulo: str
    descricao: str
    contato: str


class ServicoUpdate(BaseModel):
    """Todos os campos são opcionais: só os enviados são alterados."""

    categoria: str | None = None
    titulo: str | None = None
    descricao: str | None = None
    contato: str | None = None
    ativo: bool | None = None


class MembroRedeOut(BaseModel):
    """Resultado da busca de Demolays em toda a rede (todos os
    capítulos) — mais enxuto que UsuarioOut, sem dados administrativos
    (perfil_acesso, status)."""

    id: UUID
    nome: str
    nickname: str | None = None
    email: str
    foto_url: str | None = None
    cargo: str | None = None
    cid_demolay: str | None = None
    cidade: str | None = None
    estado: str | None = None
    telefone: str | None = None
    profissao: str | None = None
    capitulo_nome: str | None = None
    capitulo_numero: int | None = None


CATEGORIAS_ESTUDO = (
    "Preceitos Cardeais",
    "Graus e Cerimônias",
    "História do DeMolay",
    "Liderança e Oratória",
    "Cidadania e Patriotismo",
    "Outros",
)


class EstudoOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    categoria: str
    titulo: str
    conteudo: str
    arquivo_url: str | None = None
    arquivo_nome: str | None = None
    autor_id: UUID
    autor: UsuarioOut
    criado_em: datetime
    atualizado_em: datetime


class EstudoIn(BaseModel):
    categoria: str
    titulo: str
    conteudo: str
    arquivo_url: str | None = None
    arquivo_nome: str | None = None


class EstudoUpdate(BaseModel):
    """Todos os campos são opcionais: só os enviados são alterados."""

    categoria: str | None = None
    titulo: str | None = None
    conteudo: str | None = None
    arquivo_url: str | None = None
    arquivo_nome: str | None = None


Token.model_rebuild()
