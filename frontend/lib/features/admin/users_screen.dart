import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/session/auth_session.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/content_width.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import 'create_chapter_dialog.dart';
import 'create_user_dialog.dart';

class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersData {
  final List<Usuario> usuarios;
  final List<Capitulo> capitulos;

  _UsersData(this.usuarios, this.capitulos);
}

class _UsersScreenState extends State<UsersScreen> {
  final ApiClient _api = ApiClient();
  late Future<_UsersData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_UsersData> _load() async {
    final token = AuthSession.instance.token!;
    final results = await Future.wait([_api.getUsers(token), _api.listChapters(token)]);
    return _UsersData(results[0] as List<Usuario>, results[1] as List<Capitulo>);
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _openCreateUser(List<Capitulo> capitulos) async {
    if (capitulos.isEmpty) {
      final criar = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Nenhum capítulo cadastrado'),
          content: const Text('Cadastre um capítulo antes de criar usuários.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Criar capítulo'),
            ),
          ],
        ),
      );
      if (criar == true && mounted) {
        final capitulo = await showCreateChapterDialog(context);
        if (capitulo != null) await _refresh();
      }
      return;
    }

    final usuario = await showCreateUserDialog(context, capitulos);
    if (usuario != null) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gerenciar usuários')),
      floatingActionButton: FutureBuilder<_UsersData>(
        future: _future,
        builder: (context, snapshot) {
          return FloatingActionButton(
            onPressed: () => _openCreateUser(snapshot.data?.capitulos ?? []),
            tooltip: 'Novo usuário',
            child: const Icon(Icons.person_add),
          );
        },
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<_UsersData>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return ErrorState(error: snapshot.error!, onRetry: _refresh);
            }
            final usuarios = snapshot.data!.usuarios;
            if (usuarios.isEmpty) {
              return const EmptyState(
                icon: Icons.people_outline,
                message: 'Nenhum usuário cadastrado ainda. Toque em + para criar o primeiro.',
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
                itemCount: usuarios.length,
                itemBuilder: (context, index) {
                  final usuario = usuarios[index];
                  return Card(
                    margin: const EdgeInsets.only(bottom: AppSpacing.listGap),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundImage:
                            usuario.fotoUrl != null ? NetworkImage(usuario.fotoUrl!) : null,
                        child: usuario.fotoUrl == null ? const Icon(Icons.person) : null,
                      ),
                      title: Text(usuario.nome, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(usuario.email, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: Chip(
                        label: Text(
                          usuario.tipoContaDescricao,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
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
