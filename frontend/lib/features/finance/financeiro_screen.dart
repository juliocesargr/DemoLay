import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/session/auth_session.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/content_width.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import 'create_finance_entry_dialog.dart';
import 'gerar_parcelas_dialog.dart';

class FinanceiroScreen extends StatefulWidget {
  const FinanceiroScreen({super.key});

  @override
  State<FinanceiroScreen> createState() => _FinanceiroScreenState();
}

class _FinanceiroScreenState extends State<FinanceiroScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  /// O módulo financeiro (lançamentos, geração de mensalidades, dashboard)
  /// é restrito a administradores. Membros/mestres continuam vendo só suas
  /// próprias mensalidades, na aba "Minhas Mensalidades".
  bool get _isAdmin => AuthSession.instance.currentUser?.perfilAcesso == 'admin';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _isAdmin ? 3 : 1, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _isAdmin
        ? const [
            Tab(text: 'Lançamentos'),
            Tab(text: 'Dashboard'),
            Tab(text: 'Minhas Mensalidades'),
          ]
        : const [Tab(text: 'Minhas Mensalidades')];
    final views = _isAdmin
        ? const [_LancamentosTab(), _DashboardTab(), _MensalidadesTab()]
        : const [_MensalidadesTab()];

    return Column(
      children: [
        Material(
          color: Theme.of(context).colorScheme.surface,
          elevation: 1,
          child: TabBar(
            controller: _tabController,
            tabs: tabs,
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: views,
          ),
        ),
      ],
    );
  }
}

/// Padding de lista padrão usado nas duas abas desta tela.
const _listPadding = EdgeInsets.fromLTRB(
  AppSpacing.md,
  AppSpacing.md,
  AppSpacing.md,
  AppSpacing.fabClearance,
);

// ---------------------------------------------------------------------------
// Aba de lançamentos (receitas/despesas do capítulo)
// ---------------------------------------------------------------------------

class _LancamentosTab extends StatefulWidget {
  const _LancamentosTab();

  @override
  State<_LancamentosTab> createState() => _LancamentosTabState();
}

class _FinanceData {
  final List<LancamentoFinanceiro> entries;
  final FinanceSummary summary;
  final List<Evento> eventos;
  final List<Capitulo> capitulos;
  final List<Usuario> membros;

  _FinanceData(this.entries, this.summary, this.eventos, this.capitulos, this.membros);
}

class _LancamentosTabState extends State<_LancamentosTab> {
  final ApiClient _api = ApiClient();
  late Future<_FinanceData> _future;

  String? _filtroTipo;
  String? _filtroStatus;

  /// Não nulo para membros/mestres (o próprio capítulo). Para admins sem
  /// capítulo fixo, começa nulo e é preenchido com o primeiro capítulo da
  /// lista assim que ela carrega, com um seletor para trocar.
  String? _capituloId;
  bool get _isAdminSemCapitulo => AuthSession.instance.currentUser?.capituloId == null;

  @override
  void initState() {
    super.initState();
    _capituloId = AuthSession.instance.currentUser?.capituloId;
    _future = _load();
  }

