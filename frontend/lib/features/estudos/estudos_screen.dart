import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/session/auth_session.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/content_width.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import 'create_estudo_dialog.dart';

/// Aba Estudos: conteúdo educativo sobre a Ordem DeMolay (Preceitos
/// Cardeais, graus, história, liderança), publicado pelo Mestre
/// Conselheiro/admin para os membros consultarem.
class EstudosScreen extends StatefulWidget {
  const EstudosScreen({super.key});

  @override
  State<EstudosScreen> createState() => _EstudosScreenState();
}

class _EstudosScreenState extends State<EstudosScreen> {
  final ApiClient _api = ApiClient();
  late Future<List<String>> _categoriasFuture;
  late Future<List<MaterialEstudo>> _future;
  String? _categoria;
  final _buscaController = TextEditingController();

  bool get _podeGerenciar {
    final perfil = AuthSession.instance.currentUser?.perfilAcesso;
    return perfil == 'admin' || perfil == 'mestre_conselheiro';
  }

  @override
  void initState() {
    super.initState();
    _categoriasFuture = _api.getEstudoCategories(AuthSession.instance.token!);
    _future = _load();
  }

  Future<List<MaterialEstudo>> _load() {
    return _api.getEstudos(
      AuthSession.instance.token!,
      categoria: _categoria,
      q: _buscaController.text.trim().isEmpty ? null : _buscaController.text.trim(),
    );
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _novoMaterial() async {
    final categorias = await _categoriasFuture;
    if (!mounted) return;
    final criado = await showCreateEstudoDialog(context, categorias);
    if (criado != null) await _refresh();
  }

  Future<void> _abrirDetalhe(MaterialEstudo estudo) async {
    final categorias = await _categoriasFuture;
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _EstudoDetailScreen(estudo: estudo, categorias: categorias, podeGerenciar: _podeGerenciar),
      ),
    );
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      floatingActionButton: _podeGerenciar
          ? FloatingActionButton(
              onPressed: _novoMaterial,
              tooltip: 'Novo material de estudo',
              child: const Icon(Icons.add),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.sm),
                child: TextField(
                  controller: _buscaController,
                  decoration: InputDecoration(
                    hintText: 'Buscar por título ou conteúdo...',
                    prefixIcon: const Icon(Icons.search),
                    border: const OutlineInputBorder(),
                    isDense: true,
                    suffixIcon: _buscaController.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _buscaController.clear();
                              _refresh();
                            },
                          ),
                  ),
                  onSubmitted: (_) => _refresh(),
                ),
              ),
              FutureBuilder<List<String>>(
                future: _categoriasFuture,
                builder: (context, snapshot) {
                  final categorias = snapshot.data ?? const [];
                  if (categorias.isEmpty) return const SizedBox.shrink();
                  return SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.sm),
                          child: ChoiceChip(
                            label: const Text('Todas'),
                            selected: _categoria == null,
                            onSelected: (_) => setState(() {
                              _categoria = null;
                              _future = _load();
                            }),
                          ),
                        ),
                        for (final c in categorias)
                          Padding(
                            padding: const EdgeInsets.only(right: AppSpacing.sm),
                            child: ChoiceChip(
                              label: Text(c),
                              selected: _categoria == c,
                              onSelected: (_) => setState(() {
                                _categoria = c;
                                _future = _load();
                              }),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: FutureBuilder<List<MaterialEstudo>>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return ErrorState(error: snapshot.error!, onRetry: _refresh);
                    }
                    final estudos = snapshot.data ?? [];
                    if (estudos.isEmpty) {
                      return EmptyState(
                        icon: Icons.menu_book_outlined,
                        message: _podeGerenciar
                            ? 'Nenhum material ainda. Toque em + para publicar o primeiro.'
                            : 'Nenhum material de estudo publicado ainda.',
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        0,
                        AppSpacing.md,
                        AppSpacing.fabClearance,
                      ),
                      itemCount: estudos.length,
                      itemBuilder: (context, index) {
                        final estudo = estudos[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: AppSpacing.listGap),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                              child: Icon(Icons.menu_book_outlined, color: Theme.of(context).colorScheme.primary),
                            ),
                            title: Text(estudo.titulo, style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text(
                              '${estudo.categoria} • ${estudo.autor.nome}',
                              style: textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: estudo.arquivoUrl != null
                                ? const Icon(Icons.attach_file, size: 18, color: Colors.grey)
                                : null,
                            onTap: () => _abrirDetalhe(estudo),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _buscaController.dispose();
    super.dispose();
  }
}

class _EstudoDetailScreen extends StatefulWidget {
  final MaterialEstudo estudo;
  final List<String> categorias;
  final bool podeGerenciar;

  const _EstudoDetailScreen({required this.estudo, required this.categorias, required this.podeGerenciar});

  @override
  State<_EstudoDetailScreen> createState() => _EstudoDetailScreenState();
}

class _EstudoDetailScreenState extends State<_EstudoDetailScreen> {
  final ApiClient _api = ApiClient();
  late MaterialEstudo _estudo = widget.estudo;
  bool _excluido = false;

  Future<void> _editar() async {
    final atualizado = await showCreateEstudoDialog(context, widget.categorias, estudo: _estudo);
    if (atualizado != null && mounted) setState(() => _estudo = atualizado);
  }

  Future<void> _excluir() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir material?'),
        content: Text('Tem certeza que deseja excluir "${_estudo.titulo}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    try {
      await _api.deleteEstudo(AuthSession.instance.token!, _estudo.id);
      _excluido = true;
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
    }
  }

  Future<void> _abrirAnexo() async {
    final url = _estudo.arquivoUrl;
    if (url == null) return;
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível abrir o arquivo')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = DateFormat('dd/MM/yyyy');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Material de estudo'),
        actions: widget.podeGerenciar && !_excluido
            ? [
                IconButton(icon: const Icon(Icons.edit_outlined), tooltip: 'Editar', onPressed: _editar),
                IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Excluir', onPressed: _excluir),
              ]
            : null,
      ),
      body: ContentWidth(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Chip(label: Text(_estudo.categoria)),
              const SizedBox(height: AppSpacing.sm),
              Text(_estudo.titulo, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(
                'Por ${_estudo.autor.nome} • ${f.format(_estudo.atualizadoEm)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (_estudo.arquivoUrl != null) ...[
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: _abrirAnexo,
                  icon: const Icon(Icons.attach_file),
                  label: Text(_estudo.arquivoNome ?? 'Baixar anexo', overflow: TextOverflow.ellipsis),
                ),
              ],
              const Divider(height: AppSpacing.lg),
              Text(_estudo.conteudo, style: Theme.of(context).textTheme.bodyLarge),
            ],
          ),
        ),
      ),
    );
  }
}
