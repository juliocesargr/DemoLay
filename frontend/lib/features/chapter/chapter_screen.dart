import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/session/auth_session.dart';
import '../../core/widgets/error_state.dart';
import '../admin/create_chapter_dialog.dart';
import 'edit_chapter_dialog.dart';

class ChapterScreen extends StatelessWidget {
  const ChapterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ownCapituloId = AuthSession.instance.currentUser?.capituloId;
    if (ownCapituloId != null) {
      return ChapterDetailView(capituloId: ownCapituloId);
    }
    // Só administradores ficam sem capítulo fixo (a conta principal
    // supervisiona todos). Nesse caso mostramos a lista de capítulos com
    // opção de criar um novo, em vez de uma tela vazia.
    return const _ChapterPicker();
  }
}

class _ChapterPicker extends StatefulWidget {
  const _ChapterPicker();

  @override
  State<_ChapterPicker> createState() => _ChapterPickerState();
}

class _ChapterPickerState extends State<_ChapterPicker> {
  final ApiClient _api = ApiClient();
  late Future<List<Capitulo>> _future;

  @override
  void initState() {
    super.initState();
    _future = _api.listChapters(AuthSession.instance.token!);
  }

  Future<void> _refresh() async {
    setState(() => _future = _api.listChapters(AuthSession.instance.token!));
    await _future;
  }

  Future<void> _openCreateChapter() async {
    final capitulo = await showCreateChapterDialog(context);
    if (capitulo != null) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: _openCreateChapter,
        tooltip: 'Novo capítulo',
        child: const Icon(Icons.add),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<Capitulo>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return ListView(
                children: [const SizedBox(height: 120), ErrorState(error: snapshot.error!, onRetry: _refresh)],
              );
            }
            final capitulos = snapshot.data ?? [];
            if (capitulos.isEmpty) {
              return ListView(
                children: [
                  const SizedBox(height: 100),
                  const Icon(Icons.shield_outlined, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        'Nenhum capítulo cadastrado ainda. Toque no botão + para criar o primeiro.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
              itemCount: capitulos.length,
              itemBuilder: (context, index) {
                final capitulo = capitulos[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8.0),
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.shield)),
                    title: Text('${capitulo.nome} nº ${capitulo.numero}'),
                    subtitle: Text('${capitulo.cidade} - ${capitulo.estado}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => Scaffold(
                            appBar: AppBar(title: Text(capitulo.nome)),
                            body: ChapterDetailView(capituloId: capitulo.id),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class ChapterDetailView extends StatefulWidget {
  final String capituloId;

  const ChapterDetailView({super.key, required this.capituloId});

  @override
  State<ChapterDetailView> createState() => _ChapterDetailViewState();
}

class _ChapterData {
  final Capitulo capitulo;
  final List<Usuario> membros;

  _ChapterData(this.capitulo, this.membros);
}

class _ChapterDetailViewState extends State<ChapterDetailView> {
  final ApiClient _api = ApiClient();
  late Future<_ChapterData> _chapterFuture;

  bool get _podeEditar {
    final user = AuthSession.instance.currentUser;
    return user != null &&
        (user.perfilAcesso == 'admin' ||
            (user.perfilAcesso == 'mestre_conselheiro' && user.capituloId == widget.capituloId));
  }

  @override
  void initState() {
    super.initState();
    _chapterFuture = _loadChapter();
  }

  Future<_ChapterData> _loadChapter() async {
    final token = AuthSession.instance.token!;
    final isOwnChapter = AuthSession.instance.currentUser?.capituloId == widget.capituloId;
    final results = await Future.wait([
      _api.getChapter(token, capituloId: isOwnChapter ? null : widget.capituloId),
      _api.getUsers(token, capituloId: isOwnChapter ? null : widget.capituloId),
    ]);
    return _ChapterData(results[0] as Capitulo, results[1] as List<Usuario>);
  }

  Future<void> _refresh() async {
    setState(() => _chapterFuture = _loadChapter());
    await _chapterFuture;
  }

  Future<void> _openEdit(Capitulo capitulo) async {
    final updated = await showEditChapterDialog(context, capitulo);
    if (updated != null) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: _podeEditar
          ? FutureBuilder<_ChapterData>(
              future: _chapterFuture,
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const SizedBox.shrink();
                return FloatingActionButton(
                  onPressed: () => _openEdit(snapshot.data!.capitulo),
                  tooltip: 'Editar capítulo',
                  child: const Icon(Icons.edit),
                );
              },
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<_ChapterData>(
          future: _chapterFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return ListView(
                children: [
                  const SizedBox(height: 120),
                  ErrorState(error: snapshot.error!, onRetry: _refresh),
                ],
              );
            }
            final chapter = snapshot.data!.capitulo;
            final membros = snapshot.data!.membros;

            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 150,
                    color: Theme.of(context).colorScheme.primary,
                    child: const Center(
                      child: Icon(Icons.shield, size: 80, color: Colors.white),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${chapter.nome} nº ${chapter.numero}',
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Row(
                          children: [
                            const Icon(Icons.location_city, size: 16, color: Colors.grey),
                            const SizedBox(width: 8),
                            Text('${chapter.cidade} - ${chapter.estado}',
                                style: const TextStyle(color: Colors.grey)),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'História',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                        const SizedBox(height: 8),
                        Text(chapter.historia ?? 'Sem histórico cadastrado.'),
                        if (chapter.contatos != null) ...[
                          const SizedBox(height: 16),
                          const Text(
                            'Contatos',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                          ),
                          const SizedBox(height: 8),
                          Text(chapter.contatos!),
                        ],
                        const SizedBox(height: 24),
                        const Text(
                          'Diretoria e Membros',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                        const SizedBox(height: 8),
                        if (membros.isEmpty)
                          const Text('Nenhum membro cadastrado neste capítulo ainda.')
                        else
                          ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: membros.length,
                            itemBuilder: (context, index) {
                              final member = membros[index];
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  backgroundImage:
                                      member.fotoUrl != null ? NetworkImage(member.fotoUrl!) : null,
                                  child: member.fotoUrl == null ? const Icon(Icons.person) : null,
                                ),
                                title: Text(member.nome),
                                subtitle: Text(member.cargo ?? member.tipoContaDescricao),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
