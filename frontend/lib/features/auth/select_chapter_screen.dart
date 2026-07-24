import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/session/auth_session.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/content_width.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../admin/create_chapter_dialog.dart';
import '../home/home_screen.dart';

/// Tela exibida para administradores sem capítulo fixo (a conta principal):
/// logo após o login, ou a qualquer momento pelo menu da conta ("Trocar
/// capítulo"). Ao escolher um capítulo, substitui toda a pilha de
/// navegação por uma HomeScreen nova, garantindo que todas as abas
/// recarreguem com o capítulo recém-selecionado.
class SelectChapterScreen extends StatefulWidget {
  const SelectChapterScreen({super.key});

  @override
  State<SelectChapterScreen> createState() => _SelectChapterScreenState();
}

class _SelectChapterScreenState extends State<SelectChapterScreen> {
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

  void _select(Capitulo capitulo) {
    AuthSession.instance.selectCapitulo(capitulo.id);
    // Substitui toda a pilha por uma HomeScreen nova para garantir que
    // todas as abas (Financeiro, Capítulo, Eventos) recarreguem os dados
    // do capítulo recém-selecionado, mesmo que essa tela tenha sido aberta
    // a partir do meio da navegação (ex.: "Trocar capítulo").
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Selecione o capítulo')),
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
              return ErrorState(error: snapshot.error!, onRetry: _refresh);
            }
            final capitulos = snapshot.data ?? [];
            if (capitulos.isEmpty) {
              return const EmptyState(
                icon: Icons.shield_outlined,
                message: 'Nenhum capítulo cadastrado ainda. Toque no botão + para criar o primeiro.',
              );
            }
            return ContentWidth(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.fabClearance,
                ),
                itemCount: capitulos.length,
                itemBuilder: (context, index) {
                  final capitulo = capitulos[index];
                  return Card(
                    margin: const EdgeInsets.only(bottom: AppSpacing.listGap),
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.shield)),
                      title: Text('${capitulo.nome} nº ${capitulo.numero}'),
                      subtitle: Text('${capitulo.cidade} - ${capitulo.estado}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _select(capitulo),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
