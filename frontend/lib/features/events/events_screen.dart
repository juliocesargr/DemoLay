import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/session/auth_session.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/content_width.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import 'create_event_dialog.dart';

class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final GlobalKey<_AgendaTabState> _agendaKey = GlobalKey<_AgendaTabState>();

  bool get _podeAprovar =>
      const {'admin', 'mestre_conselheiro'}.contains(AuthSession.instance.currentUser?.perfilAcesso);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _podeAprovar ? 3 : 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _openCreateEvent() async {
    final api = ApiClient();
    List<Usuario> membros;
    try {
      membros = await api.getUsers(AuthSession.instance.token!);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro ao carregar membros: $e')));
      }
      return;
    }
    if (!mounted) return;

    final evento = await showCreateEventDialog(context, membros);
    if (evento == null) return;
    _agendaKey.currentState?.refresh();

    if (!mounted) return;
    if (evento.isAprovado) {
      await _askToPublish(evento);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Evento enviado para aprovação do Mestre Conselheiro.'),
      ));
    }
  }

  Future<void> _askToPublish(Evento evento) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Publicar evento?'),
        content: const Text('Deseja publicar este evento no feed do Rolê DeMolay?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Agora não')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Publicar')),
        ],
      ),
    );

    if (confirmar == true) {
      try {
        await ApiClient().publishEventToFeed(AuthSession.instance.token!, evento.id);
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Evento publicado no Rolê DeMolay!')));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('Erro ao publicar: $e')));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: _openCreateEvent,
        tooltip: 'Novo evento',
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            elevation: 1,
            child: TabBar(
              controller: _tabController,
              tabs: [
                const Tab(text: 'Agenda'),
                const Tab(text: 'Minhas'),
                if (_podeAprovar) const Tab(text: 'Aprovações'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _AgendaTab(key: _agendaKey),
                const _MyEventsTab(),
                if (_podeAprovar) const _PendingApprovalTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Widgets compartilhados
// ---------------------------------------------------------------------------

const Map<String, String> tiposEvento = {
  'reuniao_ordinaria': 'Reunião Ordinária',
  'beneficente': 'Ação Beneficente',
  'congresso': 'Congresso',
  'social': 'Evento Social',
};

IconData _iconeTipo(String tipo) {
  switch (tipo) {
    case 'reuniao_ordinaria':
      return Icons.gavel;
    case 'beneficente':
      return Icons.volunteer_activism;
    case 'congresso':
      return Icons.groups;
    default:
      return Icons.event;
  }
}

Color _corStatus(BuildContext context, String status) {
  final colors = context.statusColors;
  switch (status) {
    case 'aprovado':
      return colors.success;
    case 'rejeitado':
      return colors.danger;
    default:
      return colors.warning;
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final cor = _corStatus(context, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: cor.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
      child: Text(
        statusEventoLabel(status),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: cor, fontWeight: FontWeight.bold),
      ),
    );
  }
}

/// Padding de lista padrão usado em todas as abas desta tela.
const _listPadding = EdgeInsets.fromLTRB(
  AppSpacing.md,
  AppSpacing.md,
  AppSpacing.md,
  AppSpacing.fabClearance,
);

// ---------------------------------------------------------------------------
// Aba: Agenda (eventos aprovados)
// ---------------------------------------------------------------------------

class _AgendaTab extends StatefulWidget {
  const _AgendaTab({super.key});

  @override
  State<_AgendaTab> createState() => _AgendaTabState();
}

class _AgendaTabState extends State<_AgendaTab> {
  final ApiClient _api = ApiClient();
  late Future<List<Evento>> _eventsFuture;
  final Map<String, bool> _attendance = {};

  @override
  void initState() {
    super.initState();
    _eventsFuture = _api.getEvents(AuthSession.instance.token!);
  }

  void refresh() {
    setState(() => _eventsFuture = _api.getEvents(AuthSession.instance.token!));
  }

  Future<void> _refresh() async {
    refresh();
    await _eventsFuture;
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<List<Evento>>(
        future: _eventsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorState(error: snapshot.error!, onRetry: _refresh);
          }
          final events = snapshot.data ?? [];
          if (events.isEmpty) {
            return const EmptyState(
              icon: Icons.event_busy,
              message: 'Nenhum evento agendado ainda.',
            );
          }
          return ContentWidth(
            child: ListView.builder(
              padding: _listPadding,
              itemCount: events.length,
              itemBuilder: (context, index) => _buildEventCard(context, events[index]),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEventCard(BuildContext context, Evento event) {
    final DateFormat dateFormatter = DateFormat('dd/MM/yyyy');
    final DateFormat timeFormatter = DateFormat('HH:mm');
    final bool isConfirmed = _attendance[event.id] ?? false;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.listGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Icon(_iconeTipo(event.tipo), color: Theme.of(context).colorScheme.primary),
            ),
            title: Text(event.titulo, style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            subtitle: Text(
              '${tiposEvento[event.tipo] ?? event.tipo} • Responsável: ${event.organizador.nome}',
              style: textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.calendar_today, size: 16),
                    const SizedBox(width: AppSpacing.sm),
                    Text('${dateFormatter.format(event.data)} às ${timeFormatter.format(event.dataHora)}'),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    const Icon(Icons.location_on, size: 16),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(child: Text(event.local, overflow: TextOverflow.ellipsis)),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm + 4),
                Text(event.descricao),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (event.limiteParticipantes != null)
                      Text(
                        'Limite: ${event.limiteParticipantes} participantes',
                        style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold, color: Colors.grey),
                      ),
                    FilledButton.icon(
                      onPressed: () {
                        setState(() {
                          _attendance[event.id] = !isConfirmed;
                        });
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            isConfirmed ? context.statusColors.success : Theme.of(context).colorScheme.primary,
                      ),
                      icon: Icon(isConfirmed ? Icons.check : Icons.person_add),
                      label: Text(isConfirmed ? 'Confirmado' : 'Confirmar Presença'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Aba: Meus eventos (qualquer status)
// ---------------------------------------------------------------------------

class _MyEventsTab extends StatefulWidget {
  const _MyEventsTab();

  @override
  State<_MyEventsTab> createState() => _MyEventsTabState();
}

class _MyEventsTabState extends State<_MyEventsTab> {
  final ApiClient _api = ApiClient();
  late Future<List<Evento>> _future;

  @override
  void initState() {
    super.initState();
    _future = _api.getMyEvents(AuthSession.instance.token!);
  }

  Future<void> _refresh() async {
    setState(() => _future = _api.getMyEvents(AuthSession.instance.token!));
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<List<Evento>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorState(error: snapshot.error!, onRetry: _refresh);
          }
          final events = snapshot.data ?? [];
          if (events.isEmpty) {
            return const EmptyState(
              icon: Icons.event_note_outlined,
              message: 'Você ainda não criou nenhum evento.',
            );
          }
          final formatter = DateFormat('dd/MM/yyyy HH:mm');
          return ContentWidth(
            child: ListView.builder(
              padding: _listPadding,
              itemCount: events.length,
              itemBuilder: (context, index) {
                final event = events[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.listGap),
                  child: ListTile(
                    leading: Icon(_iconeTipo(event.tipo)),
                    title: Text(event.titulo, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                      '${formatter.format(event.dataHora)}${event.motivoRejeicao != null ? '\nMotivo: ${event.motivoRejeicao}' : ''}',
                    ),
                    isThreeLine: event.motivoRejeicao != null,
                    trailing: _StatusBadge(status: event.status),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Aba: Aprovações pendentes (Mestre Conselheiro / Admin)
// ---------------------------------------------------------------------------

class _PendingApprovalTab extends StatefulWidget {
  const _PendingApprovalTab();

  @override
  State<_PendingApprovalTab> createState() => _PendingApprovalTabState();
}

class _PendingApprovalTabState extends State<_PendingApprovalTab> {
  final ApiClient _api = ApiClient();
  late Future<List<Evento>> _future;

  @override
  void initState() {
    super.initState();
    _future = _api.getPendingEvents(AuthSession.instance.token!);
  }

  Future<void> _refresh() async {
    setState(() => _future = _api.getPendingEvents(AuthSession.instance.token!));
    await _future;
  }

  Future<void> _approve(Evento evento) async {
    try {
      await _api.approveEvent(AuthSession.instance.token!, evento.id);
      await _refresh();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
    }
  }

  Future<void> _reject(Evento evento) async {
    final motivoController = TextEditingController();
    final motivo = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rejeitar evento'),
        content: TextField(
          controller: motivoController,
          decoration: const InputDecoration(labelText: 'Motivo (opcional)', border: OutlineInputBorder()),
          maxLines: 3,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.statusColors.danger),
            onPressed: () => Navigator.of(context).pop(motivoController.text.trim()),
            child: const Text('Rejeitar'),
          ),
        ],
      ),
    );
    if (motivo == null) return;

    try {
      await _api.rejectEvent(AuthSession.instance.token!, evento.id, motivo: motivo.isEmpty ? null : motivo);
      await _refresh();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<List<Evento>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorState(error: snapshot.error!, onRetry: _refresh);
          }
          final events = snapshot.data ?? [];
          if (events.isEmpty) {
            return const EmptyState(
              icon: Icons.task_alt,
              message: 'Nenhum evento aguardando aprovação.',
            );
          }
          final formatter = DateFormat('dd/MM/yyyy HH:mm');
          return ContentWidth(
            child: ListView.builder(
              padding: _listPadding,
              itemCount: events.length,
              itemBuilder: (context, index) {
                final event = events[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.listGap),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.titulo,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Criado por ${event.organizador.nome} • ${formatter.format(event.dataHora)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(event.descricao),
                        const SizedBox(height: AppSpacing.sm + 4),
                        Wrap(
                          alignment: WrapAlignment.end,
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _reject(event),
                              icon: const Icon(Icons.close, size: 18),
                              label: const Text('Rejeitar'),
                            ),
                            FilledButton.icon(
                              onPressed: () => _approve(event),
                              icon: const Icon(Icons.check, size: 18),
                              label: const Text('Aprovar'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
