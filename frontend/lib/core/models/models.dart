/// Mapeia o valor bruto de `perfil_acesso` retornado pela API para um rótulo
/// legível em português, usado sempre que precisamos exibir o tipo de conta.
String tipoContaLabel(String perfilAcesso) {
  switch (perfilAcesso) {
    case 'admin':
      return 'Administrador';
    case 'mestre_conselheiro':
      return 'Mestre Conselheiro';
    case 'membro':
      return 'Membro';
    case 'visitante':
      return 'Visitante';
    default:
      return perfilAcesso;
  }
}

/// Mapeia o valor bruto de `nivel` (grau iniciático) para um rótulo
/// legível em português.
String nivelLabel(String nivel) {
  switch (nivel) {
    case 'demolay':
      return 'DeMolay';
    case 'iniciatico':
      return 'Iniciático';
    default:
      return nivel;
  }
}

/// Versão enxuta de um filho vinculado a uma conta de responsável.
class Dependente {
  final String id;
  final String nome;
  final String? fotoUrl;

  Dependente({required this.id, required this.nome, this.fotoUrl});

  factory Dependente.fromJson(Map<String, dynamic> json) {
    return Dependente(
      id: json['id'] as String,
      nome: json['nome'] as String,
      fotoUrl: json['foto_url'] as String?,
    );
  }
}

class Usuario {
  final String id;
  final String nome;
  final String email;
  final String? nickname;
  final String? cep;
  final String? cidade;
  final String? estado;
  final String? cargo;
  final String? fotoUrl;
  final String perfilAcesso;
  final String? cidDemolay;
  final String? telefone;
  final String? profissao;
  // Grau iniciático — distinto de perfilAcesso (que é sobre permissões no
  // app). 'iniciatico' | 'demolay'.
  final String nivel;
  // 'membro' = o próprio Demolay; 'responsavel' = conta de mãe/pai/
  // responsável, cadastrada só para acompanhar/pagar o financeiro de um
  // ou mais filhos vinculados (ver `dependentes`) — não é ela mesma uma
  // Demolay, então o app libera só Financeiro + Rolê para ela.
  final String tipoConta;
  final List<Dependente> dependentes;
  final String status;
  final String? capituloId;

  Usuario({
    required this.id,
    required this.nome,
    required this.email,
    this.nickname,
    this.cep,
    this.cidade,
    this.estado,
    this.cargo,
    this.fotoUrl,
    required this.perfilAcesso,
    this.cidDemolay,
    this.telefone,
    this.profissao,
    this.nivel = 'iniciatico',
    this.tipoConta = 'membro',
    this.dependentes = const [],
    required this.status,
    this.capituloId,
  });

  String get tipoContaDescricao => tipoContaLabel(perfilAcesso);
  bool get isDemolay => nivel == 'demolay';
  bool get isResponsavel => tipoConta == 'responsavel';

  factory Usuario.fromJson(Map<String, dynamic> json) {
    return Usuario(
      id: json['id'] as String,
      nome: json['nome'] as String,
      email: json['email'] as String,
      nickname: json['nickname'] as String?,
      cep: json['cep'] as String?,
      cidade: json['cidade'] as String?,
      estado: json['estado'] as String?,
      cargo: json['cargo'] as String?,
      fotoUrl: json['foto_url'] as String?,
      perfilAcesso: json['perfil_acesso'] as String,
      cidDemolay: json['cid_demolay'] as String?,
      telefone: json['telefone'] as String?,
      profissao: json['profissao'] as String?,
      nivel: json['nivel'] as String? ?? 'iniciatico',
      tipoConta: json['tipo_conta'] as String? ?? 'membro',
      dependentes: (json['dependentes'] as List<dynamic>? ?? [])
          .map((e) => Dependente.fromJson(e as Map<String, dynamic>))
          .toList(),
      status: json['status'] as String,
      capituloId: json['capitulo_id'] as String?,
    );
  }
}

