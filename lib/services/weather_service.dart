import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/weather.dart';
import 'firestore_service.dart'; // reutiliza a AppException

/// Serviço que obtém o tempo atual da API pública Open-Meteo (sem chave).
class WeatherService {
  // Coordenadas de Lisboa
  static const double _latitude = 38.72;
  static const double _longitude = -9.14;
  static const Duration _timeout = Duration(seconds: 10);

  Future<Weather> fetchCurrentWeather() async {
    final url = Uri.parse(
      'https://api.open-meteo.com/v1/forecast'
      '?latitude=$_latitude&longitude=$_longitude&current_weather=true',
    );

    try {
      final response = await http.get(url).timeout(_timeout);

      if (response.statusCode != 200) {
        throw const AppException('Não foi possível obter o tempo.');
      }

      // A resposta é { ..., "current_weather": { "temperature": ..., ... } }
      final data = jsonDecode(response.body);
      final current = data is Map<String, dynamic>
          ? data['current_weather']
          : null;

      if (current is! Map<String, dynamic>) {
        throw const AppException('Resposta inválida da API do tempo.');
      }

      return Weather.fromJson(current);
    } on AppException {
      rethrow;
    } on TimeoutException {
      throw const AppException('Sem ligação à internet.');
    } catch (_) {
      // Ex.: sem rede (SocketException) ou JSON mal formado
      throw const AppException(
        'Não foi possível obter o tempo. Verifica a internet.',
      );
    }
  }
}
