// Funções de validação reutilizadas pelos formulários de autenticação.

String? validateName(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Escreve o teu nome.';
  if (text.length < 2) return 'O nome deve ter pelo menos 2 caracteres.';
  return null;
}

String? validateEmail(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Escreve o teu email.';
  // Verificação simples: texto@texto.texto
  final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  if (!emailRegex.hasMatch(text)) return 'O email não é válido.';
  return null;
}

String? validatePassword(String? value) {
  final text = value ?? '';
  if (text.isEmpty) return 'Escreve a password.';
  // O Firebase exige pelo menos 6 caracteres
  if (text.length < 6) return 'A password deve ter pelo menos 6 caracteres.';
  return null;
}
