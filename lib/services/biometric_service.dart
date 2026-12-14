import 'package:local_auth/local_auth.dart';

import 'firestore_service.dart'; // reutiliza a AppException

/// Acesso ao Face ID / impressão digital do telemóvel (funcionalidade nativa).
class BiometricService {
  final LocalAuthentication _auth = LocalAuthentication();

  /// true se o dispositivo tem biometria E o utilizador a configurou.
  Future<bool> isAvailable() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final enrolled = await _auth.getAvailableBiometrics();
      return supported && enrolled.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Mostra o pedido de Face ID. Devolve true se a pessoa for reconhecida.
  Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Desbloqueia para veres as tuas tarefas.',
        // Só biometria (sem código do telemóvel como alternativa)
        biometricOnly: true,
      );
    } on LocalAuthException catch (e) {
      throw AppException(switch (e.code) {
        LocalAuthExceptionCode.noBiometricHardware =>
          'Este dispositivo não tem Face ID disponível.',
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout =>
          'O Face ID foi bloqueado após várias tentativas. '
              'Bloqueia e desbloqueia o telemóvel e tenta de novo.',
        _ => 'Não foi possível confirmar a tua identidade.',
      });
    } catch (_) {
      throw const AppException('Não foi possível usar o Face ID.');
    }
  }
}
