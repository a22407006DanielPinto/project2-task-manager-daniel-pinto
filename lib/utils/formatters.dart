/// Formata uma data como DD/MM/AAAA.
String formatDate(DateTime date) {
  String twoDigits(int n) => n.toString().padLeft(2, '0');
  return '${twoDigits(date.day)}/${twoDigits(date.month)}/${date.year}';
}

/// Texto curto para uma data: "Hoje", "Amanhã", "Ontem" ou DD/MM/AAAA.
String formatRelativeDate(DateTime date) {
  // Compara só o dia (em UTC, para a mudança de hora não afetar as contas)
  final now = DateTime.now();
  final today = DateTime.utc(now.year, now.month, now.day);
  final target = DateTime.utc(date.year, date.month, date.day);
  final difference = target.difference(today).inDays;

  switch (difference) {
    case 0:
      return 'Hoje';
    case 1:
      return 'Amanhã';
    case -1:
      return 'Ontem';
    default:
      return formatDate(date);
  }
}
