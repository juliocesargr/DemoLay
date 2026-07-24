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

/// Tela exibida sempre logo após o login (e a qualquer momento, para o
/// admin sem capítulo fixo, pelo menu da conta em "Trocar capítulo"): quem
/// já tem um capítulo fixo na conta (membro, mestre, admin vinculado) vê
/// apenas o próprio capítulo, como uma confirmação de acesso; só o admin
/// sem capítulo fixo escolhe entre todos os capítulos cadastrados. Ao
/// escolher, substitui toda a pilha de navegação por uma HomeScreen nova,
/// garantindo que todas as abas recarreguem com o capítulo selecionado.
class SelectChapterScreen extends StatefulWidget {
  const SelectChapterScreen({super.key});

  @override
  State<SelectChapterScreen> createState() => _SelectChapterScreenState();
}

class _SelectChapterScreenState extends State<SelectChapterScreen> {
  final ApiClient _api = ApiClient();
  late Future<List<Capitulo>> _future;

  bool get _temCapituloFixo => AuthSession.instance.currentUser?.capituloId != null;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Capitulo>> _load() async {
    final token = AuthSession.instance.token!;
    if (_temCapituloFixo) {
      // Membros/mestres/admins já vinculados só têm o próprio capítulo como
      // opção — o backend ignora qualquer outra escolha para esses perfis.
      final capitulo = await _api.getChapter(token);
      return [capitulo];
    }
    return _api.listChapters(token);
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _openCreateChapter() async {
    final capitulo = await showCreateChapterDialog(context);
    if (capitulo != null) await _refresh();
  }

  void _select(Capitulo capitulo) {
    AuthSession.instance.selectCapitulo(capitulo.id);
    // Substitui toda a pilha por uma HomeScreen nova para garantir que
    // todas as abas (Financeiro, Capítulo, Eventos) recarreguem com o
    // capítulo recém-selecionado, mesmo que essa tela tenha sido aberta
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
      floatingActionButton: _temCapituloFixo
          ? null
          : FloatingActionButton(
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
