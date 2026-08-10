import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/session/auth_session.dart';
import '../account/account_info_sheet.dart';
import '../account/perfil_screen.dart';
import '../chapter/chapter_screen.dart';
import '../estudos/estudos_screen.dart';
import '../events/events_screen.dart';
import '../feed/feed_screen.dart';
import '../finance/financeiro_screen.dart';
import '../network/network_screen.dart';
import '../notifications/notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  final ApiClient _api = ApiClient();
  late Future<int> _unreadFuture;

  /// A aba Estudos guarda conteúdo do Grau DeMolay (Nível 2) — quem ainda é
  /// só Iniciático (Nível 1) não a vê. Admin/Mestre sempre veem, já que
  /// gerenciam o conteúdo independente do próprio nível.
  bool get _podeVerEstudos {
    final usuario = AuthSession.instance.currentUser;
    if (usuario == null) return false;
    return usuario.perfilAcesso == 'admin' ||
        usuario.perfilAcesso == 'mestre_conselheiro' ||
        usuario.isDemolay;
  }

  /// Contas de mãe/pai/responsável (cadastradas só para acompanhar o
  /// financeiro de um filho vinculado) não são elas mesmas Demolays — só
  /// enxergam Conecta (Rolê) e Financeiro; o resto (Capítulo, Agenda,
  /// Network, Estudos, Perfil) fica fora de alcance.
  bool get _isResponsavel => AuthSession.instance.currentUser?.isResponsavel ?? false;

  late final List<Widget> _screens = _isResponsavel
      ? [const FeedScreen(), const FinanceiroScreen()]
      : [
          const FeedScreen(),
          const ChapterScreen(),
          const EventsScreen(),
          const NetworkScreen(),
          if (_podeVerEstudos) const EstudosScreen(),
          const FinanceiroScreen(),
          const PerfilScreen(),
        ];

  @override
  void initState() {
    super.initState();
    _unreadFuture = _api.getUnreadNotificationCount(AuthSession.instance.token!);
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
    );
    setState(() {
      _unreadFuture = _api.getUnreadNotificationCount(AuthSession.instance.token!);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Conecta DeMolay'),
        actions: [
          FutureBuilder<int>(
            future: _unreadFuture,
            builder: (context, snapshot) {
              final total = snapshot.data ?? 0;
              return IconButton(
                icon: Badge(
                  isLabelVisible: total > 0,
                  label: Text('$total'),
                  child: const Icon(Icons.notifications),
                ),
                tooltip: 'Notificações',
                onPressed: _openNotifications,
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.person),
            tooltip: 'Minha conta',
            onPressed: () => showAccountInfo(context),
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: _screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        // Com 5 abas e rótulos longos ("Conecta DeMolay"), mostrar todos os
        // rótulos ao mesmo tempo espreme demais em telas estreitas — só o
        // selecionado mostra o texto, os demais ficam só com o ícone.
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        onDestinationSelected: (int index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: _isResponsavel
            ? const <NavigationDestination>[
                NavigationDestination(
                  icon: Icon(Icons.groups_outlined),
                  selectedIcon: Icon(Icons.groups),
                  label: 'Conecta',
                ),
                NavigationDestination(
                  icon: Icon(Icons.attach_money_outlined),
                  selectedIcon: Icon(Icons.attach_money),
                  label: 'Financeiro',
                ),
              ]
            : <NavigationDestination>[
                const NavigationDestination(
                  icon: Icon(Icons.groups_outlined),
                  selectedIcon: Icon(Icons.groups),
                  label: 'Conecta',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.shield_outlined),
                  selectedIcon: Icon(Icons.shield),
                  label: 'Capítulo',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.calendar_today_outlined),
                  selectedIcon: Icon(Icons.calendar_today),
                  label: 'Agenda',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.handshake_outlined),
                  selectedIcon: Icon(Icons.handshake),
                  label: 'Network',
                ),
                if (_podeVerEstudos)
                  const NavigationDestination(
                    icon: Icon(Icons.menu_book_outlined),
                    selectedIcon: Icon(Icons.menu_book),
                    label: 'Estudos',
                  ),
                const NavigationDestination(
                  icon: Icon(Icons.attach_money_outlined),
                  selectedIcon: Icon(Icons.attach_money),
                  label: 'Financeiro',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: 'Perfil',
                ),
              ],
      ),
    );
  }
}