class Capitulo {
  final String id;
  final String nome;
  final int numero;
  final String? cep;
  final String cidade;
  final String estado;
  final String? historia;
  final String? contatos;
  final String? logoUrl;

  Capitulo({
    required this.id,
    required this.nome,
    required this.numero,
    this.cep,
    required this.cidade,
    required this.estado,
    this.historia,
    this.contatos,
    this.logoUrl,
  });

  factory Capitulo.fromJson(Map<String, dynamic> json) {
    return Capitulo(
      id: json['id'] as String,
      nome: json['nome'] as String,
      numero: json['numero'] as int,
      cep: json['cep'] as String?,
      cidade: json['cidade'] as String,
      estado: json['estado'] as String,
      historia: json['historia'] as String?,
      contatos: json['contatos'] as String?,
      logoUrl: json['logo_url'] as String?,
    );
  }
}

/// Mapeia o status de aprovação de um evento para um rótulo legível.
String statusEventoLabel(String status) {
  switch (status) {
    case 'aprovado':
      return 'Aprovado';
    case 'rejeitado':
      return 'Rejeitado';
    default:
      return 'Aguardando aprovação';
  }
}

class Evento {
  final String id;
  final String titulo;
  final String descricao;
  final DateTime data;
  final String hora;
  final String local;
  final String? cep;
  final String? cidade;
  final String? estado;
  final int? limiteParticipantes;
  final String tipo;
  final String organizadorId;
  final Usuario organizador;
  final String status; // pendente | aprovado | rejeitado
  final Usuario? aprovadoPor;
  final DateTime? aprovadoEm;
  final String? motivoRejeicao;
  final String? ata;
  final String statusReuniao; // agendada | cancelada | finalizada
  final String? minhaPresenca;

  Evento({
    required this.id,
    required this.titulo,
    required this.descricao,
    required this.data,
    required this.hora,
    required this.local,
    this.cep,
    this.cidade,
    this.estado,
    this.limiteParticipantes,
    required this.tipo,
    required this.organizadorId,
    required this.organizador,
    required this.status,
    this.aprovadoPor,
    this.aprovadoEm,
    this.motivoRejeicao,
    this.ata,
    this.statusReuniao = 'agendada',
    this.minhaPresenca,
  });

  bool get isPendente => status == 'pendente';
  bool get isAprovado => status == 'aprovado';
  bool get reuniaoAgendada => statusReuniao == 'agendada';
  bool get reuniaoCancelada => statusReuniao == 'cancelada';
  bool get reuniaoFinalizada => statusReuniao == 'finalizada';

  /// Combina a data (`AAAA-MM-DD`) e a hora (`HH:MM:SS`) retornadas pela API
  /// em um único DateTime para facilitar a formatação na UI.
  DateTime get dataHora {
    final partesHora = hora.split(':');
    return DateTime(
      data.year,
      data.month,
      data.day,
      int.parse(partesHora[0]),
      int.parse(partesHora[1]),
    );
  }

  factory Evento.fromJson(Map<String, dynamic> json) {
    return Evento(
      id: json['id'] as String,
      titulo: json['titulo'] as String,
      descricao: json['descricao'] as String,
      data: DateTime.parse(json['data'] as String),
      hora: json['hora'] as String,
      local: json['local'] as String,
      cep: json['cep'] as String?,
      cidade: json['cidade'] as String?,
      estado: json['estado'] as String?,
      limiteParticipantes: json['limite_participantes'] as int?,
      tipo: json['tipo'] as String,
      organizadorId: json['organizador_id'] as String,
      organizador: Usuario.fromJson(json['organizador'] as Map<String, dynamic>),
      status: json['status'] as String,
      aprovadoPor: json['aprovado_por'] != null
          ? Usuario.fromJson(json['aprovado_por'] as Map<String, dynamic>)
          : null,
      aprovadoEm:
          json['aprovado_em'] != null ? DateTime.parse(json['aprovado_em'] as String) : null,
      motivoRejeicao: json['motivo_rejeicao'] as String?,
      ata: json['ata'] as String?,
      statusReuniao: json['status_reuniao'] as String? ?? 'agendada',
      minhaPresenca: json['minha_presenca'] as String?,
    );
  }
}

