import 'package:file_picker/file_picker.dart';

/// Um arquivo de comprovante escolhido pelo usuário, pronto para upload.
class ComprovanteArquivo {
  final List<int> bytes;
  final String nome;
  final String mimeType;

  ComprovanteArquivo({required this.bytes, required this.nome, required this.mimeType});
}

String _mimeTypeFor(String filename) {
  final lower = filename.toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.pdf')) return 'application/pdf';
  return 'image/jpeg';
}

/// Abre o seletor de arquivos do sistema restrito a imagem (JPG/PNG) ou
/// PDF — formato aceito como comprovante de pagamento. Devolve `null` se o
/// usuário cancelar.
Future<ComprovanteArquivo?> pickComprovante() async {
  final resultado = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
    withData: true,
  );
  if (resultado == null || resultado.files.isEmpty) return null;
  final arquivo = resultado.files.first;
  if (arquivo.bytes == null) return null;
  return ComprovanteArquivo(
    bytes: arquivo.bytes!,
    nome: arquivo.name,
    mimeType: _mimeTypeFor(arquivo.name),
  );
}
