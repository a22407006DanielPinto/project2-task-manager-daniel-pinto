import 'package:flutter/material.dart';

import '../models/city.dart';
import '../models/weather.dart';
import '../services/weather_service.dart';

/// Abre a previsão de 7 dias e devolve o dia escolhido (null se fechar).
/// Usado no formulário da tarefa: "Sugerir melhor dia".
Future<DateTime?> showForecastSheet(BuildContext context, City city) {
  return showModalBottomSheet<DateTime>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _ForecastSheet(city: city),
  );
}

class _ForecastSheet extends StatefulWidget {
  final City city;

  const _ForecastSheet({required this.city});

  @override
  State<_ForecastSheet> createState() => _ForecastSheetState();
}

class _ForecastSheetState extends State<_ForecastSheet> {
  static const List<String> _weekdays = [
    'Seg',
    'Ter',
    'Qua',
    'Qui',
    'Sex',
    'Sáb',
    'Dom',
  ];

  final WeatherService _service = WeatherService();
  late Future<ApiResult<List<DailyForecast>>> _future = _service.fetchForecast(
    widget.city,
  );

  void _retry() {
    setState(() => _future = _service.fetchForecast(widget.city));
  }

  /// Ex.: "Hoje, 14/12", "Amanhã, 15/12", "Qua, 16/12".
  String _dayLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final difference = date.difference(today).inDays;

    final name = switch (difference) {
      0 => 'Hoje',
      1 => 'Amanhã',
      _ => _weekdays[date.weekday - 1],
    };
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$name, $day/$month';
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        // No máximo 80% do ecrã (importante em modo horizontal)
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: FutureBuilder<ApiResult<List<DailyForecast>>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              );
            }

            if (snapshot.hasError) return _buildError('${snapshot.error}');

            final result = snapshot.data;
            if (result == null) return const SizedBox.shrink();
            return _buildForecast(result);
          },
        ),
      ),
    );
  }

  Widget _buildError(String message) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off, size: 48, color: Colors.grey),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _retry,
            icon: const Icon(Icons.refresh),
            label: const Text('Tentar novamente'),
          ),
        ],
      ),
    );
  }

  Widget _buildForecast(ApiResult<List<DailyForecast>> result) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final days = result.data;
    final best = DailyForecast.bestDay(days);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Previsão para ${widget.city.name}',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Toca num dia para o usares como data limite. '
            'O melhor dia é o que tem menos probabilidade de chuva.',
            style: textTheme.bodySmall,
          ),
          if (result.isStale) ...[
            const SizedBox(height: 4),
            Text(
              '${result.warning ?? ''} Dados guardados ${result.staleLabel}.',
              style: textTheme.bodySmall?.copyWith(color: Colors.orange),
            ),
          ],
          const SizedBox(height: 12),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final day in days)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: ListTile(
                      // O melhor dia fica destacado
                      selected: day == best,
                      selectedTileColor: colorScheme.primaryContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: Icon(
                        day.condition.icon,
                        color: colorScheme.primary,
                      ),
                      title: Text(
                        day == best
                            ? '${_dayLabel(day.date)} · Melhor dia'
                            : _dayLabel(day.date),
                      ),
                      subtitle: Text(
                        '${day.condition.label} · Chuva ${day.rainChance}%',
                      ),
                      trailing: Text(
                        '${day.maxTemp.round()}° / ${day.minTemp.round()}°',
                      ),
                      onTap: () => Navigator.pop(context, day.date),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
