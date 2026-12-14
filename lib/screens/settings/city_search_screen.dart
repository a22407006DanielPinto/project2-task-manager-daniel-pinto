import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/city.dart';
import '../../providers/settings_provider.dart';
import '../../services/firestore_service.dart';
import '../../services/weather_service.dart';
import '../../widgets/message_view.dart';

/// Pesquisa de cidades (endpoint 3: geocoding da Open-Meteo).
class CitySearchScreen extends StatefulWidget {
  const CitySearchScreen({super.key});

  @override
  State<CitySearchScreen> createState() => _CitySearchScreenState();
}

class _CitySearchScreenState extends State<CitySearchScreen> {
  final WeatherService _service = WeatherService();
  final _controller = TextEditingController();

  /// Espera que o utilizador pare de escrever antes de pesquisar
  /// (evita um pedido à API por cada letra).
  Timer? _debounce;

  List<City> _results = [];
  bool _isLoading = false;
  String? _error;

  /// Último texto pesquisado (para ignorar respostas antigas).
  String _lastQuery = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () => _search(text));
  }

  Future<void> _search(String text) async {
    final query = text.trim();

    if (query.length < 2) {
      setState(() {
        _lastQuery = query;
        _results = [];
        _error = null;
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _lastQuery = query;
      _isLoading = true;
      _error = null;
    });

    try {
      final results = await _service.searchCities(query);
      // Se entretanto o utilizador escreveu outra coisa, ignora
      if (!mounted || query != _lastQuery) return;
      setState(() {
        _results = results;
        _isLoading = false;
      });
    } on AppException catch (e) {
      if (!mounted || query != _lastQuery) return;
      setState(() {
        _results = [];
        _error = e.message;
        _isLoading = false;
      });
    }
  }

  void _select(City city) {
    context.read<SettingsProvider>().setCity(city);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Cidade do tempo: ${city.name}.')));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Escolher cidade')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  hintText: 'Ex.: Porto, Coimbra, Faro...',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
                onChanged: _onChanged,
                onSubmitted: (text) {
                  _debounce?.cancel();
                  _search(text);
                },
              ),
            ),
            if (_isLoading) const LinearProgressIndicator(),
            Expanded(child: _buildResults()),
          ],
        ),
      ),
    );
  }

  Widget _buildResults() {
    final error = _error;
    if (error != null) {
      return MessageView(
        icon: Icons.cloud_off,
        color: Colors.red,
        message: error,
      );
    }

    if (_lastQuery.length < 2) {
      return const MessageView(
        icon: Icons.location_city,
        message: 'Escreve pelo menos 2 letras do nome da cidade.',
      );
    }

    if (_isLoading) return const SizedBox.shrink();

    if (_results.isEmpty) {
      return const MessageView(
        icon: Icons.search_off,
        message: 'Nenhuma cidade encontrada.',
      );
    }

    final current = context.watch<SettingsProvider>().city;

    return ListView.builder(
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final city = _results[index];
        final details = [
          if (city.region != null) city.region!,
          if (city.country != null) city.country!,
        ].join(', ');

        return ListTile(
          leading: const Icon(Icons.location_on),
          title: Text(city.name),
          subtitle: details.isNotEmpty ? Text(details) : null,
          trailing: city == current
              ? const Icon(Icons.check, color: Colors.green)
              : null,
          onTap: () => _select(city),
        );
      },
    );
  }
}
