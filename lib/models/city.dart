/// Cidade usada para o tempo (vinda da pesquisa da API de geocoding).
class City {
  final String name;
  final String? region;
  final String? country;
  final double latitude;
  final double longitude;

  const City({
    required this.name,
    this.region,
    this.country,
    required this.latitude,
    required this.longitude,
  });

  /// Cidade por defeito (a do Projeto 1).
  static const City lisbon = City(
    name: 'Lisboa',
    region: 'Lisboa',
    country: 'Portugal',
    latitude: 38.72,
    longitude: -9.14,
  );

  /// Ex.: "Porto, Portugal" (não repete a região se for igual ao nome).
  String get label {
    final parts = [
      name,
      if (region != null && region != name) region!,
      ?country,
    ];
    return parts.join(', ');
  }

  /// Coordenadas com 2 casas decimais (para o URL e para a cache).
  String get latitudeParam => latitude.toStringAsFixed(2);
  String get longitudeParam => longitude.toStringAsFixed(2);

  /// Cria a cidade a partir de um resultado do endpoint de geocoding.
  factory City.fromJson(Map<String, dynamic> json) {
    return City(
      name: json['name'] as String? ?? '—',
      region: json['admin1'] as String?,
      country: json['country'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
    );
  }

  /// Lê a cidade guardada nas preferências (Lisboa se não houver).
  factory City.fromMap(Map<String, dynamic>? map) {
    final name = map?['name'];
    final latitude = map?['latitude'];
    final longitude = map?['longitude'];
    if (name is! String || latitude is! num || longitude is! num) {
      return lisbon;
    }
    return City(
      name: name,
      region: map?['region'] as String?,
      country: map?['country'] as String?,
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'region': region,
    'country': country,
    'latitude': latitude,
    'longitude': longitude,
  };

  // Duas cidades são iguais se tiverem o mesmo nome e coordenadas
  // (usado para saber se a cidade mudou nas Definições).
  @override
  bool operator ==(Object other) =>
      other is City &&
      other.name == name &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(name, latitude, longitude);
}
