import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/session/auth_session.dart';
import '../../core/widgets/responsive_dialog.dart';
import '../finance/comprovante_picker.dart';

/// Abre o formulário de novo material de estudo (ou edição, se [estudo] for
/// informado). Retorna o material criado/atualizado, ou `null` se cancelado.
Future<MaterialEstudo?> showCreateEstudoDialog(
  BuildContext context,
  List<String> categorias, {
  MaterialEstudo? estudo,
}) {
  return showDialog<MaterialEstudo>(
    context: context,
    builder: (context) => CreateEstudoDialog(categorias: categorias, estudo: estudo),
  );
}

class CreateEstudoDialog extends StatefulWidget {
  final List<String> categorias;
  final MaterialEstudo? estudo;

  const CreateEstudoDialog({super.key, required this.categorias, this.estudo});

  @override
  State<CreateEstudoDialog> createState() => _CreateEstudoDialogState();
}

class _CreateEstudoDialogState extends State<CreateEstudoDialog> {
  final _formKey = GlobalKey<FormState>();
  final _api = ApiClient();

  late final _tituloController = TextEditingController(text: widget.estudo?.titulo ?? '');
  late final _conteudoController = TextEditingController(text: widget.estudo?.conteudo ?? '');
  late String _categoria = widget.estudo?.categoria ?? widget.categorias.first;

  bool _salvando = false;
  bool _anexando = false;
  String? _erro;
  String? _arquivoUrl;
  String? _arquivoNome;

  bool get _editando => widget.estudo != null;

  @override
  void initState() {
    super.initState();
    _arquivoUrl = widget.estudo?.arquivoUrl;
    _arquivoNome = widget.estudo?.arquivoNome;
  }

  Future<void> _anexarArquivo() async {
    try {
      final arquivo = await pickComprovante();
      if (arquivo == null) return;

      setState(() => _anexando = true);
      final url = await _api.uploadDocument(
        AuthSession.instance.token!,
        arquivo.bytes,
        arquivo.nome,
        arquivo.mimeType,
        folder: 'estudos',
      );
      setState(() {
        _arquivoUrl = url;
        _arquivoNome = arquivo.nome;
      });
    } catch (e) {
      if (mounted) setState(() => _erro = 'Erro ao anexar arquivo: $e');
    } finally {
      if (mounted) setState(() => _anexando = false);
    }
  }

  void _removerArquivo() {
    setState(() {
      _arquivoUrl = null;
      _arquivoNome = null;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _salvando = true;
      _erro = null;
    });

    try {
      final token = AuthSession.instance.token!;
      final estudo = _editando
          ? await _api.updateEstudo(
              token,
              widget.estudo!.id,
              categoria: _categoria,
              titulo: _tituloController.text.trim(),
              conteudo: _conteudoController.text.trim(),
              arquivoUrl: _arquivoUrl,
              arquivoNome: _arquivoNome,
            )
          : await _api.createEstudo(
              token,
              categoria: _categoria,
              titulo: _tituloController.text.trim(),
              conteudo: _conteudoController.text.trim(),
              arquivoUrl: _arquivoUrl,
              arquivoNome: _arquivoNome,
            );
      if (mounted) Navigator.of(context).pop(estudo);
    } catch (e) {
      setState(() => _erro = 'Erro ao salvar: $e');
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_editando ? 'Editar material' : 'Novo material de estudo'),
      content: SizedBox(
        width: dialogContentWidth(context),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _categoria,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Categoria', border: OutlineInputBorder()),
                  items: widget.categorias.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) => setState(() => _categoria = v ?? _categoria),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _tituloController,
                  decoration: const InputDecoration(labelText: 'Título', border: OutlineInputBorder()),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe um título' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _conteudoController,
                  decoration: const InputDecoration(
                    labelText: 'Conteúdo',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                  minLines: 6,
                  maxLines: 14,
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o conteúdo' : null,
                ),
                const SizedBox(height: 12),
                if (_arquivoNome != null)
                  Row(
                    children: [
                      const Icon(Icons.attach_file, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_arquivoNome!, overflow: TextOverflow.ellipsis)),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        tooltip: 'Remover anexo',
                        onPressed: _removerArquivo,
                      ),
                    ],
                  )
                else
                  OutlinedButton.icon(
                    onPressed: _anexando ? null : _anexarArquivo,
                    icon: _anexando
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.attach_file),
                    label: const Text('Anexar arquivo (PDF ou imagem, opcional)'),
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
    _tituloController.dispose();
    _conteudoController.dispose();
    super.dispose();
  }
}
