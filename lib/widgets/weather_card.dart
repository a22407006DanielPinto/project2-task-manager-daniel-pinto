import 'package:flutter/material.dart';

import '../models/weather.dart';
import '../services/weather_service.dart';

/// Cartão com o tempo atual em Lisboa (API externa Open-Meteo).
/// Usa setState porque este estado só interessa a este widget.
class WeatherCard extends StatefulWidget {
  const WeatherCard({super.key});

  @override
  State<WeatherCard> createState() => _WeatherCardState();
}

class _WeatherCardState extends State<WeatherCard> {
  final WeatherService _weatherService = WeatherService();
  late Future<Weather> _weatherFuture;

  @override
  void initState() {
    super.initState();
    // O pedido é feito uma vez, quando o cartão aparece
    _weatherFuture = _weatherService.fetchCurrentWeather();
  }

  void _reload() {
    setState(() {
      _weatherFuture = _weatherService.fetchCurrentWeather();
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: FutureBuilder<Weather>(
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

            // Erro: mostra a mensagem e deixa tentar outra vez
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

            // Sucesso
            final weather = snapshot.data;
            if (weather == null) return const SizedBox.shrink();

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
                        'Lisboa · ${weather.temperature.round()}°C',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${weather.condition.label} · '
                        'Vento ${weather.windSpeed.round()} km/h',
                        style: textTheme.bodySmall,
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
