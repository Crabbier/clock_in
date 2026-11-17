import 'package:clock_in_clock_out/location/address_geocoding_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('AddressGeocodingService', () {
    test('returns coordinates for the first address match', () async {
      final client = MockClient((request) async {
        expect(request.url.host, 'nominatim.openstreetmap.org');
        expect(request.url.queryParameters['q'], '123 Main Street, Toronto');
        expect(request.url.queryParameters['format'], 'jsonv2');
        return http.Response('[{"lat":"43.6532","lon":"-79.3832"}]', 200);
      });
      final service = AddressGeocodingService(client: client);

      final result = await service.findCoordinates('123 Main Street, Toronto');

      expect(result.latitude, 43.6532);
      expect(result.longitude, -79.3832);
    });

    test('reports when no address match is found', () async {
      final service = AddressGeocodingService(
        client: MockClient((_) async => http.Response('[]', 200)),
      );

      expect(
        () => service.findCoordinates('Unknown address'),
        throwsA(
          isA<AddressGeocodingException>().having(
            (error) => error.message,
            'message',
            contains('No se encontraron coordenadas'),
          ),
        ),
      );
    });

    test('rejects invalid coordinates from the geocoding provider', () async {
      final service = AddressGeocodingService(
        client: MockClient(
          (_) async => http.Response('[{"lat":"91","lon":"-79"}]', 200),
        ),
      );

      expect(
        () => service.findCoordinates('123 Main Street, Toronto'),
        throwsA(isA<AddressGeocodingException>()),
      );
    });
  });
}
