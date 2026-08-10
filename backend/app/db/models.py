from sqlalchemy import Column, String, Integer, Text, Boolean, ForeignKey, DateTime, Date, Time, Float, Table
from sqlalchemy.orm import declarative_base, relationship
from sqlalchemy.dialects.postgresql import UUID
import uuid
from datetime import datetime

Base = declarative_base()

# Vínculo mãe/responsável -> filho(s) DeMolay, para a conta de responsável
# conseguir ver/pagar mensalidades em nome de quem ela representa. Tabela de
# associação simples (N-para-N: um responsável pode ter vários filhos no
# capítulo; em tese um filho também poderia ter mais de um responsável).
responsaveis_dependentes = Table(
    "responsaveis_dependentes",
    Base.metadata,
    Column("responsavel_id", UUID(as_uuid=True), ForeignKey("usuarios.id"), primary_key=True),
    Column("dependente_id", UUID(as_uuid=True), ForeignKey("usuarios.id"), primary_key=True),
)


class Capitulo(Base):
    __tablename__ = "capitulos"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    nome = Column(String, nullable=False)
    numero = Column(Integer, nullable=False, unique=True)
    cep = Column(String, nullable=True)
    cidade = Column(String, nullable=False)
    estado = Column(String, nullable=False)
    historia = Column(Text, nullable=True)
    contatos = Column(Text, nullable=True)
    logo_url = Column(String, nullable=True)
    criado_em = Column(DateTime, default=datetime.utcnow)

    usuarios = relationship("Usuario", back_populates="capitulo")
    eventos = relationship("Evento", back_populates="capitulo")

class Usuario(Base):
    __tablename__ = "usuarios"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    capitulo_id = Column(UUID(as_uuid=True), ForeignKey("capitulos.id"), nullable=True)
    nome = Column(String, nullable=False)
    email = Column(String, nullable=False, unique=True, index=True)
    nickname = Column(String, nullable=True, unique=True, index=True)
    senha_hash = Column(String, nullable=False)
    cep = Column(String, nullable=True)
    cidade = Column(String, nullable=True)
    estado = Column(String, nullable=True)
    cargo = Column(String, nullable=True)
    foto_url = Column(String, nullable=True)
    perfil_acesso = Column(String, default="membro") # admin, mestre_conselheiro, membro, visitante
    cid_demolay = Column(String, nullable=True)
    telefone = Column(String, nullable=True)
    profissao = Column(String, nullable=True)
    # Grau iniciático dentro da Ordem — distinto de `perfil_acesso` (que é
    # sobre permissões no app). "iniciatico" = fez o Grau Iniciático mas
    # ainda não o Grau DeMolay; "demolay" = já é DeMolay pleno. Usado para
    # restringir conteúdo reservado (ex.: aba Estudos) a quem já é DeMolay.
    nivel = Column(String, default="iniciatico")
    # "membro" = o próprio Demolay; "responsavel" = conta de mãe/pai/
    # responsável, cadastrada só para acompanhar/pagar o financeiro de um
    # ou mais filhos vinculados (ver `dependentes` abaixo) — não é ela
    # mesma uma Demolay, então o app libera só Financeiro + Rolê para ela.
    tipo_conta = Column(String, default="membro")
    status = Column(String, default="Ativo")
    criado_em = Column(DateTime, default=datetime.utcnow)

    capitulo = relationship("Capitulo", back_populates="usuarios")
    presencas = relationship("Presenca", back_populates="usuario")
    mensalidades = relationship("Mensalidade", back_populates="usuario")
    posts = relationship("SocialPost", back_populates="autor")
    dependentes = relationship(
        "Usuario",
        secondary=responsaveis_dependentes,
        primaryjoin=id == responsaveis_dependentes.c.responsavel_id,
        secondaryjoin=id == responsaveis_dependentes.c.dependente_id,
        backref="responsaveis",
    )

class Evento(Base):
    __tablename__ = "eventos"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    capitulo_id = Column(UUID(as_uuid=True), ForeignKey("capitulos.id"))
    organizador_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"))
    titulo = Column(String, nullable=False)
    descricao = Column(Text, nullable=False)
    data = Column(Date, nullable=False)
    hora = Column(Time, nullable=False)
    local = Column(String, nullable=False)
    cep = Column(String, nullable=True)
    cidade = Column(String, nullable=True)
    estado = Column(String, nullable=True)
    limite_participantes = Column(Integer, nullable=True)
    tipo = Column(String, nullable=False) # reuniao_ordinaria, magna, etc.
    ata = Column(Text, nullable=True)
    criado_em = Column(DateTime, default=datetime.utcnow)

    status = Column(String, default="pendente")  # pendente, aprovado, rejeitado
    aprovado_por_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"), nullable=True)
    aprovado_em = Column(DateTime, nullable=True)
    motivo_rejeicao = Column(Text, nullable=True)

    # Status do ciclo de vida da reunião em si (distinto do `status` acima,
    # que é sobre aprovação do Mestre Conselheiro). Uma vez "finalizada",
    # não pode mais mudar de status.
    status_reuniao = Column(String, default="agendada")  # agendada, cancelada, finalizada
    # Preenchido no momento exato em que a reunião é marcada como
    # finalizada — usado como "horário fim" na ata exportada em PDF.
    finalizada_em = Column(DateTime, nullable=True)

    capitulo = relationship("Capitulo", back_populates="eventos")
    organizador = relationship("Usuario", foreign_keys=[organizador_id])
    aprovado_por = relationship("Usuario", foreign_keys=[aprovado_por_id])
    presencas = relationship("Presenca", back_populates="evento")

