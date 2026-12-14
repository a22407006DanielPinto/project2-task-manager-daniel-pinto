import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/city.dart';
import '../models/weather.dart';
import '../providers/settings_provider.dart';
import '../services/weather_service.dart';

/// Cartão com o tempo atual na cidade escolhida nas Definições.
/// Usa setState porque este estado só interessa a este widget.
class WeatherCard extends StatefulWidget {
  const WeatherCard({super.key});

  @override
  State<WeatherCard> createState() => _WeatherCardState();
}

class _WeatherCardState extends State<WeatherCard> {
  final WeatherService _weatherService = WeatherService();

  /// Cidade do último pedido (para saber se mudou nas Definições).
  City? _city;
  Future<ApiResult<Weather>>? _weatherFuture;

  void _load(City city, {bool forceRefresh = false}) {
    _city = city;
    _weatherFuture = _weatherService.fetchCurrentWeather(
      city,
      forceRefresh: forceRefresh,
    );
  }

  /// Botão "Atualizar": ignora a cache e pede dados novos.
  void _reload() {
    final city = _city;
    if (city == null) return;
    setState(() => _load(city, forceRefresh: true));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final city = context.watch<SettingsProvider>().city;

    // Primeira vez, ou a cidade mudou: pede o tempo dessa cidade
    if (city != _city) _load(city);

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: FutureBuilder<ApiResult<Weather>>(
          future: _weatherFuture,
          builder: (context, snapshot) {
            // A carregar
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Row(
                children: [
                  SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 12),
                  Text('A carregar o tempo...'),
                ],
              );
            }

            // Erro sem dados guardados: mostra a mensagem e deixa tentar
            if (snapshot.hasError) {
              return Row(
                children: [
                  const Icon(Icons.cloud_off, color: Colors.grey),
                  const SizedBox(width: 12),
                  Expanded(child: Text('${snapshot.error}')),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Tentar outra vez',
                    onPressed: _reload,
                  ),
                ],
              );
            }

            final result = snapshot.data;
            if (result == null) return const SizedBox.shrink();
            final weather = result.data;

            return Row(
              children: [
                Icon(
                  weather.condition.icon,
                  size: 40,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${city.name} · ${weather.temperature.round()}°C',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${weather.condition.label} · '
                        'Vento ${weather.windSpeed.round()} km/h',
                        style: textTheme.bodySmall,
                      ),
                      // Dados antigos (sem internet ou limite de pedidos)
                      if (result.isStale)
                        Text(
                          '${result.warning ?? ''} '
                          'Dados guardados ${result.staleLabel}.',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: Colors.orange,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Atualizar',
                  onPressed: _reload,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
