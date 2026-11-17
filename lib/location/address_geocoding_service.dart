import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class AddressGeocodingException implements Exception {
  const AddressGeocodingException(this.message);

  final String message;

  @override
  String toString() => message;
}

class GeocodedAddress {
  const GeocodedAddress({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

class AddressGeocodingService {
  AddressGeocodingService({http.Client? client})
    : _client = client ?? http.Client(),
      _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;

  Future<GeocodedAddress> findCoordinates(String address) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': address,
      'format': 'jsonv2',
      'limit': '1',
    });

    late final http.Response response;
    try {
      response = await _client
          .get(
            uri,
            headers: const {
              'Accept': 'application/json',
              'User-Agent': 'ClockInClockOut/1.0 (branch address lookup)',
            },
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const AddressGeocodingException(
        'La búsqueda de dirección tardó demasiado. Inténtalo de nuevo.',
      );
    } on http.ClientException {
      throw const AddressGeocodingException(
        'No se pudo conectar para buscar la dirección. Revisa tu conexión.',
      );
    }

    if (response.statusCode == 429) {
      throw const AddressGeocodingException(
        'Se hicieron demasiadas búsquedas. Espera un momento e inténtalo de nuevo.',
      );
    }
    if (response.statusCode != 200) {
      throw const AddressGeocodingException(
        'No se pudo buscar la dirección. Inténtalo de nuevo más tarde.',
      );
    }

    late final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const AddressGeocodingException(
        'El servicio de direcciones devolvió una respuesta inválida.',
      );
    }

    if (decoded is! List || decoded.isEmpty || decoded.first is! Map) {
      throw const AddressGeocodingException(
        'No se encontraron coordenadas para esa dirección. Verifica la dirección e inténtalo de nuevo.',
      );
    }

    final result = decoded.first as Map;
    final latitude = double.tryParse(result['lat']?.toString() ?? '');
    final longitude = double.tryParse(result['lon']?.toString() ?? '');
    if (latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw const AddressGeocodingException(
        'El servicio de direcciones devolvió coordenadas inválidas.',
      );
    }

    return GeocodedAddress(latitude: latitude, longitude: longitude);
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }
}
