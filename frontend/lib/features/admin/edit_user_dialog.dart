import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/session/auth_session.dart';
import '../../core/widgets/cep_field.dart';
import '../../core/widgets/responsive_dialog.dart';
import 'create_user_dialog.dart' show niveisIniciacao, perfisAcesso;

const List<String> statusUsuario = ['Ativo', 'Inativo'];

/// Formulário de edição de um usuário já cadastrado, acessível apenas a
/// quem tem perfil_acesso 'admin'.
Future<Usuario?> showEditUserDialog(
  BuildContext context,
  Usuario usuario,
  List<Capitulo> capitulos,
) {
  return showDialog<Usuario>(
    context: context,
    builder: (context) => EditUserDialog(usuario: usuario, capitulos: capitulos),
  );
}

class EditUserDialog extends StatefulWidget {
  final Usuario usuario;
  final List<Capitulo> capitulos;

  const EditUserDialog({super.key, required this.usuario, required this.capitulos});

  @override
  State<EditUserDialog> createState() => _EditUserDialogState();
}

class _EditUserDialogState extends State<EditUserDialog> {
  final _formKey = GlobalKey<FormState>();
  final _api = ApiClient();

  late final _nomeController = TextEditingController(text: widget.usuario.nome);
  late final _emailController = TextEditingController(text: widget.usuario.email);
  late final _nicknameController = TextEditingController(text: widget.usuario.nickname ?? '');
  late final _cargoController = TextEditingController(text: widget.usuario.cargo ?? '');
  late final _cepController = TextEditingController(text: widget.usuario.cep ?? '');
  late final _cidadeController = TextEditingController(text: widget.usuario.cidade ?? '');
  late final _estadoController = TextEditingController(text: widget.usuario.estado ?? '');
  late final _cidDemolayController = TextEditingController(text: widget.usuario.cidDemolay ?? '');
  late final _telefoneController = TextEditingController(text: widget.usuario.telefone ?? '');
  late final _profissaoController = TextEditingController(text: widget.usuario.profissao ?? '');
  final _novaSenhaController = TextEditingController();

  late String _perfil = widget.usuario.perfilAcesso;
  late String _nivel = niveisIniciacao.containsKey(widget.usuario.nivel) ? widget.usuario.nivel : 'iniciatico';
  late String? _capituloId = widget.usuario.capituloId;
  late String _status =
      statusUsuario.contains(widget.usuario.status) ? widget.usuario.status : statusUsuario.first;
  bool _salvando = false;
  String? _erro;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _salvando = true;
      _erro = null;
    });

    try {
      final usuario = await _api.updateUser(
        AuthSession.instance.token!,
        widget.usuario.id,
        nome: _nomeController.text.trim(),
        email: _emailController.text.trim(),
        nickname: _nicknameController.text.trim().isEmpty ? null : _nicknameController.text.trim(),
        novaSenha: _novaSenhaController.text.isEmpty ? null : _novaSenhaController.text,
        perfilAcesso: _perfil,
        capituloId: _capituloId,
        cargo: _cargoController.text.trim(),
        cep: _cepController.text.trim(),
        cidade: _cidadeController.text.trim(),
        estado: _estadoController.text.trim(),
        cidDemolay: _cidDemolayController.text.trim(),
        telefone: _telefoneController.text.trim(),
        profissao: _profissaoController.text.trim(),
        nivel: _nivel,
        status: _status,
      );
      if (mounted) Navigator.of(context).pop(usuario);
    } catch (e) {
      setState(() => _erro = 'Erro ao salvar usuário: $e');
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar usuário'),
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
                TextFormField(
                  controller: _emailController,
                  decoration: const InputDecoration(labelText: 'E-mail', border: OutlineInputBorder()),
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) => (v == null || v.isEmpty) ? 'Informe o e-mail' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nicknameController,
                  decoration: const InputDecoration(
                    labelText: 'Apelido (opcional, para login)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _novaSenhaController,
                  decoration: const InputDecoration(
                    labelText: 'Nova senha (deixe em branco para manter)',
                    border: OutlineInputBorder(),
                  ),
                  obscureText: true,
                  validator: (v) =>
                      (v != null && v.isNotEmpty && v.length < 6) ? 'Mínimo de 6 caracteres' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _cargoController,
                  decoration: const InputDecoration(
                    labelText: 'Cargo (opcional)',
                    border: OutlineInputBorder(),
                  ),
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
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _cidadeController,
                        decoration:
                            const InputDecoration(labelText: 'Cidade', border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _estadoController,
                        decoration: const InputDecoration(labelText: 'UF', border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _cidDemolayController,
                  decoration: const InputDecoration(
                    labelText: 'CID DeMolay (opcional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _telefoneController,
                        decoration: const InputDecoration(
                          labelText: 'Telefone (opcional)',
                          border: OutlineInputBorder(),
                        ),
                        keyboardType: TextInputType.phone,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _profissaoController,
                        decoration: const InputDecoration(
                          labelText: 'Profissão (opcional)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _perfil,
                  isExpanded: true,
                  decoration:
                      const InputDecoration(labelText: 'Perfil de acesso', border: OutlineInputBorder()),
                  items: perfisAcesso.entries
                      .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                      .toList(),
                  onChanged: (v) => setState(() => _perfil = v ?? _perfil),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _nivel,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Grau iniciático', border: OutlineInputBorder()),
                  items: niveisIniciacao.entries
                      .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                      .toList(),
                  onChanged: (v) => setState(() => _nivel = v ?? _nivel),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: _capituloId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Capítulo', border: OutlineInputBorder()),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Nenhum (administrador sem capítulo fixo)'),
                    ),
                    ...widget.capitulos.map((c) => DropdownMenuItem<String?>(
                        value: c.id,
                        child: Text('${c.nome} nº ${c.numero}', overflow: TextOverflow.ellipsis))),
                  ],
                  onChanged: (v) => setState(() => _capituloId = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _status,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
                  items: statusUsuario.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                  onChanged: (v) => setState(() => _status = v ?? _status),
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
    _emailController.dispose();
    _nicknameController.dispose();
    _novaSenhaController.dispose();
    _cargoController.dispose();
    _cepController.dispose();
    _cidadeController.dispose();
    _estadoController.dispose();
    _cidDemolayController.dispose();
    _telefoneController.dispose();
    _profissaoController.dispose();
    super.dispose();
  }
}