class Aviso {
  final String id;
  final String titulo;
  final String conteudo;
  final String autorId;
  final DateTime dataPublicacao;

  Aviso({
    required this.id,
    required this.titulo,
    required this.conteudo,
    required this.autorId,
    required this.dataPublicacao,
  });

  factory Aviso.fromJson(Map<String, dynamic> json) {
    return Aviso(
      id: json['id'] as String,
      titulo: json['titulo'] as String,
      conteudo: json['conteudo'] as String,
      autorId: json['autor_id'] as String,
      dataPublicacao: DateTime.parse(json['data_publicacao'] as String),
    );
  }
}

class SocialPost {
  final String id;
  final String usuarioId;
  final String? eventoId;
  final String conteudo;
  final String? imagemUrl;
  final DateTime dataPublicacao;
  final Usuario autor;
  final int curtidasCount;
  final bool curtidoPorMim;
  final int comentariosCount;

  SocialPost({
    required this.id,
    required this.usuarioId,
    this.eventoId,
    required this.conteudo,
    this.imagemUrl,
    required this.dataPublicacao,
    required this.autor,
    required this.curtidasCount,
    required this.curtidoPorMim,
    required this.comentariosCount,
  });

  SocialPost copyWith({int? curtidasCount, bool? curtidoPorMim, int? comentariosCount}) {
    return SocialPost(
      id: id,
      usuarioId: usuarioId,
      eventoId: eventoId,
      conteudo: conteudo,
      imagemUrl: imagemUrl,
      dataPublicacao: dataPublicacao,
      autor: autor,
      curtidasCount: curtidasCount ?? this.curtidasCount,
      curtidoPorMim: curtidoPorMim ?? this.curtidoPorMim,
      comentariosCount: comentariosCount ?? this.comentariosCount,
    );
  }

  factory SocialPost.fromJson(Map<String, dynamic> json) {
    return SocialPost(
      id: json['id'] as String,
      usuarioId: json['usuario_id'] as String,
      eventoId: json['evento_id'] as String?,
      conteudo: json['conteudo'] as String,
      imagemUrl: json['imagem_url'] as String?,
      dataPublicacao: DateTime.parse(json['data_publicacao'] as String),
      autor: Usuario.fromJson(json['autor'] as Map<String, dynamic>),
      curtidasCount: json['curtidas_count'] as int,
      curtidoPorMim: json['curtido_por_mim'] as bool,
      comentariosCount: json['comentarios_count'] as int,
    );
  }
}

class Comentario {
  final String id;
  final String postId;
  final String conteudo;
  final DateTime criadoEm;
  final Usuario autor;

  Comentario({
    required this.id,
    required this.postId,
    required this.conteudo,
    required this.criadoEm,
    required this.autor,
  });

  factory Comentario.fromJson(Map<String, dynamic> json) {
    return Comentario(
      id: json['id'] as String,
      postId: json['post_id'] as String,
      conteudo: json['conteudo'] as String,
      criadoEm: DateTime.parse(json['criado_em'] as String),
      autor: Usuario.fromJson(json['autor'] as Map<String, dynamic>),
    );
  }
}

/// Mapeia o valor bruto de `status` de um lançamento financeiro para um
/// rótulo legível em português.
String statusLancamentoLabel(String status) {
  switch (status) {
    case 'pago':
      return 'Pago';
    case 'recebido':
      return 'Recebido';
    case 'aguardando_aprovacao':
      return 'Aguardando aprovação';
    default:
      return 'Pendente';
  }
}