class Presenca(Base):
    __tablename__ = "presencas"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    evento_id = Column(UUID(as_uuid=True), ForeignKey("eventos.id"))
    usuario_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"))
    status = Column(String, nullable=False) # Presente, Falta Justificada, Falta Não Justificada
    
    evento = relationship("Evento", back_populates="presencas")
    usuario = relationship("Usuario", back_populates="presencas")

class Mensalidade(Base):
    __tablename__ = "mensalidades"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    usuario_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"))
    mes_referencia = Column(String, nullable=False) # "MM/YYYY"
    valor = Column(Float, nullable=False)
    status = Column(String, default="Pendente") # Pendente, Pago
    data_pagamento = Column(DateTime, nullable=True)
    
    usuario = relationship("Usuario", back_populates="mensalidades")

class Aviso(Base):
    __tablename__ = "avisos"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    titulo = Column(String, nullable=False)
    conteudo = Column(Text, nullable=False)
    autor_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"))
    data_publicacao = Column(DateTime, default=datetime.utcnow)
    
    autor = relationship("Usuario")

class SocialPost(Base):
    __tablename__ = "social_posts"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    usuario_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"))
    evento_id = Column(UUID(as_uuid=True), ForeignKey("eventos.id"), nullable=True)
    conteudo = Column(Text, nullable=False)
    imagem_url = Column(String, nullable=True)
    data_publicacao = Column(DateTime, default=datetime.utcnow)

    autor = relationship("Usuario", back_populates="posts")
    evento = relationship("Evento")
    curtidas = relationship(
        "PostLike", back_populates="post", cascade="all, delete-orphan"
    )
    comentarios = relationship(
        "Comentario",
        back_populates="post",
        cascade="all, delete-orphan",
        order_by="Comentario.criado_em",
    )


class PostLike(Base):
    __tablename__ = "post_likes"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    post_id = Column(UUID(as_uuid=True), ForeignKey("social_posts.id"))
    usuario_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"))
    criado_em = Column(DateTime, default=datetime.utcnow)

    post = relationship("SocialPost", back_populates="curtidas")
    usuario = relationship("Usuario")


class Comentario(Base):
    __tablename__ = "comentarios"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    post_id = Column(UUID(as_uuid=True), ForeignKey("social_posts.id"))
    usuario_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"))
    conteudo = Column(Text, nullable=False)
    criado_em = Column(DateTime, default=datetime.utcnow)

    post = relationship("SocialPost", back_populates="comentarios")
    autor = relationship("Usuario")


class Notificacao(Base):
    __tablename__ = "notificacoes"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    usuario_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"))
    evento_id = Column(UUID(as_uuid=True), ForeignKey("eventos.id"), nullable=True)
    tipo = Column(String, nullable=False)  # confirmar_presenca, aviso, etc.
    mensagem = Column(Text, nullable=False)
    lida = Column(Boolean, default=False)
    criado_em = Column(DateTime, default=datetime.utcnow)

    usuario = relationship("Usuario")
    evento = relationship("Evento")


