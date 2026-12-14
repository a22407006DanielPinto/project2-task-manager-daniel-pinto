import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'firestore_service.dart'; // reutiliza a AppException

/// Acesso à câmara e à galeria do telemóvel (funcionalidade nativa).
class ImageService {
  final ImagePicker _picker = ImagePicker();

  /// Abre a câmara ou a galeria. Devolve null se o utilizador cancelar.
  /// A imagem é comprimida logo aqui (máximo 1080 px e qualidade 70%),
  /// para o upload ser rápido e ocupar pouco espaço no Storage.
  Future<File?> pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 70,
      );
      return picked == null ? null : File(picked.path);
    } on PlatformException catch (e) {
      throw AppException(switch (e.code) {
        'camera_access_denied' =>
          'Sem acesso à câmara. Ativa a permissão nas Definições do telemóvel.',
        'photo_access_denied' =>
          'Sem acesso às fotos. Ativa a permissão nas Definições do telemóvel.',
        _ =>
          source == ImageSource.camera
              ? 'A câmara não está disponível neste dispositivo.'
              : 'Não foi possível abrir a galeria.',
      });
    }
  }
}
