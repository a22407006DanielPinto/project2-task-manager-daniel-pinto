import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/city.dart';
import '../models/weather.dart';
import 'firestore_service.dart'; // reutiliza a AppException

/// Resultado de um pedido à API.
/// Se o pedido falhar mas houver dados guardados, devolve-os com
/// [staleSince] (quando foram guardados) e [warning] (o motivo).
class ApiResult<T> {
  final T data;
  final DateTime? staleSince;
  final String? warning;

  const ApiResult(this.data, {this.staleSince, this.warning});

  bool get isStale => staleSince != null;

  /// Ex.: "há 5 min", "há 2 h", "agora mesmo".
  String get staleLabel {
    final since = staleSince;
    if (since == null) return '';
    final diff = DateTime.now().difference(since);
    if (diff.inMinutes < 1) return 'agora mesmo';
    if (diff.inMinutes < 60) return 'há ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'há ${diff.inHours} h';
    return 'há ${diff.inDays} dias';
  }
}

/// Serviço da API pública Open-Meteo (sem chave). 3 endpoints:
///   1. tempo atual       (api.open-meteo.com/v1/forecast?current_weather)
///   2. previsão 7 dias   (api.open-meteo.com/v1/forecast?daily=...)
///   3. pesquisa cidade   (geocoding-api.open-meteo.com/v1/search)
/// Com cache local, rate limit e tratamento de erros.
class WeatherService {
  static const Duration _timeout = Duration(seconds: 10);

  /// Durante quanto tempo os dados guardados são considerados atuais.
  static const Duration _weatherMaxAge = Duration(minutes: 30);
  static const Duration _cityMaxAge = Duration(days: 7);

  /// Rate limit: no máximo 10 pedidos por minuto (para toda a app).
  /// É static para valer para todas as instâncias do serviço.
  static const int _maxRequestsPerMinute = 10;
  static final List<DateTime> _requestTimes = [];

  static const String _cachePrefix = 'api_cache_';

  // ---------------------------------------------------------------------------
  // Endpoint 1: tempo atual
  // ---------------------------------------------------------------------------

  /// [forceRefresh]: ignora a cache recente (botão "Atualizar").
  Future<ApiResult<Weather>> fetchCurrentWeather(
    City city, {
    bool forceRefresh = false,
  }) async {
    final url = Uri.parse(
      'https://api.open-meteo.com/v1/forecast'
      '?latitude=${city.latitudeParam}&longitude=${city.longitudeParam}'
      '&current_weather=true',
    );

    final result = await _getJson(
      url,
      maxAge: _weatherMaxAge,
      forceRefresh: forceRefresh,
    );

    // A resposta é { ..., "current_weather": { "temperature": ..., ... } }
    final current = result.data['current_weather'];
    if (current is! Map<String, dynamic>) {
      throw const AppException('Resposta inválida da API do tempo.');
    }

    return ApiResult(
      Weather.fromJson(current),
      staleSince: result.staleSince,
      warning: result.warning,
    );
  }

  // ---------------------------------------------------------------------------
  // Endpoint 2: previsão de 7 dias
  // ---------------------------------------------------------------------------

  Future<ApiResult<List<DailyForecast>>> fetchForecast(City city) async {
    final url = Uri.parse(
      'https://api.open-meteo.com/v1/forecast'
      '?latitude=${city.latitudeParam}&longitude=${city.longitudeParam}'
      '&daily=weather_code,temperature_2m_max,temperature_2m_min,'
      'precipitation_probability_max'
      '&timezone=auto&forecast_days=7',
    );

    final result = await _getJson(url, maxAge: _weatherMaxAge);

    final daily = result.data['daily'];
    if (daily is! Map<String, dynamic>) {
      throw const AppException('Resposta inválida da API do tempo.');
    }

    // Se vierem da cache, podem incluir dias que já passaram
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final days = DailyForecast.listFromJson(daily)
        .where((day) => !day.date.isBefore(todayDate))
        .toList();

    if (days.isEmpty) {
      throw const AppException('A previsão não está disponível.');
    }

    return ApiResult(
      days,
      staleSince: result.staleSince,
      warning: result.warning,
    );
  }

  // ---------------------------------------------------------------------------
  // Endpoint 3: pesquisa de cidades (geocoding)
  // ---------------------------------------------------------------------------

