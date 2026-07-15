import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/session/auth_session.dart';
import '../../core/theme/spacing.dart';
import 'mention_text_field.dart';

/// Abre o compositor de publicação do Rolê DeMolay. Retorna o post criado,
/// ou `null` se o usuário cancelou.
Future<SocialPost?> showComposePostSheet(BuildContext context) {
  return showModalBottomSheet<SocialPost>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (context) => const ComposePostSheet(),
  );
}

class ComposePostSheet extends StatefulWidget {
  const ComposePostSheet({super.key});

  @override
  State<ComposePostSheet> createState() => _ComposePostSheetState();
}

class _ComposePostSheetState extends State<ComposePostSheet> {
  final ApiClient _api = ApiClient();
  final TextEditingController _contentController = TextEditingController();
  final TextEditingController _imageUrlController = TextEditingController();
  bool _showImageField = false;
  bool _sending = false;
  String? _error;

  Future<void> _publish() async {
    final texto = _contentController.text.trim();
    if (texto.isEmpty) {
      setState(() => _error = 'Escreva algo para publicar');
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final post = await _api.createPost(
        AuthSession.instance.token!,
        texto,
        imagemUrl: _imageUrlController.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(post);
    } catch (e) {
      setState(() => _error = 'Erro ao publicar: $e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthSession.instance.currentUser;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundImage: user?.fotoUrl != null ? NetworkImage(user!.fotoUrl!) : null,
                    child: user?.fotoUrl == null ? const Icon(Icons.person) : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      user?.nome ?? '',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).pop()),
                ],
              ),
              const SizedBox(height: 12),
              MentionTextField(
                controller: _contentController,
                hintText: 'Compartilhe algo com o capítulo... use @ para mencionar',
                minLines: 3,
                maxLines: 6,
              ),
              if (_showImageField) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _imageUrlController,
                  decoration: const InputDecoration(
                    labelText: 'URL da imagem',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.image_outlined),
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () => setState(() => _showImageField = !_showImageField),
                    icon: const Icon(Icons.image_outlined),
                    label: Text(_showImageField ? 'Remover imagem' : 'Adicionar imagem'),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: _sending ? null : _publish,
                    icon: _sending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.send),
                    label: const Text('Publicar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _contentController.dispose();
    _imageUrlController.dispose();
    super.dispose();
  }
}