class AtaReuniao(Base):
    """Assistente Inteligente de Atas: guarda o áudio de uma reunião
    (evento), a transcrição gerada pelo Faster-Whisper e os artefatos
    gerados pela API da Groq. Fica vinculada 1-para-1 a um evento."""

    __tablename__ = "atas_reuniao"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    evento_id = Column(UUID(as_uuid=True), ForeignKey("eventos.id"), unique=True)
    capitulo_id = Column(UUID(as_uuid=True), ForeignKey("capitulos.id"))
    criado_por_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"))
    # Quem de fato clicou em "iniciar gravação" desta vez — pode ser
    # diferente do organizador do evento (ex.: Mestre Conselheiro ou admin
    # gravando no lugar dele). Atualizado a cada novo envio de áudio.
    iniciado_por_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"), nullable=True)

    audio_url = Column(String, nullable=True)
    # pendente (áudio enviado, ainda não processado) | processando |
    # concluido | erro
    status = Column(String, default="pendente")
    erro_msg = Column(Text, nullable=True)

    # Artefatos: a transcrição bruta e os 6 documentos gerados pela IA.
    # Todos são texto editável (markdown/bullets), permitindo revisão manual.
    transcricao = Column(Text, nullable=True)
    ata = Column(Text, nullable=True)
    resumo_executivo = Column(Text, nullable=True)
    decisoes = Column(Text, nullable=True)
    pendencias = Column(Text, nullable=True)
    tarefas = Column(Text, nullable=True)  # tarefas com responsáveis
    proximos_eventos = Column(Text, nullable=True)

    aprovada = Column(Boolean, default=False)
    aprovada_por_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"), nullable=True)
    aprovada_em = Column(DateTime, nullable=True)

    criado_em = Column(DateTime, default=datetime.utcnow)
    atualizado_em = Column(DateTime, default=datetime.utcnow)

    evento = relationship("Evento")
    capitulo = relationship("Capitulo")
    criado_por = relationship("Usuario", foreign_keys=[criado_por_id])
    iniciado_por = relationship("Usuario", foreign_keys=[iniciado_por_id])
    aprovada_por = relationship("Usuario", foreign_keys=[aprovada_por_id])


class LancamentoFinanceiro(Base):
    __tablename__ = "lancamentos_financeiros"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    capitulo_id = Column(UUID(as_uuid=True), ForeignKey("capitulos.id"))
    evento_id = Column(UUID(as_uuid=True), ForeignKey("eventos.id"), nullable=True)
    usuario_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"), nullable=True)
    criado_por_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"))
    tipo = Column(String, nullable=False)  # receita, despesa
    categoria = Column(String, nullable=False)
    descricao = Column(Text, nullable=False)
    valor = Column(Float, nullable=False)
    status = Column(String, default="pendente")  # pendente, aguardando_aprovacao, pago, recebido
    data_vencimento = Column(Date, nullable=False)
    data_pagamento = Column(DateTime, nullable=True)
    comprovante_url = Column(String, nullable=True)
    # Preenchido quando o Mestre/Admin reprova o comprovante anexado pelo
    # Demolay — o lançamento volta para "pendente" para um novo envio.
    motivo_rejeicao = Column(Text, nullable=True)
    aprovado_por_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"), nullable=True)
    criado_em = Column(DateTime, default=datetime.utcnow)

    # Quando a receita é gerada como um plano de mensalidades (várias
    # parcelas de uma vez), todas as parcelas compartilham o mesmo
    # `parcela_grupo_id`; `parcela_numero`/`parcela_total` guardam a posição
    # de cada uma (ex.: "3/12") só para exibição.
    parcela_grupo_id = Column(UUID(as_uuid=True), nullable=True)
    parcela_numero = Column(Integer, nullable=True)
    parcela_total = Column(Integer, nullable=True)

    capitulo = relationship("Capitulo")
    evento = relationship("Evento")
    usuario = relationship("Usuario", foreign_keys=[usuario_id])
    criado_por = relationship("Usuario", foreign_keys=[criado_por_id])
    aprovado_por = relationship("Usuario", foreign_keys=[aprovado_por_id])


class ServicoProfissional(Base):
    """Aba Network: serviços que um Demolay oferece (ex.: Engenharia
    Civil, Arquitetura, Odontologia) para outros membros da rede — visível
    a todos os capítulos, não só ao próprio."""

    __tablename__ = "servicos_profissionais"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    usuario_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"), nullable=False)
    categoria = Column(String, nullable=False)
    titulo = Column(String, nullable=False)
    descricao = Column(Text, nullable=False)
    contato = Column(String, nullable=False)
    ativo = Column(Boolean, default=True)
    criado_em = Column(DateTime, default=datetime.utcnow)

    usuario = relationship("Usuario")


class MaterialEstudo(Base):
    """Aba Estudos: conteúdo educativo sobre a Ordem DeMolay (Preceitos
    Cardeais, graus, história, liderança) publicado pelo Mestre
    Conselheiro/admin para os membros lerem — igual a um mural de
    referência, não um fórum aberto a qualquer membro editar."""

    __tablename__ = "materiais_estudo"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    categoria = Column(String, nullable=False)
    titulo = Column(String, nullable=False)
    conteudo = Column(Text, nullable=False)
    # Anexo opcional (PDF ou imagem) para compartilhar material de apoio
    # além do texto — ex.: uma apostila em PDF.
    arquivo_url = Column(String, nullable=True)
    arquivo_nome = Column(String, nullable=True)
    autor_id = Column(UUID(as_uuid=True), ForeignKey("usuarios.id"), nullable=False)
    criado_em = Column(DateTime, default=datetime.utcnow)
    atualizado_em = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

    autor = relationship("Usuario")