  /// Devolve até 5 cidades com esse nome (lista vazia se não houver).
  Future<List<City>> searchCities(String query) async {
    final name = query.trim();
    if (name.length < 2) return [];

    // Uri.https trata dos espaços e acentos (ex.: "Viana do Castelo")
    final url = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
      'name': name,
      'count': '5',
      'language': 'pt',
      'format': 'json',
    });

    final result = await _getJson(url, maxAge: _cityMaxAge);

    // Sem resultados, a API simplesmente não envia "results"
    final results = result.data['results'];
    if (results is! List) return [];

    return results
        .whereType<Map>()
        .map((map) => City.fromJson(Map<String, dynamic>.from(map)))
        .toList();
  }

  // ---------------------------------------------------------------------------
  // Cache + pedido
  // ---------------------------------------------------------------------------

  /// 1. Se houver dados guardados há menos de [maxAge], usa-os (sem rede).
  /// 2. Senão, faz o pedido e guarda a resposta.
  /// 3. Se o pedido falhar mas houver dados antigos, devolve-os com aviso.
  Future<ApiResult<Map<String, dynamic>>> _getJson(
    Uri url, {
    required Duration maxAge,
    bool forceRefresh = false,
  }) async {
    final cached = await _readCache(url);

    if (cached != null &&
        !forceRefresh &&
        DateTime.now().difference(cached.savedAt) < maxAge) {
      return ApiResult(cached.data);
    }

    try {
      final data = await _request(url);
      await _writeCache(url, data);
      return ApiResult(data);
    } on AppException catch (e) {
      if (cached != null) {
        return ApiResult(
          cached.data,
          staleSince: cached.savedAt,
          warning: e.message,
        );
      }
      rethrow;
    }
  }

  /// Faz o pedido HTTP e devolve o JSON. Converte todos os erros em
  /// AppException com mensagem em português.
  Future<Map<String, dynamic>> _request(Uri url) async {
    _checkRateLimit();

    try {
      final response = await http.get(url).timeout(_timeout);

      // 429 = a API recebeu demasiados pedidos
      if (response.statusCode == 429) {
        throw const AppException(
          'Demasiados pedidos à API do tempo. Tenta daqui a pouco.',
        );
      }
      if (response.statusCode != 200) {
        throw const AppException('A API do tempo não respondeu corretamente.');
      }

      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) {
        throw const AppException('Resposta inválida da API do tempo.');
      }
      return data;
    } on AppException {
      rethrow;
    } on TimeoutException {
      throw const AppException('Sem ligação à internet.');
    } catch (_) {
      // Ex.: sem rede (SocketException) ou JSON mal formado
      throw const AppException(
        'Não foi possível contactar a API do tempo. Verifica a internet.',
      );
    }
  }

  /// Rate limit do lado da app: conta os pedidos do último minuto.
  void _checkRateLimit() {
    final now = DateTime.now();
    _requestTimes.removeWhere(
      (time) => now.difference(time) > const Duration(minutes: 1),
    );
    if (_requestTimes.length >= _maxRequestsPerMinute) {
      throw const AppException(
        'Demasiados pedidos seguidos. Aguarda um minuto.',
      );
    }
    _requestTimes.add(now);
  }

  /// Lê da cache local a resposta guardada para este URL (null se não houver).
  Future<({Map<String, dynamic> data, DateTime savedAt})?> _readCache(
    Uri url,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_cachePrefix$url');
      if (raw == null) return null;

      final entry = jsonDecode(raw);
      if (entry is! Map<String, dynamic>) return null;

      final savedAt = entry['savedAt'];
      final data = entry['data'];
      if (savedAt is! int || data is! Map<String, dynamic>) return null;

      return (
        data: data,
        savedAt: DateTime.fromMillisecondsSinceEpoch(savedAt),
      );
    } catch (_) {
      return null; // cache estragada: faz de conta que não existe
    }
  }

  /// Guarda a resposta com a hora atual (para saber a "idade" depois).
  Future<void> _writeCache(Uri url, Map<String, dynamic> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_cachePrefix$url',
        jsonEncode({
          'savedAt': DateTime.now().millisecondsSinceEpoch,
          'data': data,
        }),
      );
    } catch (_) {
      // Se não conseguir guardar, a app funciona na mesma (só sem cache)
    }
  }
}
