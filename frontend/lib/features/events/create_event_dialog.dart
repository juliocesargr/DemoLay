import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/session/auth_session.dart';
import '../../core/widgets/responsive_dialog.dart';

const Map<String, String> tiposEvento = {
  'reuniao_ordinaria': 'Reunião Ordinária',
  'beneficente': 'Ação Beneficente',
  'congresso': 'Congresso',
  'social': 'Evento Social',
};

/// Abre o formulário de cadastro de evento. Retorna o evento criado, ou
/// `null` se o usuário cancelou.
Future<Evento?> showCreateEventDialog(BuildContext context, List<Usuario> membros) {
  return showDialog<Evento>(
    context: context,
    builder: (context) => CreateEventDialog(membros: membros),
  );
}

class CreateEventDialog extends StatefulWidget {
  final List<Usuario> membros;

  const CreateEventDialog({super.key, required this.membros});

  @override
  State<CreateEventDialog> createState() => _CreateEventDialogState();
}

class _CreateEventDialogState extends State<CreateEventDialog> {
  final _formKey = GlobalKey<FormState>();
  final _api = ApiClient();

  final _tituloController = TextEditingController();
  final _localController = TextEditingController();
  final _descricaoController = TextEditingController();

  DateTime? _data;
  TimeOfDay? _hora;
  String _tipo = 'reuniao_ordinaria';
  String? _responsavelId;
  bool _salvando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    if (widget.membros.isNotEmpty) {
      _responsavelId = AuthSession.instance.currentUser?.id ?? widget.membros.first.id;
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (picked != null) setState(() => _data = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 20, minute: 0));
    if (picked != null) setState(() => _hora = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_data == null || _hora == null || _responsavelId == null) {
      setState(() => _erro = 'Preencha data, horário e responsável');
      return;
    }

    setState(() {
      _salvando = true;
      _erro = null;
    });

    try {
      final hora =
          '${_hora!.hour.toString().padLeft(2, '0')}:${_hora!.minute.toString().padLeft(2, '0')}:00';
      final evento = await _api.createEvent(
        AuthSession.instance.token!,
        titulo: _tituloController.text.trim(),
        descricao: _descricaoController.text.trim(),
        data: _data!,
        hora: hora,
        local: _localController.text.trim(),
        tipo: _tipo,
        organizadorId: _responsavelId!,
      );
      if (mounted) Navigator.of(context).pop(evento);
    } catch (e) {
      setState(() => _erro = 'Erro ao salvar evento: $e');
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Novo evento'),
      content: SizedBox(
        width: dialogContentWidth(context),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _tituloController,
                  decoration: const InputDecoration(labelText: 'Título', border: OutlineInputBorder()),
                  validator: (v) => (v == null || v.isEmpty) ? 'Informe o título' : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_today, size: 18),
                        label: Text(
                          _data == null
                              ? 'Data'
                              : '${_data!.day.toString().padLeft(2, '0')}/${_data!.month.toString().padLeft(2, '0')}/${_data!.year}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickTime,
                        icon: const Icon(Icons.access_time, size: 18),
                        label: Text(
                          _hora == null ? 'Horário' : _hora!.format(context),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _localController,
                  decoration: const InputDecoration(labelText: 'Local', border: OutlineInputBorder()),
                  validator: (v) => (v == null || v.isEmpty) ? 'Informe o local' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descricaoController,
                  decoration: const InputDecoration(labelText: 'Descrição', border: OutlineInputBorder()),
                  minLines: 2,
                  maxLines: 4,
                  validator: (v) => (v == null || v.isEmpty) ? 'Informe a descrição' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _tipo,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Tipo', border: OutlineInputBorder()),
                  items: tiposEvento.entries
                      .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                      .toList(),
                  onChanged: (v) => setState(() => _tipo = v ?? _tipo),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _responsavelId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Responsável', border: OutlineInputBorder()),
                  items: widget.membros
                      .map((u) => DropdownMenuItem(
                          value: u.id, child: Text(u.nome, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (v) => setState(() => _responsavelId = v),
                  validator: (v) => v == null ? 'Selecione o responsável' : null,
                ),
                if (_erro != null) ...[
                  const SizedBox(height: 12),
                  Text(_erro!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(
          onPressed: _salvando ? null : _save,
          child: _salvando
              ? const SizedBox(
                  width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Salvar'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _tituloController.dispose();
    _localController.dispose();
    _descricaoController.dispose();
    super.dispose();
  }
}
