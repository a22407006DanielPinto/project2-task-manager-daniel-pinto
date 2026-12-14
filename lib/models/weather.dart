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

/// Tempo atual devolvido pela API Open-Meteo (endpoint 1).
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

/// Previsão de um dia (endpoint 2: previsão de 7 dias).
class DailyForecast {
  final DateTime date;
  final double maxTemp;
  final double minTemp;

  /// Probabilidade máxima de chuva nesse dia (0 a 100).
  final int rainChance;
  final WeatherCondition condition;

  const DailyForecast({
    required this.date,
    required this.maxTemp,
    required this.minTemp,
    required this.rainChance,
    required this.condition,
  });

  /// A API devolve listas paralelas: time[i], weather_code[i], ...
  /// Junta-as numa lista de dias. Ignora valores em falta.
  static List<DailyForecast> listFromJson(Map<String, dynamic> daily) {
    final dates = daily['time'];
    final codes = daily['weather_code'];
    final maxTemps = daily['temperature_2m_max'];
    final minTemps = daily['temperature_2m_min'];
    final rain = daily['precipitation_probability_max'];

    if (dates is! List ||
        codes is! List ||
        maxTemps is! List ||
        minTemps is! List ||
        rain is! List) {
      return [];
    }

    final days = <DailyForecast>[];
    for (var i = 0; i < dates.length; i++) {
      final date = DateTime.tryParse('${dates[i]}');
      if (date == null) continue;

      days.add(
        DailyForecast(
          date: date,
          maxTemp: _numberAt(maxTemps, i),
          minTemp: _numberAt(minTemps, i),
          rainChance: _numberAt(rain, i).round(),
          condition: WeatherCondition.fromCode(
            _numberAt(codes, i, fallback: -1).toInt(),
          ),
        ),
      );
    }
    return days;
  }

  /// Melhor dia para uma tarefa: o que tem menos probabilidade de chuva
  /// (em caso de empate, fica o mais cedo).
  static DailyForecast? bestDay(List<DailyForecast> days) {
    if (days.isEmpty) return null;
    return days.reduce(
      (best, day) => day.rainChance < best.rainChance ? day : best,
    );
  }

  /// Lê o número na posição [index] (a API pode enviar null).
  static double _numberAt(List list, int index, {double fallback = 0}) {
    if (index >= list.length) return fallback;
    final value = list[index];
    return value is num ? value.toDouble() : fallback;
  }
}
