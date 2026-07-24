import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/session/auth_session.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/content_width.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/section_title.dart';
import 'edit_chapter_dialog.dart';

class ChapterScreen extends StatelessWidget {
  const ChapterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Membros/mestres sempre usam o próprio capítulo; administradores sem
    // capítulo fixo usam o capítulo escolhido na tela inicial de sessão
    // (ver AuthSession.effectiveCapituloId / SelectChapterScreen).
    final capituloId = AuthSession.instance.effectiveCapituloId;
    if (capituloId == null) {
      return const Center(child: Text('Nenhum capítulo selecionado.'));
    }
    return ChapterDetailView(capituloId: capituloId);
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
              return ErrorState(error: snapshot.error!, onRetry: _refresh);
            }
            final chapter = snapshot.data!.capitulo;
            final membros = snapshot.data!.membros;

            return SingleChildScrollView(
              child: ContentWidth(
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
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.md,
                        AppSpacing.md,
                        AppSpacing.fabClearance,
                      ),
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
                              const SizedBox(width: AppSpacing.sm),
                              Flexible(
                                child: Text(
                                  '${chapter.cidade} - ${chapter.estado}',
                                  style: const TextStyle(color: Colors.grey),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          const SectionTitle('História'),
                          const SizedBox(height: AppSpacing.sm),
                          Text(chapter.historia ?? 'Sem histórico cadastrado.'),
                          if (chapter.contatos != null) ...[
                            const SizedBox(height: AppSpacing.md),
                            const SectionTitle('Contatos'),
                            const SizedBox(height: AppSpacing.sm),
                            Text(chapter.contatos!),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          const SectionTitle('Diretoria e Membros'),
                          const SizedBox(height: AppSpacing.sm),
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
                                  title: Text(member.nome, maxLines: 1, overflow: TextOverflow.ellipsis),
                                  subtitle: Text(member.cargo ?? member.tipoContaDescricao,
                                      maxLines: 1, overflow: TextOverflow.ellipsis),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
