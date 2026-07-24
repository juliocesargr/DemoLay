import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/session/auth_session.dart';
import '../../core/theme/spacing.dart';
import '../admin/users_screen.dart';
import '../auth/login_screen.dart';
import '../auth/select_chapter_screen.dart';

/// Exibe os dados da conta do usuário conectado, com destaque para o tipo
/// de conta (`perfil_acesso`), conforme solicitado: ao clicar na conta, o
/// app deve informar que tipo de conta o usuário logado possui.
void showAccountInfo(BuildContext context) {
  final Usuario? user = AuthSession.instance.currentUser;
  if (user == null) return;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (context) => AccountInfoContent(user: user),
  );
}

class AccountInfoContent extends StatelessWidget {
  final Usuario user;

  const AccountInfoContent({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: CircleAvatar(
                radius: 40,
                backgroundImage:
                    user.fotoUrl != null ? NetworkImage(user.fotoUrl!) : null,
                child: user.fotoUrl == null ? const Icon(Icons.person, size: 40) : null,
              ),
            ),
            const SizedBox(height: AppSpacing.sm + 4),
            Text(
              user.nome,
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              user.email,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md + 4),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12.0),
              ),
              child: Row(
                children: [
                  Icon(Icons.verified_user,
                      color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: AppSpacing.sm + 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tipo de conta',
                          style: textTheme.labelMedium
                              ?.copyWith(color: Theme.of(context).colorScheme.primary),
                        ),
                        Text(
                          user.tipoContaDescricao,
                          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (user.nickname != null)
              _InfoRow(icon: Icons.alternate_email, label: 'Apelido', value: user.nickname!),
            _InfoRow(icon: Icons.badge_outlined, label: 'Cargo', value: user.cargo ?? '—'),
            _InfoRow(
                icon: Icons.location_city,
                label: 'Cidade/UF',
                value: [user.cidade, user.estado].whereType<String>().join(' - ').isEmpty
                    ? '—'
                    : [user.cidade, user.estado].whereType<String>().join(' - ')),
            _InfoRow(
                icon: Icons.badge, label: 'CID DeMolay', value: user.cidDemolay ?? '—'),
            _InfoRow(icon: Icons.circle, label: 'Status', value: user.status),
            if (user.perfilAcesso == 'admin') ...[
              const SizedBox(height: AppSpacing.md),
              FilledButton.tonalIcon(
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const UsersScreen()),
                  );
                },
                icon: const Icon(Icons.manage_accounts),
                label: const Text('Gerenciar usuários'),
              ),
            ],
            if (AuthSession.instance.precisaEscolherCapitulo) ...[
              const SizedBox(height: AppSpacing.sm),
              FilledButton.tonalIcon(
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SelectChapterScreen()),
                  );
                },
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Trocar capítulo'),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton.icon(
              onPressed: () {
                AuthSession.instance.logout();
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              },
              icon: const Icon(Icons.logout),
              label: const Text('Sair'),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey),
          const SizedBox(width: AppSpacing.sm + 4),
          Text(label, style: textTheme.bodyMedium?.copyWith(color: Colors.grey)),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
