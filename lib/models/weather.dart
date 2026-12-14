import 'package:flutter/material.dart';

/// Estado do tempo (texto para mostrar + ícone), a partir do código da API.
enum WeatherCondition {
  clear('Céu limpo', Icons.wb_sunny),
  cloudy('Nublado', Icons.cloud),
  fog('Nevoeiro', Icons.blur_on),
  drizzle('Chuvisco', Icons.grain),
  rain('Chuva', Icons.water_drop),
  snow('Neve', Icons.ac_unit),
  showers('Aguaceiros', Icons.umbrella),
  thunderstorm('Trovoada', Icons.flash_on),
  unknown('Desconhecido', Icons.help_outline);

  const WeatherCondition(this.label, this.icon);

  final String label;
  final IconData icon;

  /// Converte o "weathercode" da Open-Meteo (tabela WMO) numa condição.
  static WeatherCondition fromCode(int code) {
    return switch (code) {
      0 => WeatherCondition.clear,
      >= 1 && <= 3 => WeatherCondition.cloudy,
      45 || 48 => WeatherCondition.fog,
      >= 51 && <= 57 => WeatherCondition.drizzle,
      >= 61 && <= 67 => WeatherCondition.rain,
      >= 71 && <= 77 => WeatherCondition.snow,
      >= 80 && <= 82 => WeatherCondition.showers,
      >= 95 && <= 99 => WeatherCondition.thunderstorm,
      _ => WeatherCondition.unknown,
    };
  }
}

/// Tempo atual devolvido pela API Open-Meteo.
class Weather {
  final double temperature;
  final double windSpeed;
  final WeatherCondition condition;

  const Weather({
    required this.temperature,
    required this.windSpeed,
    required this.condition,
  });

  /// Cria um Weather a partir do objeto "current_weather" do JSON.
  /// Os números podem vir como int ou double, por isso usa num.
  factory Weather.fromJson(Map<String, dynamic> json) {
    return Weather(
      temperature: (json['temperature'] as num?)?.toDouble() ?? 0,
      windSpeed: (json['windspeed'] as num?)?.toDouble() ?? 0,
      condition: WeatherCondition.fromCode(
        (json['weathercode'] as num?)?.toInt() ?? -1,
      ),
    );
  }
}
