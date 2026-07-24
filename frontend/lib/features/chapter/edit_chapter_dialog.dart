import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/session/auth_session.dart';
import '../../core/widgets/cep_field.dart';
import '../../core/widgets/responsive_dialog.dart';

Future<Capitulo?> showEditChapterDialog(BuildContext context, Capitulo capitulo) {
  return showDialog<Capitulo>(context: context, builder: (context) => EditChapterDialog(capitulo: capitulo));
}

class EditChapterDialog extends StatefulWidget {
  final Capitulo capitulo;

  const EditChapterDialog({super.key, required this.capitulo});

  @override
  State<EditChapterDialog> createState() => _EditChapterDialogState();
}

class _EditChapterDialogState extends State<EditChapterDialog> {
  final _formKey = GlobalKey<FormState>();
  final _api = ApiClient();

  late final _nomeController = TextEditingController(text: widget.capitulo.nome);
  late final _numeroController = TextEditingController(text: widget.capitulo.numero.toString());
  late final _cepController = TextEditingController(text: widget.capitulo.cep ?? '');
  late final _cidadeController = TextEditingController(text: widget.capitulo.cidade);
  late final _estadoController = TextEditingController(text: widget.capitulo.estado);
  late final _historiaController = TextEditingController(text: widget.capitulo.historia ?? '');
  late final _contatosController = TextEditingController(text: widget.capitulo.contatos ?? '');

  bool _salvando = false;
  String? _erro;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final numero = int.tryParse(_numeroController.text);
    if (numero == null) {
      setState(() => _erro = 'Número inválido');
      return;
    }

    setState(() {
      _salvando = true;
      _erro = null;
    });

    try {
      final capitulo = await _api.updateChapter(
        AuthSession.instance.token!,
        widget.capitulo.id,
        nome: _nomeController.text.trim(),
        numero: numero,
        cidade: _cidadeController.text.trim(),
        estado: _estadoController.text.trim(),
        cep: _cepController.text.trim().isEmpty ? null : _cepController.text.trim(),
        historia: _historiaController.text.trim(),
        contatos: _contatosController.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(capitulo);
    } catch (e) {
      setState(() => _erro = 'Erro ao salvar capítulo: $e');
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar capítulo'),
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
                  controller: _nomeController,
                  decoration: const InputDecoration(labelText: 'Nome', border: OutlineInputBorder()),
                  validator: (v) => (v == null || v.isEmpty) ? 'Informe o nome' : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _numeroController,
                        decoration:
                            const InputDecoration(labelText: 'Número', border: OutlineInputBorder()),
                        keyboardType: TextInputType.number,
                        validator: (v) => (v == null || v.isEmpty) ? 'Obrigatório' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _estadoController,
                        decoration: const InputDecoration(labelText: 'UF', border: OutlineInputBorder()),
                        validator: (v) => (v == null || v.isEmpty) ? 'Obrigatório' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                CepField(
                  controller: _cepController,
                  onEncontrado: (cidade, estado) {
                    _cidadeController.text = cidade;
                    _estadoController.text = estado;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _cidadeController,
                  decoration: const InputDecoration(labelText: 'Cidade', border: OutlineInputBorder()),
                  validator: (v) => (v == null || v.isEmpty) ? 'Informe a cidade' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _historiaController,
                  decoration: const InputDecoration(labelText: 'História', border: OutlineInputBorder()),
                  minLines: 3,
                  maxLines: 6,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _contatosController,
                  decoration: const InputDecoration(labelText: 'Contatos', border: OutlineInputBorder()),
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
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Salvar'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _numeroController.dispose();
    _cepController.dispose();
    _cidadeController.dispose();
    _estadoController.dispose();
    _historiaController.dispose();
    _contatosController.dispose();
    super.dispose();
  }
}
