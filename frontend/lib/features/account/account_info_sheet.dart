import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/session/auth_session.dart';
import '../admin/users_screen.dart';
import '../auth/login_screen.dart';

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
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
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
            const SizedBox(height: 12),
            Text(
              user.nome,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              user.email,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12.0),
              ),
              child: Row(
                children: [
                  Icon(Icons.verified_user,
                      color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tipo de conta',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        Text(
                          user.tipoContaDescricao,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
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
              const SizedBox(height: 16),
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
            const SizedBox(height: 24),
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey),
          const SizedBox(width: 12),
          Text(label, style: const TextStyle(color: Colors.grey)),
          const Spacer(),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