class LancamentoFinanceiro {
  final String id;
  final String capituloId;
  final String? eventoId;
  final String? usuarioId;
  final Usuario? usuario;
  final String criadoPorId;
  final String tipo; // receita | despesa
  final String categoria;
  final String descricao;
  final double valor;
  final String status; // pendente | aguardando_aprovacao | pago | recebido
  final DateTime dataVencimento;
  final DateTime? dataPagamento;
  final String? comprovanteUrl;
  final String? motivoRejeicao;
  final String? aprovadoPorId;
  final Usuario? aprovadoPor;
  final DateTime criadoEm;
  final String? parcelaGrupoId;
  final int? parcelaNumero;
  final int? parcelaTotal;

  LancamentoFinanceiro({
    required this.id,
    required this.capituloId,
    this.eventoId,
    this.usuarioId,
    this.usuario,
    required this.criadoPorId,
    required this.tipo,
    required this.categoria,
    required this.descricao,
    required this.valor,
    required this.status,
    required this.dataVencimento,
    this.dataPagamento,
    this.comprovanteUrl,
    this.motivoRejeicao,
    this.aprovadoPorId,
    this.aprovadoPor,
    required this.criadoEm,
    this.parcelaGrupoId,
    this.parcelaNumero,
    this.parcelaTotal,
  });

  bool get isReceita => tipo == 'receita';
  bool get isPendente => status == 'pendente';
  bool get isAguardandoAprovacao => status == 'aguardando_aprovacao';
  bool get isParcela => parcelaTotal != null;
  /// Mensalidade/receita vinculada a um membro específico: é o único tipo
  /// de lançamento em que o próprio Demolay anexa comprovante e passa pelo
  /// fluxo de aprovação do Mestre/Admin.
  bool get isMensalidadePessoal => tipo == 'receita' && usuarioId != null;

  factory LancamentoFinanceiro.fromJson(Map<String, dynamic> json) {
    return LancamentoFinanceiro(
      id: json['id'] as String,
      capituloId: json['capitulo_id'] as String,
      eventoId: json['evento_id'] as String?,
      usuarioId: json['usuario_id'] as String?,
      usuario: json['usuario'] != null
          ? Usuario.fromJson(json['usuario'] as Map<String, dynamic>)
          : null,
      criadoPorId: json['criado_por_id'] as String,
      tipo: json['tipo'] as String,
      categoria: json['categoria'] as String,
      descricao: json['descricao'] as String,
      valor: (json['valor'] as num).toDouble(),
      status: json['status'] as String,
      dataVencimento: DateTime.parse(json['data_vencimento'] as String),
      dataPagamento: json['data_pagamento'] != null
          ? DateTime.parse(json['data_pagamento'] as String)
          : null,
      comprovanteUrl: json['comprovante_url'] as String?,
      motivoRejeicao: json['motivo_rejeicao'] as String?,
      aprovadoPorId: json['aprovado_por_id'] as String?,
      aprovadoPor: json['aprovado_por'] != null
          ? Usuario.fromJson(json['aprovado_por'] as Map<String, dynamic>)
          : null,
      criadoEm: DateTime.parse(json['criado_em'] as String),
      parcelaGrupoId: json['parcela_grupo_id'] as String?,
      parcelaNumero: json['parcela_numero'] as int?,
      parcelaTotal: json['parcela_total'] as int?,
    );
  }
}

class CategoriaSummary {
  final String tipo;
  final String categoria;
  final double total;

  CategoriaSummary({required this.tipo, required this.categoria, required this.total});

  factory CategoriaSummary.fromJson(Map<String, dynamic> json) {
    return CategoriaSummary(
      tipo: json['tipo'] as String,
      categoria: json['categoria'] as String,
      total: (json['total'] as num).toDouble(),
    );
  }
}

class FinanceDashboard {
  final double totalReceitas;
  final double totalDespesas;
  final double saldo;
  final double totalAPagar;
  final double totalAReceber;
  final List<CategoriaSummary> porCategoria;

  FinanceDashboard({
    required this.totalReceitas,
    required this.totalDespesas,
    required this.saldo,
    required this.totalAPagar,
    required this.totalAReceber,
    required this.porCategoria,
  });