  Future<_FinanceData> _load() async {
    final token = AuthSession.instance.token!;
    final capitulos = _isAdminSemCapitulo ? await _api.listChapters(token) : const <Capitulo>[];
    if (_isAdminSemCapitulo && _capituloId == null && capitulos.isNotEmpty) {
      _capituloId = capitulos.first.id;
    }

    if (_capituloId == null) {
      // Admin sem nenhum capítulo cadastrado ainda: não há o que buscar.
      return _FinanceData(
        const [],
        FinanceSummary(totalReceitas: 0, totalDespesas: 0, saldo: 0, totalAPagar: 0, totalAReceber: 0),
        const [],
        capitulos,
        const [],
      );
    }

    final results = await Future.wait([
      _api.getFinanceEntries(token, capituloId: _capituloId, tipo: _filtroTipo, status: _filtroStatus),
      _api.getFinanceSummary(token, capituloId: _capituloId),
      _api.getEvents(token),
      _api.getUsers(token, capituloId: _capituloId),
    ]);
    return _FinanceData(
      results[0] as List<LancamentoFinanceiro>,
      results[1] as FinanceSummary,
      results[2] as List<Evento>,
      capitulos,
      results[3] as List<Usuario>,
    );
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  void _selectCapitulo(String? capituloId) {
    setState(() {
      _capituloId = capituloId;
      _future = _load();
    });
  }

  Future<void> _openCreateEntry(List<Evento> eventos, List<Usuario> membros) async {
    final entry = await showCreateFinanceEntryDialog(context, eventos, capituloId: _capituloId, membros: membros);
    if (entry != null) await _refresh();
  }

  Future<void> _openGerarParcelas(List<Usuario> membros) async {
    final parcelas = await showGerarParcelasDialog(context, membros, capituloId: _capituloId);
    if (parcelas != null) await _refresh();
  }

  Future<void> _showFabMenu(BuildContext context, _FinanceData data) async {
    final escolha = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Novo lançamento'),
              onTap: () => Navigator.of(context).pop('lancamento'),
            ),
            ListTile(
              leading: const Icon(Icons.event_repeat),
              title: const Text('Gerar mensalidades'),
              subtitle: const Text('Cria várias parcelas de mensalidade para um membro'),
              onTap: () => Navigator.of(context).pop('parcelas'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || escolha == null) return;
    if (escolha == 'lancamento') {
      await _openCreateEntry(data.eventos, data.membros);
    } else if (escolha == 'parcelas') {
      await _openGerarParcelas(data.membros);
    }
  }

  Future<void> _markAs(LancamentoFinanceiro entry, String status) async {
    try {
      await _api.updateFinanceEntryStatus(AuthSession.instance.token!, entry.id, status);
      await _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _delete(LancamentoFinanceiro entry) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir lançamento?'),
        content: Text('Tem certeza que deseja excluir "${entry.descricao}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.statusColors.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;

    try {
      await _api.deleteFinanceEntry(AuthSession.instance.token!, entry.id);
      await _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _openReceipt(LancamentoFinanceiro entry) async {
    final url = _api.receiptUrl(AuthSession.instance.token!, entry.id);
    final uri = Uri.parse(url);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Não foi possível abrir o recibo')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_FinanceData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return ErrorState(error: snapshot.error!, onRetry: _refresh);
        }
        final data = snapshot.data!;

        if (_isAdminSemCapitulo && data.capitulos.isEmpty) {
          return const EmptyState(
            icon: Icons.attach_money,
            message:
                'Nenhum capítulo cadastrado ainda. Crie um capítulo na aba Capítulo para começar a lançar receitas e despesas.',
          );
        }

        return Scaffold(
          floatingActionButton: FloatingActionButton(
            onPressed: () => _showFabMenu(context, data),
            tooltip: 'Novo',
            child: const Icon(Icons.add),
          ),
          body: RefreshIndicator(
            onRefresh: _refresh,
            child: ContentWidth(
              child: ListView(
                padding: _listPadding,
                children: [
                  if (_isAdminSemCapitulo) ...[
                    DropdownButtonFormField<String>(
                      initialValue: _capituloId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Capítulo',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.shield_outlined),
                      ),
                      items: data.capitulos
                          .map((c) => DropdownMenuItem(
                              value: c.id,
                              child: Text('${c.nome} nº ${c.numero}', overflow: TextOverflow.ellipsis)))
                          .toList(),
                      onChanged: _selectCapitulo,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  _buildSummaryCard(context, data.summary),
                  const SizedBox(height: AppSpacing.md),
                  _buildFilters(),
                  const SizedBox(height: AppSpacing.sm),
                  if (data.entries.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: AppSpacing.xl),
                      child: Center(child: Text('Nenhum lançamento encontrado')),
                    )
                  else
                    ...data.entries.map((e) => _buildEntryCard(context, e)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSummaryCard(BuildContext context, FinanceSummary summary) {
    final textTheme = Theme.of(context).textTheme;

    Widget stat(String label, double value, Color color) {
      final formatter = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
      return Expanded(
        child: Column(
          children: [
            Text(label, style: textTheme.labelSmall?.copyWith(color: Colors.grey)),
            const SizedBox(height: 4),
            Text(
              formatter.format(value),
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            Row(
              children: [
                stat('Saldo', summary.saldo,
                    summary.saldo >= 0 ? context.statusColors.success : context.statusColors.danger),
                stat('Receitas', summary.totalReceitas, context.statusColors.success),
                stat('Despesas', summary.totalDespesas, context.statusColors.danger),
              ],
            ),
            const Divider(height: AppSpacing.lg),
            Row(
              children: [
                stat('A pagar', summary.totalAPagar, context.statusColors.warning),
                stat('A receber', summary.totalAReceber, context.statusColors.info),
                const Expanded(child: SizedBox()),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return Wrap(
      spacing: AppSpacing.sm,
      children: [
        ChoiceChip(
          label: const Text('Todos'),
          selected: _filtroTipo == null,
          onSelected: (_) => setState(() {
            _filtroTipo = null;
            _future = _load();
          }),
        ),
        ChoiceChip(
          label: const Text('Receitas'),
          selected: _filtroTipo == 'receita',
          onSelected: (_) => setState(() {
            _filtroTipo = 'receita';
            _future = _load();
          }),
        ),
        ChoiceChip(
          label: const Text('Despesas'),
          selected: _filtroTipo == 'despesa',
          onSelected: (_) => setState(() {
            _filtroTipo = 'despesa';
            _future = _load();
          }),
        ),
        ChoiceChip(
          label: const Text('Pendentes'),
          selected: _filtroStatus == 'pendente',
          onSelected: (_) => setState(() {
            _filtroStatus = _filtroStatus == 'pendente' ? null : 'pendente';
            _future = _load();
          }),
        ),
      ],
    );
  }

  Widget _buildEntryCard(BuildContext context, LancamentoFinanceiro entry) {
    final formatter = DateFormat('dd/MM/yyyy');
    final currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    final isReceita = entry.isReceita;
    final color = isReceita ? context.statusColors.success : context.statusColors.danger;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.listGap),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.listGap),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.15),
                  child: Icon(isReceita ? Icons.arrow_downward : Icons.arrow_upward, color: color),
                ),
                const SizedBox(width: AppSpacing.listGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.descricao,
                        style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${entry.categoria} • Vencimento: ${formatter.format(entry.dataVencimento)}',
                        style: textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (entry.usuario != null)
                        Text(
                          'Referente a: ${entry.usuario!.nome}${entry.isParcela ? ' • Parcela ${entry.parcelaNumero}/${entry.parcelaTotal}' : ''}',
                          style: textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(currency.format(entry.valor),
                        style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, color: color)),
                    Text(statusLancamentoLabel(entry.status), style: textTheme.labelSmall),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (entry.isPendente)
                  TextButton(
                    onPressed: () => _markAs(entry, isReceita ? 'recebido' : 'pago'),
                    child: Text(isReceita ? 'Marcar recebido' : 'Marcar pago'),
                  ),
                if (!entry.isPendente)
                  TextButton.icon(
                    onPressed: () => _openReceipt(entry),
                    icon: const Icon(Icons.receipt_long, size: 18),
                    label: const Text('Recibo'),
                  ),
                IconButton(
                  onPressed: () => _delete(entry),
                  icon: const Icon(Icons.delete_outline, size: 20),
                  color: Colors.grey,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Aba de dashboard (totais por categoria)
// ---------------------------------------------------------------------------

class _DashboardData {
  final FinanceDashboard dashboard;
  final List<Capitulo> capitulos;

  _DashboardData(this.dashboard, this.capitulos);
}

class _DashboardTab extends StatefulWidget {
  const _DashboardTab();

  @override
  State<_DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<_DashboardTab> {
  final ApiClient _api = ApiClient();
  late Future<_DashboardData> _future;

  String? _capituloId;
  bool get _isAdminSemCapitulo => AuthSession.instance.currentUser?.capituloId == null;

  @override
  void initState() {
    super.initState();
    _capituloId = AuthSession.instance.currentUser?.capituloId;
    _future = _load();
  }

  Future<_DashboardData> _load() async {
    final token = AuthSession.instance.token!;
    final capitulos = _isAdminSemCapitulo ? await _api.listChapters(token) : const <Capitulo>[];
    if (_isAdminSemCapitulo && _capituloId == null && capitulos.isNotEmpty) {
      _capituloId = capitulos.first.id;
    }

    if (_capituloId == null) {
      return _DashboardData(
        FinanceDashboard(
          totalReceitas: 0,
          totalDespesas: 0,
          saldo: 0,
          totalAPagar: 0,
          totalAReceber: 0,
          porCategoria: const [],
        ),
        capitulos,
      );
    }

    final dashboard = await _api.getFinanceDashboard(token, capituloId: _capituloId);
    return _DashboardData(dashboard, capitulos);
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  void _selectCapitulo(String? capituloId) {
    setState(() {
      _capituloId = capituloId;
      _future = _load();
    });
  }

  Widget _stat(BuildContext context, String label, double value, Color color) {
    final textTheme = Theme.of(context).textTheme;
    final formatter = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    return Expanded(
      child: Column(
        children: [
          Text(label, style: textTheme.labelSmall?.copyWith(color: Colors.grey)),
          const SizedBox(height: 4),
          Text(
            formatter.format(value),
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_DashboardData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return ErrorState(error: snapshot.error!, onRetry: _refresh);
        }
        final data = snapshot.data!;
        final dashboard = data.dashboard;

        if (_isAdminSemCapitulo && data.capitulos.isEmpty) {
          return const EmptyState(
            icon: Icons.bar_chart,
            message: 'Nenhum capítulo cadastrado ainda.',
          );
        }

        final currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ContentWidth(
            child: ListView(
              padding: _listPadding,
              children: [
                if (_isAdminSemCapitulo) ...[
                  DropdownButtonFormField<String>(
                    initialValue: _capituloId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Capítulo',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.shield_outlined),
                    ),
                    items: data.capitulos
                        .map((c) => DropdownMenuItem(
                            value: c.id,
                            child: Text('${c.nome} nº ${c.numero}', overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: _selectCapitulo,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            _stat(context, 'Saldo', dashboard.saldo,
                                dashboard.saldo >= 0 ? context.statusColors.success : context.statusColors.danger),
                            _stat(context, 'Receitas', dashboard.totalReceitas, context.statusColors.success),
                            _stat(context, 'Despesas', dashboard.totalDespesas, context.statusColors.danger),
                          ],
                        ),
                        const Divider(height: AppSpacing.lg),
                        Row(
                          children: [
                            _stat(context, 'A pagar', dashboard.totalAPagar, context.statusColors.warning),
                            _stat(context, 'A receber', dashboard.totalAReceber, context.statusColors.info),
                            const Expanded(child: SizedBox()),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Por categoria', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                if (dashboard.porCategoria.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: AppSpacing.xl),
                    child: Center(child: Text('Nenhum lançamento encontrado')),
                  )
                else
                  ...dashboard.porCategoria.map((c) {
                    final isReceita = c.tipo == 'receita';
                    final color = isReceita ? context.statusColors.success : context.statusColors.danger;
                    return Card(
                      margin: const EdgeInsets.only(bottom: AppSpacing.listGap),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: color.withValues(alpha: 0.15),
                          child: Icon(isReceita ? Icons.arrow_downward : Icons.arrow_upward, color: color),
                        ),
                        title: Text(c.categoria),
                        subtitle: Text(isReceita ? 'Receita' : 'Despesa'),
                        trailing: Text(
                          currency.format(c.total),
                          style: TextStyle(fontWeight: FontWeight.bold, color: color),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Aba de mensalidades pessoais (já existia, mantida)
// ---------------------------------------------------------------------------

class _MensalidadesTab extends StatefulWidget {
  const _MensalidadesTab();

  @override
  State<_MensalidadesTab> createState() => _MensalidadesTabState();
}

class _MensalidadesTabState extends State<_MensalidadesTab> {
  final ApiClient _api = ApiClient();
  late Future<List<Mensalidade>> _duesFuture;

  @override
  void initState() {
    super.initState();
    _duesFuture = _api.getDues(AuthSession.instance.token!);
  }

  Future<void> _refresh() async {
    setState(() => _duesFuture = _api.getDues(AuthSession.instance.token!));
    await _duesFuture;
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<List<Mensalidade>>(
        future: _duesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorState(error: snapshot.error!, onRetry: _refresh);
          }
          final dues = snapshot.data ?? [];
          if (dues.isEmpty) {
            return const EmptyState(
              icon: Icons.receipt_long_outlined,
              message: 'Nenhuma mensalidade encontrada.',
            );
          }
          final formatter = DateFormat('dd/MM/yyyy');
          return ContentWidth(
            child: ListView.builder(
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount: dues.length,
              itemBuilder: (context, index) {
                final due = dues[index];
                final isPago = due.status == 'Pago';
                final statusColor = isPago ? context.statusColors.success : context.statusColors.warning;
                return Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.listGap),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: statusColor.withValues(alpha: 0.15),
                      child: Icon(
                        isPago ? Icons.check_circle : Icons.pending,
                        color: statusColor,
                      ),
                    ),
                    title: Text('Referente a ${due.mesReferencia}'),
                    subtitle: Text(
                      due.dataPagamento != null
                          ? 'Pago em ${formatter.format(due.dataPagamento!)}'
                          : 'Aguardando pagamento',
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'R\$ ${due.valor.toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          due.status,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: statusColor),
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
