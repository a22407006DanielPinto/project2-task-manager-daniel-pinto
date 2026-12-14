import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// Opções da folha de escolha de imagem.
enum ImageAction {
  camera(ImageSource.camera),
  gallery(ImageSource.gallery),
  remove(null);

  const ImageAction(this.source);

  /// Origem da imagem (null em "remover").
  final ImageSource? source;
}

/// Folha em baixo com: Tirar foto / Escolher da galeria / (Remover).
/// Devolve a opção escolhida, ou null se o utilizador fechar.
/// Reutilizada no formulário da tarefa e no perfil.
Future<ImageAction?> showImageSourceSheet(
  BuildContext context, {
  bool canRemove = false,
}) {
  return showModalBottomSheet<ImageAction>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera),
            title: const Text('Tirar foto'),
            onTap: () => Navigator.pop(sheetContext, ImageAction.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library),
            title: const Text('Escolher da galeria'),
            onTap: () => Navigator.pop(sheetContext, ImageAction.gallery),
          ),
          if (canRemove)
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text(
                'Remover foto',
                style: TextStyle(color: Colors.red),
              ),
              onTap: () => Navigator.pop(sheetContext, ImageAction.remove),
            ),
        ],
      ),
    ),
  );
}