  factory FinanceDashboard.fromJson(Map<String, dynamic> json) {
    return FinanceDashboard(
      totalReceitas: (json['total_receitas'] as num).toDouble(),
      totalDespesas: (json['total_despesas'] as num).toDouble(),
      saldo: (json['saldo'] as num).toDouble(),
      totalAPagar: (json['total_a_pagar'] as num).toDouble(),
      totalAReceber: (json['total_a_receber'] as num).toDouble(),
      porCategoria: (json['por_categoria'] as List)
          .map((e) => CategoriaSummary.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class FinanceSummary {
  final double totalReceitas;
  final double totalDespesas;
  final double saldo;
  final double totalAPagar;
  final double totalAReceber;

  FinanceSummary({
    required this.totalReceitas,
    required this.totalDespesas,
    required this.saldo,
    required this.totalAPagar,
    required this.totalAReceber,
  });

  factory FinanceSummary.fromJson(Map<String, dynamic> json) {
    return FinanceSummary(
      totalReceitas: (json['total_receitas'] as num).toDouble(),
      totalDespesas: (json['total_despesas'] as num).toDouble(),
      saldo: (json['saldo'] as num).toDouble(),
      totalAPagar: (json['total_a_pagar'] as num).toDouble(),
      totalAReceber: (json['total_a_receber'] as num).toDouble(),
    );
  }
}

const List<String> statusFrequenciaOpcoes = ['Presente', 'Falta Justificada', 'Falta Não Justificada'];

/// Registro de frequência de um membro em um evento. [status] é `null`
/// quando o membro ainda não teve a presença registrada.
class PresencaEntry {
  final Usuario usuario;
  final String? status;

  PresencaEntry({required this.usuario, this.status});

  factory PresencaEntry.fromJson(Map<String, dynamic> json) {
    return PresencaEntry(
      usuario: Usuario.fromJson(json['usuario'] as Map<String, dynamic>),
      status: json['status'] as String?,
    );
  }
}

class Notificacao {
  final String id;
  final String? eventoId;
  final Evento? evento;
  final String tipo;
  final String mensagem;
  final bool lida;
  final DateTime criadoEm;

  Notificacao({
    required this.id,
    this.eventoId,
    this.evento,
    required this.tipo,
    required this.mensagem,
    required this.lida,
    required this.criadoEm,
  });

  factory Notificacao.fromJson(Map<String, dynamic> json) {
    return Notificacao(
      id: json['id'] as String,
      eventoId: json['evento_id'] as String?,
      evento: json['evento'] != null ? Evento.fromJson(json['evento'] as Map<String, dynamic>) : null,
      tipo: json['tipo'] as String,
      mensagem: json['mensagem'] as String,
      lida: json['lida'] as bool,
      criadoEm: DateTime.parse(json['criado_em'] as String),
    );
  }
}

/// Convite de cadastro: o token é um JWT auto-contido (sem tabela própria
/// no banco), então tudo que precisamos guardar no app é o próprio token e
/// o nome do capítulo para exibir na tela de compartilhamento.
class Convite {
  final String token;
  final String capituloId;
  final String capituloNome;

  Convite({required this.token, required this.capituloId, required this.capituloNome});

  factory Convite.fromJson(Map<String, dynamic> json) {
    return Convite(
      token: json['token'] as String,
      capituloId: json['capitulo_id'] as String,
      capituloNome: json['capitulo_nome'] as String,
    );
  }
}

class ConviteInfo {
  final String capituloId;
  final String capituloNome;

  ConviteInfo({required this.capituloId, required this.capituloNome});

  factory ConviteInfo.fromJson(Map<String, dynamic> json) {
    return ConviteInfo(
      capituloId: json['capitulo_id'] as String,
      capituloNome: json['capitulo_nome'] as String,
    );
  }
}

/// Um Demolay do capítulo, para o seletor "vincular ao meu filho" de quem
/// se cadastra como mãe/pai/responsável (endpoint público do convite).
class MembroConvite {
  final String id;
  final String nome;
  final String? cidDemolay;

  MembroConvite({required this.id, required this.nome, this.cidDemolay});

  factory MembroConvite.fromJson(Map<String, dynamic> json) {
    return MembroConvite(
      id: json['id'] as String,
      nome: json['nome'] as String,
      cidDemolay: json['cid_demolay'] as String?,
    );
  }
}

/// Ata inteligente de uma reunião: áudio, transcrição e os artefatos
/// gerados pela IA (todos editáveis). `status` controla o fluxo:
/// pendente | processando | concluido | erro.
class AtaReuniao {
  final String id;
  final String eventoId;
  final String capituloId;
  final String? audioUrl;
  final String status;
  final String? erroMsg;
  final Usuario? iniciadoPor;
  final String? transcricao;
  final String? ata;
  final String? resumoExecutivo;
  final String? decisoes;
  final String? pendencias;
  final String? tarefas;
  final String? proximosEventos;
  final bool aprovada;
  final Usuario? aprovadaPor;
  final DateTime? aprovadaEm;
  final DateTime criadoEm;
  final String? eventoTitulo;
  final DateTime? eventoData;

  AtaReuniao({
    required this.id,
    required this.eventoId,
    required this.capituloId,
    this.audioUrl,
    required this.status,
    this.erroMsg,
    this.iniciadoPor,
    this.transcricao,
    this.ata,
    this.resumoExecutivo,
    this.decisoes,
    this.pendencias,
    this.tarefas,
    this.proximosEventos,
    required this.aprovada,
    this.aprovadaPor,
    this.aprovadaEm,
    required this.criadoEm,
    this.eventoTitulo,
    this.eventoData,
  });

  bool get isProcessando => status == 'processando';
  bool get isConcluido => status == 'concluido';
  bool get isErro => status == 'erro';

  factory AtaReuniao.fromJson(Map<String, dynamic> json) {
    return AtaReuniao(
      id: json['id'] as String,
      eventoId: json['evento_id'] as String,
      capituloId: json['capitulo_id'] as String,
      audioUrl: json['audio_url'] as String?,
      status: json['status'] as String,
      erroMsg: json['erro_msg'] as String?,
      iniciadoPor: json['iniciado_por'] != null
          ? Usuario.fromJson(json['iniciado_por'] as Map<String, dynamic>)
          : null,
      transcricao: json['transcricao'] as String?,
      ata: json['ata'] as String?,
      resumoExecutivo: json['resumo_executivo'] as String?,
      decisoes: json['decisoes'] as String?,
      pendencias: json['pendencias'] as String?,
      tarefas: json['tarefas'] as String?,
      proximosEventos: json['proximos_eventos'] as String?,
      aprovada: json['aprovada'] as bool? ?? false,
      aprovadaPor: json['aprovada_por'] != null
          ? Usuario.fromJson(json['aprovada_por'] as Map<String, dynamic>)
          : null,
      aprovadaEm: json['aprovada_em'] != null ? DateTime.parse(json['aprovada_em'] as String) : null,
      criadoEm: DateTime.parse(json['criado_em'] as String),
      eventoTitulo: json['evento_titulo'] as String?,
      eventoData: json['evento_data'] != null ? DateTime.parse(json['evento_data'] as String) : null,
    );
  }
}

/// Versão enxuta de [Capitulo] usada no seletor de capítulo da tela de
/// cadastro externo (endpoint público, não expõe história/contatos/logo).
class CapituloOption {
  final String id;
  final String nome;
  final int numero;

  CapituloOption({required this.id, required this.nome, required this.numero});

  factory CapituloOption.fromJson(Map<String, dynamic> json) {
    return CapituloOption(
      id: json['id'] as String,
      nome: json['nome'] as String,
      numero: json['numero'] as int,
    );
  }
}

/// Aba Network: um serviço que um Demolay oferece a outros membros da rede
/// (ex.: Engenharia Civil, Odontologia). Visível entre capítulos.
class ServicoProfissional {
  final String id;
  final String usuarioId;
  final Usuario usuario;
  final String categoria;
  final String titulo;
  final String descricao;
  final String contato;
  final bool ativo;
  final DateTime criadoEm;
  final String? capituloNome;
  final String? capituloLogoUrl;

  ServicoProfissional({
    required this.id,
    required this.usuarioId,
    required this.usuario,
    required this.categoria,
    required this.titulo,
    required this.descricao,
    required this.contato,
    required this.ativo,
    required this.criadoEm,
    this.capituloNome,
    this.capituloLogoUrl,
  });

  factory ServicoProfissional.fromJson(Map<String, dynamic> json) {
    return ServicoProfissional(
      id: json['id'] as String,
      usuarioId: json['usuario_id'] as String,
      usuario: Usuario.fromJson(json['usuario'] as Map<String, dynamic>),
      categoria: json['categoria'] as String,
      titulo: json['titulo'] as String,
      descricao: json['descricao'] as String,
      contato: json['contato'] as String,
      ativo: json['ativo'] as bool,
      criadoEm: DateTime.parse(json['criado_em'] as String),
      capituloNome: json['capitulo_nome'] as String?,
      capituloLogoUrl: json['capitulo_logo_url'] as String?,
    );
  }
}

/// Resultado da busca de Demolays em toda a rede (qualquer capítulo).
class MembroRede {
  final String id;
  final String nome;
  final String? nickname;
  final String email;
  final String? fotoUrl;
  final String? cargo;
  final String? cidDemolay;
  final String? cidade;
  final String? estado;
  final String? telefone;
  final String? profissao;
  final String? capituloNome;
  final int? capituloNumero;

  MembroRede({
    required this.id,
    required this.nome,
    this.nickname,
    required this.email,
    this.fotoUrl,
    this.cargo,
    this.cidDemolay,
    this.cidade,
    this.estado,
    this.telefone,
    this.profissao,
    this.capituloNome,
    this.capituloNumero,
  });

  factory MembroRede.fromJson(Map<String, dynamic> json) {
    return MembroRede(
      id: json['id'] as String,
      nome: json['nome'] as String,
      nickname: json['nickname'] as String?,
      email: json['email'] as String,
      fotoUrl: json['foto_url'] as String?,
      cargo: json['cargo'] as String?,
      cidDemolay: json['cid_demolay'] as String?,
      cidade: json['cidade'] as String?,
      estado: json['estado'] as String?,
      telefone: json['telefone'] as String?,
      profissao: json['profissao'] as String?,
      capituloNome: json['capitulo_nome'] as String?,
      capituloNumero: json['capitulo_numero'] as int?,
    );
  }
}

/// Aba Estudos: conteúdo educativo sobre a Ordem DeMolay, publicado pelo
/// Mestre Conselheiro/admin.
class MaterialEstudo {
  final String id;
  final String categoria;
  final String titulo;
  final String conteudo;
  final String? arquivoUrl;
  final String? arquivoNome;
  final String autorId;
  final Usuario autor;
  final DateTime criadoEm;
  final DateTime atualizadoEm;

  MaterialEstudo({
    required this.id,
    required this.categoria,
    required this.titulo,
    required this.conteudo,
    this.arquivoUrl,
    this.arquivoNome,
    required this.autorId,
    required this.autor,
    required this.criadoEm,
    required this.atualizadoEm,
  });

  factory MaterialEstudo.fromJson(Map<String, dynamic> json) {
    return MaterialEstudo(
      id: json['id'] as String,
      categoria: json['categoria'] as String,
      titulo: json['titulo'] as String,
      conteudo: json['conteudo'] as String,
      arquivoUrl: json['arquivo_url'] as String?,
      arquivoNome: json['arquivo_nome'] as String?,
      autorId: json['autor_id'] as String,
      autor: Usuario.fromJson(json['autor'] as Map<String, dynamic>),
      criadoEm: DateTime.parse(json['criado_em'] as String),
      atualizadoEm: DateTime.parse(json['atualizado_em'] as String),
    );
  }
}
