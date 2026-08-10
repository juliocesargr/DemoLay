import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' as http_parser;

import '../models/models.dart';
import 'api_exception.dart';

/// Cliente HTTP para a API do Conecta DeMolay.
///
/// Por padrão aponta para o backend local (`http://127.0.0.1:8000`). Para
/// apontar para um servidor de produção, compile com:
///   flutter build web --dart-define=API_BASE_URL=https://sua-api.com/api/v1
class ApiClient {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000/api/v1',
  );

  Map<String, String> _authHeaders(String token) => {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      };

  /// [login] aceita e-mail ou apelido (nickname) cadastrado do usuário.
  Future<Map<String, dynamic>> login(String login, String senha) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'login': login, 'senha': senha}),
    );
    return _decodeObject(response);
  }

  Future<Usuario> getMe(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/auth/me'),
      headers: _authHeaders(token),
    );
    return Usuario.fromJson(_decodeObject(response));
  }

  Future<List<Usuario>> getUsers(String token, {String? capituloId}) async {
    final uri = Uri.parse('$baseUrl/users').replace(
      queryParameters: capituloId != null ? {'capitulo_id': capituloId} : null,
    );
    final response = await http.get(uri, headers: _authHeaders(token));
    return _decodeList(response).map((e) => Usuario.fromJson(e)).toList();
  }

  /// Retorna o capítulo do usuário logado. Administradores sem capítulo
  /// fixo podem passar [capituloId] para consultar um capítulo específico.
  Future<Capitulo> getChapter(String token, {String? capituloId}) async {
    final uri = Uri.parse('$baseUrl/chapter').replace(
      queryParameters: capituloId != null ? {'capitulo_id': capituloId} : null,
    );
    final response = await http.get(uri, headers: _authHeaders(token));
    return Capitulo.fromJson(_decodeObject(response));
  }

  Future<Capitulo> updateChapter(
    String token,
    String capituloId, {
    required String nome,
    required int numero,
    required String cidade,
    required String estado,
    String? cep,
    String? historia,
    String? contatos,
  }) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/chapters/$capituloId'),
      headers: _authHeaders(token),
      body: jsonEncode({
        'nome': nome,
        'numero': numero,
        'cidade': cidade,
        'estado': estado,
        // O backend substitui TODOS os campos de CapituloIn a cada PATCH
        // (não é um merge parcial), então `cep` precisa ser sempre enviado
        // — mesmo `null` — para não ser silenciosamente apagado.
        'cep': cep,
        'historia': ?historia,
        'contatos': ?contatos,
      }),
    );
    return Capitulo.fromJson(_decodeObject(response));
  }

  /// Troca a logo do capítulo. Restrito ao admin ou ao Mestre Conselheiro
  /// do próprio capítulo (o backend também garante essa regra).
  Future<Capitulo> updateChapterLogo(String token, String capituloId, String logoUrl) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/chapters/$capituloId/logo'),
      headers: _authHeaders(token),
      body: jsonEncode({'logo_url': logoUrl}),
    );
    return Capitulo.fromJson(_decodeObject(response));
  }

  /// Cadastro de novo usuário: restrito a quem tem perfil_acesso == 'admin'
  /// no backend. É o administrador quem atribui o perfil de cada membro.
  Future<Usuario> createUser(
    String token, {
    required String nome,
    required String email,
    String? nickname,
    required String senha,
    required String perfilAcesso,
    String? capituloId,
    String? cargo,
    String? cep,
    String? cidade,
    String? estado,
    String? cidDemolay,
    String? telefone,
    String? profissao,
    String? nivel,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/users'),
      headers: _authHeaders(token),
      body: jsonEncode({
        'nome': nome,
        'email': email,
        'nickname': ?nickname,
        'senha': senha,
        'perfil_acesso': perfilAcesso,
        'capitulo_id': ?capituloId,
        'cargo': ?cargo,
        'cep': ?cep,
        'cidade': ?cidade,
        'estado': ?estado,
        'cid_demolay': ?cidDemolay,
        'telefone': ?telefone,
        'profissao': ?profissao,
        'nivel': ?nivel,
      }),
    );
    return Usuario.fromJson(_decodeObject(response));
  }

  /// Edita um usuário já cadastrado. Só os campos não-nulos são alterados.
  /// Restrito a quem tem perfil_acesso == 'admin' no backend.
  Future<Usuario> updateUser(
    String token,
    String userId, {
    String? nome,
    String? email,
    String? nickname,
    String? novaSenha,
    String? perfilAcesso,
    String? capituloId,
    String? cargo,
    String? cep,
    String? cidade,
    String? estado,
    String? cidDemolay,
    String? telefone,
    String? profissao,
    String? nivel,
    String? status,
  }) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/users/$userId'),
      headers: _authHeaders(token),
      body: jsonEncode({
        'nome': ?nome,
        'email': ?email,
        'nickname': ?nickname,
        'nova_senha': ?novaSenha,
        'perfil_acesso': ?perfilAcesso,
        // Diferente dos demais campos opcionais, `capitulo_id` precisa ser
        // enviado mesmo quando `null` — é assim que se remove o vínculo de
        // um usuário com um capítulo (torná-lo administrador sem capítulo
        // fixo). Usar `?capituloId` aqui faria o backend simplesmente
        // ignorar a mudança (PATCH só altera campos presentes no corpo).
        'capitulo_id': capituloId,
        'cargo': ?cargo,
        'cep': ?cep,
        'cidade': ?cidade,
        'estado': ?estado,
        'cid_demolay': ?cidDemolay,
        'telefone': ?telefone,
        'profissao': ?profissao,
        'nivel': ?nivel,
        'status': ?status,
      }),
    );
    return Usuario.fromJson(_decodeObject(response));
  }

  /// Permite que o próprio usuário troque sua foto de perfil (diferente de
  /// [updateUser], que exige perfil admin).
  Future<Usuario> updateOwnPhoto(String token, String fotoUrl) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/users/me/photo'),
      headers: _authHeaders(token),
      body: jsonEncode({'foto_url': fotoUrl}),
    );
    return Usuario.fromJson(_decodeObject(response));
  }

  /// Exclui um usuário. Usado para recusar um cadastro pendente feito via
  /// convite. Restrito ao administrador.
  Future<void> deleteUser(String token, String userId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/users/$userId'),
      headers: _authHeaders(token),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) throw _errorFor(response);
  }

  // ---------------------------------------------------------------------
  // Convites de cadastro
  // ---------------------------------------------------------------------

  /// Gera um link de convite para o capítulo ativo do admin (ou o
  /// escolhido, se o admin não tiver capítulo fixo). Restrito a admin.
  Future<Convite> createInvite(String token, {String? capituloId}) async {
    final uri = Uri.parse('$baseUrl/invites').replace(
      queryParameters: capituloId != null ? {'capitulo_id': capituloId} : null,
    );
    final response = await http.post(uri, headers: _authHeaders(token));
    return Convite.fromJson(_decodeObject(response));
  }

  /// Endpoint público (sem token de sessão): confirma que o convite é
  /// válido e retorna o nome do capítulo para exibir na tela de cadastro.
  Future<ConviteInfo> getInviteInfo(String inviteToken) async {
    final response = await http.get(Uri.parse('$baseUrl/invites/$inviteToken'));
    return ConviteInfo.fromJson(_decodeObject(response));
  }

  /// Cadastro público via link de convite. O usuário nasce com status
  /// "Pendente", aguardando aprovação de um administrador.
  Future<Usuario> registerViaInvite(
    String inviteToken, {
    required String nome,
    required String email,
    String? nickname,
    required String senha,
    String? cep,
    String? cidade,
    String? estado,
    String? capituloId,
    String tipoConta = 'membro',
    List<String> dependentesIds = const [],
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/invites/$inviteToken/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'nome': nome,
        'email': email,
        'nickname': ?nickname,
        'senha': senha,
        'cep': ?cep,
        'cidade': ?cidade,
        'estado': ?estado,
        'capitulo_id': ?capituloId,
        'tipo_conta': tipoConta,
        'dependentes_ids': dependentesIds,
      }),
    );
    return Usuario.fromJson(_decodeObject(response));
  }

  /// Endpoint público: lista de capítulos para o seletor da tela de
  /// cadastro externo.
  Future<List<CapituloOption>> getPublicChapters() async {
    final response = await http.get(Uri.parse('$baseUrl/invites/capitulos'));
    return _decodeList(response).map((e) => CapituloOption.fromJson(e)).toList();
  }

  /// Endpoint público: lista os Demolays ativos do capítulo escolhido, para
  /// o seletor "vincular ao meu filho" de quem se cadastra como mãe/pai/
  /// responsável.
  Future<List<MembroConvite>> getInviteChapterMembers(String inviteToken, String capituloId) async {
    final uri = Uri.parse('$baseUrl/invites/$inviteToken/membros')
        .replace(queryParameters: {'capitulo_id': capituloId});
    final response = await http.get(uri);
    return _decodeList(response).map((e) => MembroConvite.fromJson(e)).toList();
  }

  Future<List<Capitulo>> listChapters(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/chapters'),
      headers: _authHeaders(token),
    );
    return _decodeList(response).map((e) => Capitulo.fromJson(e)).toList();
  }

  Future<Capitulo> createChapter(
    String token, {
    required String nome,
    required int numero,
    required String cidade,
    required String estado,
    String? cep,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/chapters'),
      headers: _authHeaders(token),
      body: jsonEncode({
        'nome': nome,
        'numero': numero,
        'cidade': cidade,
        'estado': estado,
        'cep': ?cep,
      }),
    );
    return Capitulo.fromJson(_decodeObject(response));
  }

  Future<List<Aviso>> getAnnouncements(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/announcements'),
      headers: _authHeaders(token),
    );
    return _decodeList(response).map((e) => Aviso.fromJson(e)).toList();
  }

  // ---------------------------------------------------------------------
  // Rolê DeMolay (feed social)
  // ---------------------------------------------------------------------

  Future<List<SocialPost>> getSocialPosts(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/social/posts'),
      headers: _authHeaders(token),
    );
    return _decodeList(response).map((e) => SocialPost.fromJson(e)).toList();
  }

  /// Envia uma foto (ex.: tirada pela câmera ao compor uma publicação) e
  /// retorna a URL pública permanente para usar em [createPost].
  Future<String> uploadImage(
    String token,
    List<int> bytes,
    String filename,
    String mimeType, {
    String folder = 'posts',
  }) async {
    final uri = Uri.parse('$baseUrl/uploads/image').replace(queryParameters: {'folder': folder});
    final request = http.MultipartRequest('POST', uri)
      ..headers['Authorization'] = 'Bearer $token'
      ..files.add(http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: filename,
        contentType: http_parser.MediaType.parse(mimeType),
      ));
    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    final data = _decodeObject(response);
    return data['url'] as String;
  }

  Future<SocialPost> createPost(
    String token,
    String conteudo, {
    String? imagemUrl,
    String? eventoId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/social/posts'),
      headers: _authHeaders(token),
      body: jsonEncode({
        'conteudo': conteudo,
        if (imagemUrl != null && imagemUrl.isNotEmpty) 'imagem_url': imagemUrl,
        'evento_id': ?eventoId,
      }),
    );
    return SocialPost.fromJson(_decodeObject(response));
  }

  /// Edita uma publicação. Restrito a quem publicou ou a administradores
  /// (o backend também garante essa regra).
  Future<SocialPost> updatePost(String token, String postId, {String? conteudo}) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/social/posts/$postId'),
      headers: _authHeaders(token),
      body: jsonEncode({'conteudo': ?conteudo}),
    );
    return SocialPost.fromJson(_decodeObject(response));
  }

  Future<void> deletePost(String token, String postId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/social/posts/$postId'),
      headers: _authHeaders(token),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) throw _errorFor(response);
  }

  Future<LikeToggleResult> toggleLike(String token, String postId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/social/posts/$postId/like'),
      headers: _authHeaders(token),
    );
    final data = _decodeObject(response);
    return LikeToggleResult(
      curtidasCount: data['curtidas_count'] as int,
      curtidoPorMim: data['curtido_por_mim'] as bool,
    );
  }

  Future<List<Comentario>> getComments(String token, String postId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/social/posts/$postId/comments'),
      headers: _authHeaders(token),
    );
    return _decodeList(response).map((e) => Comentario.fromJson(e)).toList();
  }

  Future<Comentario> createComment(String token, String postId, String conteudo) async {
    final response = await http.post(
      Uri.parse('$baseUrl/social/posts/$postId/comments'),
      headers: _authHeaders(token),
      body: jsonEncode({'conteudo': conteudo}),
    );
    return Comentario.fromJson(_decodeObject(response));
  }

  Future<List<Usuario>> searchUsers(String token, String query) async {
    final response = await http.get(
      Uri.parse('$baseUrl/social/users/search?q=${Uri.encodeQueryComponent(query)}'),
      headers: _authHeaders(token),
    );
    return _decodeList(response).map((e) => Usuario.fromJson(e)).toList();
  }

  // ---------------------------------------------------------------------
  // Agenda de Eventos
  // ---------------------------------------------------------------------

  Future<List<Evento>> getEvents(String token, {String? capituloId}) async {
    final uri = Uri.parse('$baseUrl/events').replace(
      queryParameters: capituloId != null ? {'capitulo_id': capituloId} : null,
    );
    final response = await http.get(uri, headers: _authHeaders(token));
    return _decodeList(response).map((e) => Evento.fromJson(e)).toList();
  }

  /// Eventos criados pelo próprio usuário, em qualquer status (para
  /// acompanhar se foram aprovados/rejeitados pelo Mestre Conselheiro).
  Future<List<Evento>> getMyEvents(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/events/mine'),
      headers: _authHeaders(token),
    );
    return _decodeList(response).map((e) => Evento.fromJson(e)).toList();
  }

  /// Fila de aprovação: só acessível para Mestre Conselheiro/admin.
  Future<List<Evento>> getPendingEvents(String token, {String? capituloId}) async {
    final uri = Uri.parse('$baseUrl/events/pending').replace(
      queryParameters: capituloId != null ? {'capitulo_id': capituloId} : null,
    );
    final response = await http.get(uri, headers: _authHeaders(token));
    return _decodeList(response).map((e) => Evento.fromJson(e)).toList();
  }

  Future<Evento> approveEvent(String token, String eventId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/events/$eventId/approve'),
      headers: _authHeaders(token),
    );
    return Evento.fromJson(_decodeObject(response));
  }

  Future<Evento> rejectEvent(String token, String eventId, {String? motivo}) async {
    final response = await http.post(
      Uri.parse('$baseUrl/events/$eventId/reject'),
      headers: _authHeaders(token),
      body: jsonEncode({'motivo': ?motivo}),
    );
    return Evento.fromJson(_decodeObject(response));
  }

  /// Altera o status do ciclo de vida da reunião (agendada/cancelada/
  /// finalizada). Restrito ao organizador, Mestre Conselheiro ou admin;
  /// uma vez "finalizada" o backend rejeita novas mudanças.
  Future<Evento> updateStatusReuniao(String token, String eventId, String statusReuniao) async {
    final response = await http.post(
      Uri.parse('$baseUrl/events/$eventId/status-reuniao'),
      headers: _authHeaders(token),
      body: jsonEncode({'status_reuniao': statusReuniao}),
    );
    return Evento.fromJson(_decodeObject(response));
  }

  Future<Evento> createEvent(
    String token, {
    required String titulo,
    required String descricao,
    required DateTime data,
    required String hora,
    required String local,
    required String tipo,
    required String organizadorId,
    int? limiteParticipantes,
    String? capituloId,
    String? cep,
    String? cidade,
    String? estado,
  }) async {
    final dataStr =
        '${data.year.toString().padLeft(4, '0')}-${data.month.toString().padLeft(2, '0')}-${data.day.toString().padLeft(2, '0')}';
    final uri = Uri.parse('$baseUrl/events').replace(
      queryParameters: capituloId != null ? {'capitulo_id': capituloId} : null,
    );
    final response = await http.post(
      uri,
      headers: _authHeaders(token),
      body: jsonEncode({
        'titulo': titulo,
        'descricao': descricao,
        'data': dataStr,
        'hora': hora,
        'local': local,
        'tipo': tipo,
        'organizador_id': organizadorId,
        'limite_participantes': ?limiteParticipantes,
        'cep': ?cep,
        'cidade': ?cidade,
        'estado': ?estado,
      }),
    );
    return Evento.fromJson(_decodeObject(response));
  }

  /// Edita um evento já cadastrado. Só os campos não-nulos são alterados.
  /// Restrito ao admin ou a quem criou o evento.
  Future<Evento> updateEvent(
    String token,
    String eventId, {
    String? titulo,
    String? descricao,
    DateTime? data,
    String? hora,
    String? local,
    String? tipo,
    String? organizadorId,
    int? limiteParticipantes,
    String? ata,
    String? cep,
    String? cidade,
    String? estado,
  }) async {
    final dataStr = data == null
        ? null
        : '${data.year.toString().padLeft(4, '0')}-${data.month.toString().padLeft(2, '0')}-${data.day.toString().padLeft(2, '0')}';
    final response = await http.patch(
      Uri.parse('$baseUrl/events/$eventId'),
      headers: _authHeaders(token),
      body: jsonEncode({
        'titulo': ?titulo,
        'descricao': ?descricao,
        'data': ?dataStr,
        'hora': ?hora,
        'local': ?local,
        'tipo': ?tipo,
        'organizador_id': ?organizadorId,
        'limite_participantes': ?limiteParticipantes,
        'ata': ?ata,
        'cep': ?cep,
        'cidade': ?cidade,
        'estado': ?estado,
      }),
    );
    return Evento.fromJson(_decodeObject(response));
  }

  Future<SocialPost> publishEventToFeed(String token, String eventId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/events/$eventId/publish'),
      headers: _authHeaders(token),
    );
    return SocialPost.fromJson(_decodeObject(response));
  }

  // ---------------------------------------------------------------------
  // Frequência (registro de presença em eventos)
  // ---------------------------------------------------------------------

  /// Lista de todos os membros do capítulo com o status de presença no
  /// evento (`null` = ainda não registrado). Só admin/mestre/organizador.
  Future<List<PresencaEntry>> getAttendance(String token, String eventId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/events/$eventId/attendance'),
      headers: _authHeaders(token),
    );
    return _decodeList(response).map((e) => PresencaEntry.fromJson(e)).toList();
  }

  /// Registra a presença de um membro específico (chamada/roll-call). Só
  /// admin/mestre/organizador.
  Future<PresencaEntry> setAttendance(String token, String eventId, String userId, String status) async {
    final response = await http.put(
      Uri.parse('$baseUrl/events/$eventId/attendance/$userId'),
      headers: _authHeaders(token),
      body: jsonEncode({'status': status}),
    );
    return PresencaEntry.fromJson(_decodeObject(response));
  }

  /// URL do PDF do relatório de frequência do evento. O token vai como
  /// query param porque este link é aberto diretamente no navegador.
  String attendanceReportUrl(String token, String eventId) {
    return '$baseUrl/events/$eventId/attendance/report?access_token=$token';
  }

  /// URL do PDF do resumo de frequência por membro em um período
  /// (`dataInicio`/`dataFim`), somando presenças/faltas de todos os
  /// eventos aprovados do capítulo no intervalo.
  String attendanceReportByPeriodUrl(
    String token, {
    required DateTime dataInicio,
    required DateTime dataFim,
    String? capituloId,
  }) {
    String fmt(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final uri = Uri.parse('$baseUrl/events/attendance/report').replace(queryParameters: {
      'data_inicio': fmt(dataInicio),
      'data_fim': fmt(dataFim),
      'access_token': token,
      'capitulo_id': ?capituloId,
    });
    return uri.toString();
  }

  /// O próprio usuário confirma presença no evento (RSVP).
  Future<void> confirmMyAttendance(String token, String eventId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/events/$eventId/attendance/me'),
      headers: _authHeaders(token),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) throw _errorFor(response);
  }

  /// O próprio usuário desfaz a confirmação de presença.
  Future<void> cancelMyAttendance(String token, String eventId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/events/$eventId/attendance/me'),
      headers: _authHeaders(token),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) throw _errorFor(response);
  }

  // ---------------------------------------------------------------------
  // Notificações
  // ---------------------------------------------------------------------

  Future<List<Notificacao>> getNotifications(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/notifications'),
      headers: _authHeaders(token),
    );
    return _decodeList(response).map((e) => Notificacao.fromJson(e)).toList();
  }

  Future<int> getUnreadNotificationCount(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/notifications/unread-count'),
      headers: _authHeaders(token),
    );
    return _decodeObject(response)['total'] as int;
  }

  Future<void> markNotificationRead(String token, String notificacaoId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/notifications/$notificacaoId/read'),
      headers: _authHeaders(token),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) throw _errorFor(response);
  }

  Future<void> markAllNotificationsRead(String token) async {
    final response = await http.post(
      Uri.parse('$baseUrl/notifications/read-all'),
      headers: _authHeaders(token),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) throw _errorFor(response);
  }

  // ---------------------------------------------------------------------
  // Financeiro
  // ---------------------------------------------------------------------

  Future<List<LancamentoFinanceiro>> getFinanceEntries(
    String token, {
    String? capituloId,
    String? tipo,
    String? categoria,
    String? status,
    String? eventoId,
    String? q,
    bool vencido = false,
    bool aVencer = false,
  }) async {
    final params = <String, String>{
      'capitulo_id': ?capituloId,
      'tipo': ?tipo,
      'categoria': ?categoria,
      'status_': ?status,
      'evento_id': ?eventoId,
      'q': ?q,
      if (vencido) 'vencido': 'true',
      if (aVencer) 'a_vencer': 'true',
    };
    final uri = Uri.parse('$baseUrl/finance/entries').replace(queryParameters: params.isEmpty ? null : params);
    final response = await http.get(uri, headers: _authHeaders(token));
    return _decodeList(response).map((e) => LancamentoFinanceiro.fromJson(e)).toList();
  }

  Future<FinanceSummary> getFinanceSummary(String token, {String? capituloId}) async {
    final uri = Uri.parse('$baseUrl/finance/summary').replace(
      queryParameters: capituloId != null ? {'capitulo_id': capituloId} : null,
    );
    final response = await http.get(uri, headers: _authHeaders(token));
    return FinanceSummary.fromJson(_decodeObject(response));
  }

  Future<LancamentoFinanceiro> createFinanceEntry(
    String token, {
    required String tipo,
    required String categoria,
    required String descricao,
    required double valor,
    required DateTime dataVencimento,
    String? capituloId,
    String? eventoId,
    String? usuarioId,
    String? comprovanteUrl,
  }) async {
    final dataStr =
        '${dataVencimento.year.toString().padLeft(4, '0')}-${dataVencimento.month.toString().padLeft(2, '0')}-${dataVencimento.day.toString().padLeft(2, '0')}';
    final uri = Uri.parse('$baseUrl/finance/entries').replace(
      queryParameters: capituloId != null ? {'capitulo_id': capituloId} : null,
    );
    final response = await http.post(
      uri,
      headers: _authHeaders(token),
      body: jsonEncode({
        'tipo': tipo,
        'categoria': categoria,
        'descricao': descricao,
        'valor': valor,
        'data_vencimento': dataStr,
        'evento_id': ?eventoId,
        'usuario_id': ?usuarioId,
        if (comprovanteUrl != null && comprovanteUrl.isNotEmpty) 'comprovante_url': comprovanteUrl,
      }),
    );
    return LancamentoFinanceiro.fromJson(_decodeObject(response));
  }

  Future<LancamentoFinanceiro> updateFinanceEntryStatus(
    String token,
    String entryId,
    String status,
  ) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/finance/entries/$entryId'),
      headers: _authHeaders(token),
      body: jsonEncode({'status': status}),
    );
    return LancamentoFinanceiro.fromJson(_decodeObject(response));
  }

  Future<void> deleteFinanceEntry(String token, String entryId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/finance/entries/$entryId'),
      headers: _authHeaders(token),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _errorFor(response);
    }
  }

  /// Lançamentos (mensalidades/parcelas) vinculados ao próprio usuário
  /// logado — acessível a qualquer membro, não só admin.
  Future<List<LancamentoFinanceiro>> getMyFinanceEntries(String token) async {
    final response = await http.get(Uri.parse('$baseUrl/finance/entries/mine'), headers: _authHeaders(token));
    return _decodeList(response).map((e) => LancamentoFinanceiro.fromJson(e)).toList();
  }

  /// Envia um documento genérico (imagem ou PDF) e devolve a URL pública —
  /// usado para anexar comprovante já na criação do lançamento, antes de o
  /// registro existir (por isso não é um upload vinculado a um entryId).
  Future<String> uploadDocument(
    String token,
    List<int> bytes,
    String filename,
    String mimeType, {
    String folder = 'comprovantes',
  }) async {
    final uri = Uri.parse('$baseUrl/uploads/document').replace(queryParameters: {'folder': folder});
    final request = http.MultipartRequest('POST', uri)
      ..headers['Authorization'] = 'Bearer $token'
      ..files.add(http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: filename,
        contentType: http_parser.MediaType.parse(mimeType),
      ));
    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    final data = _decodeObject(response);
    return data['url'] as String;
  }

  /// Anexa o comprovante (imagem ou PDF) a um lançamento já existente. Para
  /// mensalidades, isso muda o status para "aguardando_aprovacao"; para
  /// despesas, só atualiza o anexo.
  Future<LancamentoFinanceiro> uploadComprovante(
    String token,
    String entryId,
    List<int> bytes,
    String filename,
    String mimeType,
  ) async {
    final uri = Uri.parse('$baseUrl/finance/entries/$entryId/comprovante');
    final request = http.MultipartRequest('POST', uri)
      ..headers['Authorization'] = 'Bearer $token'
      ..files.add(http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: filename,
        contentType: http_parser.MediaType.parse(mimeType),
      ));
    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    return LancamentoFinanceiro.fromJson(_decodeObject(response));
  }

  /// Aprova o comprovante de uma mensalidade (confirma o recebimento).
  /// Restrito ao Mestre Conselheiro ou admin.
  Future<LancamentoFinanceiro> aprovarComprovante(String token, String entryId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/finance/entries/$entryId/aprovar'),
      headers: _authHeaders(token),
    );
    return LancamentoFinanceiro.fromJson(_decodeObject(response));
  }

  /// Reprova o comprovante de uma mensalidade (volta para "pendente" para
  /// reenvio). Restrito ao Mestre Conselheiro ou admin.
  Future<LancamentoFinanceiro> reprovarComprovante(String token, String entryId, {String? motivo}) async {
    final response = await http.post(
      Uri.parse('$baseUrl/finance/entries/$entryId/reprovar'),
      headers: _authHeaders(token),
      body: jsonEncode({'motivo': ?motivo}),
    );
    return LancamentoFinanceiro.fromJson(_decodeObject(response));
  }

  Future<FinanceDashboard> getFinanceDashboard(String token, {String? capituloId}) async {
    final uri = Uri.parse('$baseUrl/finance/dashboard').replace(
      queryParameters: capituloId != null ? {'capitulo_id': capituloId} : null,
    );
    final response = await http.get(uri, headers: _authHeaders(token));
    return FinanceDashboard.fromJson(_decodeObject(response));
  }

  Future<List<LancamentoFinanceiro>> gerarParcelasMensalidade(
    String token, {
    required String usuarioId,
    required String descricao,
    required double valor,
    required int quantidadeParcelas,
    required DateTime mesInicio,
    String categoria = 'Mensalidades',
    String? capituloId,
    String? eventoId,
  }) async {
    final dataStr =
        '${mesInicio.year.toString().padLeft(4, '0')}-${mesInicio.month.toString().padLeft(2, '0')}-${mesInicio.day.toString().padLeft(2, '0')}';
    final uri = Uri.parse('$baseUrl/finance/entries/parcelas').replace(
      queryParameters: capituloId != null ? {'capitulo_id': capituloId} : null,
    );
    final response = await http.post(
      uri,
      headers: _authHeaders(token),
      body: jsonEncode({
        'usuario_id': usuarioId,
        'descricao': descricao,
        'valor': valor,
        'quantidade_parcelas': quantidadeParcelas,
        'mes_inicio': dataStr,
        'categoria': categoria,
        'evento_id': ?eventoId,
      }),
    );
    return _decodeList(response).map((e) => LancamentoFinanceiro.fromJson(e)).toList();
  }

  /// URL do PDF do recibo. O token vai como query param porque este link é
  /// aberto diretamente no navegador (não dá pra anexar header nesse caso).
  String receiptUrl(String token, String entryId) {
    return '$baseUrl/finance/entries/$entryId/receipt?access_token=$token';
  }

  /// URL do PDF do relatório de lançamentos de uma categoria (opcionalmente
  /// filtrado por tipo/período), com o total somado.
  String financeCategoryReportUrl(
    String token, {
    required String categoria,
    String? tipo,
    DateTime? dataInicio,
    DateTime? dataFim,
    String? capituloId,
  }) {
    String fmt(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final uri = Uri.parse('$baseUrl/finance/entries/report').replace(queryParameters: {
      'categoria': categoria,
      'access_token': token,
      'tipo': ?tipo,
      'data_inicio': ?(dataInicio != null ? fmt(dataInicio) : null),
      'data_fim': ?(dataFim != null ? fmt(dataFim) : null),
      'capitulo_id': ?capituloId,
    });
    return uri.toString();
  }

  // ---------------------------------------------------------------------
  // Assistente Inteligente de Atas
  // ---------------------------------------------------------------------

  /// Retorna a ata (e o status de processamento) de um evento. Lança
  /// ApiException 404 se ainda não houver ata para o evento.
  Future<AtaReuniao> getAta(String token, String eventId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/events/$eventId/ata'),
      headers: _authHeaders(token),
    );
    return AtaReuniao.fromJson(_decodeObject(response));
  }

  /// Envia o áudio da reunião (gravado no app) e inicia a transcrição +
  /// geração dos artefatos. A ata volta com status 'processando'.
  Future<AtaReuniao> uploadAtaAudio(
    String token,
    String eventId,
    List<int> bytes,
    String filename,
    String mimeType,
  ) async {
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/events/$eventId/ata/audio'))
      ..headers['Authorization'] = 'Bearer $token'
      ..files.add(http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: filename,
        contentType: http_parser.MediaType.parse(mimeType),
      ));
    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    return AtaReuniao.fromJson(_decodeObject(response));
  }

  Future<AtaReuniao> reprocessAta(String token, String ataId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/atas/$ataId/reprocess'),
      headers: _authHeaders(token),
    );
    return AtaReuniao.fromJson(_decodeObject(response));
  }

  Future<AtaReuniao> updateAta(
    String token,
    String ataId, {
    String? ata,
    String? resumoExecutivo,
    String? decisoes,
    String? pendencias,
    String? tarefas,
    String? proximosEventos,
    String? transcricao,
  }) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/atas/$ataId'),
      headers: _authHeaders(token),
      body: jsonEncode({
        'ata': ?ata,
        'resumo_executivo': ?resumoExecutivo,
        'decisoes': ?decisoes,
        'pendencias': ?pendencias,
        'tarefas': ?tarefas,
        'proximos_eventos': ?proximosEventos,
        'transcricao': ?transcricao,
      }),
    );
    return AtaReuniao.fromJson(_decodeObject(response));
  }

  Future<AtaReuniao> approveAta(String token, String ataId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/atas/$ataId/approve'),
      headers: _authHeaders(token),
    );
    return AtaReuniao.fromJson(_decodeObject(response));
  }

  Future<void> deleteAta(String token, String ataId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/atas/$ataId'),
      headers: _authHeaders(token),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) throw _errorFor(response);
  }

  Future<List<AtaReuniao>> searchAtas(String token, {String? capituloId, String? q}) async {
    final params = <String, String>{'capitulo_id': ?capituloId, 'q': ?q};
    final uri = Uri.parse('$baseUrl/atas').replace(queryParameters: params.isEmpty ? null : params);
    final response = await http.get(uri, headers: _authHeaders(token));
    return _decodeList(response).map((e) => AtaReuniao.fromJson(e)).toList();
  }

  /// URL do PDF da ata (aberto direto no navegador, token via query param).
  /// Exibida inline — útil para compartilhar o link.
  String ataPdfUrl(String token, String ataId) {
    return '$baseUrl/atas/$ataId/pdf?access_token=$token';
  }

  /// Mesmo PDF, mas com `Content-Disposition: attachment` — o navegador
  /// baixa o arquivo em vez de só exibi-lo.
  String ataPdfDownloadUrl(String token, String ataId) {
    return '$baseUrl/atas/$ataId/pdf?access_token=$token&baixar=true';
  }

  Map<String, dynamic> _decodeObject(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    }
    throw _errorFor(response);
  }

  // ---------------------------------------------------------------------
  // Network (serviços oferecidos por Demolays)
  // ---------------------------------------------------------------------

  Future<List<String>> getServiceCategories(String token) async {
    final response = await http.get(Uri.parse('$baseUrl/network/categorias'), headers: _authHeaders(token));
    if (response.statusCode < 200 || response.statusCode >= 300) throw _errorFor(response);
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as List;
    return data.cast<String>();
  }

  /// Serviços ativos de todos os Demolays (não só do próprio capítulo).
  Future<List<ServicoProfissional>> getServices(String token, {String? categoria, String? q}) async {
    final uri = Uri.parse('$baseUrl/network/services').replace(queryParameters: {
      'categoria': ?categoria,
      'q': ?q,
    });
    final response = await http.get(uri, headers: _authHeaders(token));
    return _decodeList(response).map((e) => ServicoProfissional.fromJson(e)).toList();
  }

  Future<List<ServicoProfissional>> getMyServices(String token) async {
    final response = await http.get(Uri.parse('$baseUrl/network/services/mine'), headers: _authHeaders(token));
    return _decodeList(response).map((e) => ServicoProfissional.fromJson(e)).toList();
  }

  Future<ServicoProfissional> createService(
    String token, {
    required String categoria,
    required String titulo,
    required String descricao,
    required String contato,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/network/services'),
      headers: _authHeaders(token),
      body: jsonEncode({'categoria': categoria, 'titulo': titulo, 'descricao': descricao, 'contato': contato}),
    );
    return ServicoProfissional.fromJson(_decodeObject(response));
  }

  Future<ServicoProfissional> updateService(
    String token,
    String serviceId, {
    String? categoria,
    String? titulo,
    String? descricao,
    String? contato,
    bool? ativo,
  }) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/network/services/$serviceId'),
      headers: _authHeaders(token),
      body: jsonEncode({
        'categoria': ?categoria,
        'titulo': ?titulo,
        'descricao': ?descricao,
        'contato': ?contato,
        'ativo': ?ativo,
      }),
    );
    return ServicoProfissional.fromJson(_decodeObject(response));
  }

  Future<void> deleteService(String token, String serviceId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/network/services/$serviceId'),
      headers: _authHeaders(token),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _errorFor(response);
    }
  }

  /// Busca Demolays pelo nome em toda a rede, independente do capítulo.
  /// Devolve lista vazia se `q` estiver em branco.
  Future<List<MembroRede>> searchMembers(String token, String q) async {
    final uri = Uri.parse('$baseUrl/network/members').replace(queryParameters: {'q': q});
    final response = await http.get(uri, headers: _authHeaders(token));
    return _decodeList(response).map((e) => MembroRede.fromJson(e)).toList();
  }

  // ---------------------------------------------------------------------
  // Estudos (conteúdo educativo sobre a Ordem DeMolay)
  // ---------------------------------------------------------------------

  Future<List<String>> getEstudoCategories(String token) async {
    final response = await http.get(Uri.parse('$baseUrl/estudos/categorias'), headers: _authHeaders(token));
    if (response.statusCode < 200 || response.statusCode >= 300) throw _errorFor(response);
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as List;
    return data.cast<String>();
  }

  Future<List<MaterialEstudo>> getEstudos(String token, {String? categoria, String? q}) async {
    final uri = Uri.parse('$baseUrl/estudos').replace(queryParameters: {
      'categoria': ?categoria,
      'q': ?q,
    });
    final response = await http.get(uri, headers: _authHeaders(token));
    return _decodeList(response).map((e) => MaterialEstudo.fromJson(e)).toList();
  }

  Future<MaterialEstudo> createEstudo(
    String token, {
    required String categoria,
    required String titulo,
    required String conteudo,
    String? arquivoUrl,
    String? arquivoNome,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/estudos'),
      headers: _authHeaders(token),
      body: jsonEncode({
        'categoria': categoria,
        'titulo': titulo,
        'conteudo': conteudo,
        'arquivo_url': ?arquivoUrl,
        'arquivo_nome': ?arquivoNome,
      }),
    );
    return MaterialEstudo.fromJson(_decodeObject(response));
  }

  /// `arquivoUrl`/`arquivoNome` são sempre enviados literalmente (mesmo
  /// `null`), diferente dos demais campos — é assim que se remove um
  /// anexo já existente (omitir o campo faria o backend simplesmente
  /// ignorar a mudança, igual ao caso do `capitulo_id` em [updateUser]).
  Future<MaterialEstudo> updateEstudo(
    String token,
    String estudoId, {
    String? categoria,
    String? titulo,
    String? conteudo,
    String? arquivoUrl,
    String? arquivoNome,
  }) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/estudos/$estudoId'),
      headers: _authHeaders(token),
      body: jsonEncode({
        'categoria': ?categoria,
        'titulo': ?titulo,
        'conteudo': ?conteudo,
        'arquivo_url': arquivoUrl,
        'arquivo_nome': arquivoNome,
      }),
    );
    return MaterialEstudo.fromJson(_decodeObject(response));
  }

  Future<void> deleteEstudo(String token, String estudoId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/estudos/$estudoId'),
      headers: _authHeaders(token),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _errorFor(response);
    }
  }

  List<Map<String, dynamic>> _decodeList(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = jsonDecode(utf8.decode(response.bodyBytes)) as List;
      return data.cast<Map<String, dynamic>>();
    }
    throw _errorFor(response);
  }

  ApiException _errorFor(http.Response response) {
    String message = 'Erro ao comunicar com o servidor (${response.statusCode})';
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is Map && body['detail'] != null) {
        message = body['detail'].toString();
      }
    } catch (_) {
      // Mantém a mensagem genérica se o corpo não for JSON válido.
    }
    return ApiException(message, statusCode: response.statusCode);
  }
}

class LikeToggleResult {
  final int curtidasCount;
  final bool curtidoPorMim;

  LikeToggleResult({required this.curtidasCount, required this.curtidoPorMim});
}
