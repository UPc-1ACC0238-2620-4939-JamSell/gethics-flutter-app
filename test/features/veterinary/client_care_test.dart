import 'package:flutter_test/flutter_test.dart';
import 'package:gethics/core/common/result.dart';
import 'package:gethics/core/network/api_client.dart';
import 'package:gethics/core/session/session_storage.dart';
import 'package:gethics/features/veterinary/data/veterinary_repository.dart';
import 'package:gethics/features/veterinary/domain/assigned_client.dart';
import 'package:gethics/features/veterinary/domain/client_care.dart';
import 'package:gethics/features/veterinary/presentation/client_care_page.dart';
import 'package:gethics/features/veterinary/presentation/client_care_view_model.dart';
import 'package:gethics/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
const _client = AssignedClient(assignmentId: 'as-1', clientId: 'c1');

// Desordenado a proposito: el ViewModel debe mostrar primero la atencion mas reciente y dejar sin fecha al final.
const _careJson = '{"care":['
    '{"id":"k1","patientId":"p1","patientTag":"MX-1","diagnosis":"Cojera","treatment":"Antiinflamatorio",'
    '"nextControlDate":null,"occurredAt":"2026-09-01T10:00:00Z"},'
    '{"id":"k2","patientId":"p2","patientTag":"MX-2","diagnosis":"Mastitis","treatment":"Antibiotico",'
    '"nextControlDate":"2026-12-10","occurredAt":"2026-11-05T09:30:00Z"},'
    '{"id":"k3","patientId":"p2","patientTag":"MX-2","diagnosis":"Revision","treatment":"Ninguno",'
    '"nextControlDate":null,"occurredAt":null}],"message":null}';
const _emptyJson = '{"care":[],"message":"No care records"}';

http.Response _ok(String body) => http.Response(body, 200, headers: _jsonHeaders);

Future<VeterinaryRepository> _repository(Future<http.Response> Function(http.Request) handler,
    {List<http.Request>? sent}) async {
  SharedPreferences.setMockInitialValues({'session.token': 't', 'session.userId': '12'});
  final session = SessionStorage(await SharedPreferences.getInstance());
  return VeterinaryRepository(
    ApiClient(
      baseUrl: 'https://api.example.com',
      client: MockClient((request) {
        sent?.add(request);
        return handler(request);
      }),
    ),
    session,
  );
}

Widget _app(VeterinaryRepository repository, {Locale locale = const Locale('es')}) => MaterialApp(
      locale: locale,
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: ChangeNotifierProvider(
        create: (_) => ClientCareViewModel(repository, _client)..load(),
        child: const ClientCarePage(),
      ),
    );

void main() {
  group('VeterinaryRepository.getClientCare', () {
    test('pide las atenciones del cliente con el veterinarianId de la sesion', () async {
      final sent = <http.Request>[];
      final repository = await _repository((_) async => _ok(_careJson), sent: sent);

      final result = await repository.getClientCare('c1');

      expect(sent.single.url.path, '/api/v1/vet/clients/c1/care');
      expect(sent.single.url.queryParameters, {'veterinarianId': '00000000-0000-4000-8000-00000000000c'});
      final care = (result as Success<List<ClientCare>>).data;
      expect(care, hasLength(3));
      expect(care.first.diagnosis, 'Cojera');
      expect(care.first.patientTag, 'MX-1');
    });

    test('un 403 devuelve el message del backend', () async {
      final repository = await _repository(
        (_) async => http.Response('{"message":"Client not assigned"}', 403, headers: _jsonHeaders),
      );

      final result = await repository.getClientCare('c1');

      expect((result as Failure).message, 'Client not assigned');
    });
  });

  group('ClientCareViewModel', () {
    test('ordena las atenciones de la mas reciente a la mas antigua y deja sin fecha al final', () async {
      final viewModel = ClientCareViewModel(await _repository((_) async => _ok(_careJson)), _client);

      await viewModel.load();

      expect(viewModel.care.map((care) => care.id), ['k2', 'k1', 'k3']);
      expect(viewModel.error, isNull);
    });

    test('un cliente sin atenciones queda con la lista vacia y sin error', () async {
      final viewModel = ClientCareViewModel(await _repository((_) async => _ok(_emptyJson)), _client);

      await viewModel.load();

      expect(viewModel.care, isEmpty);
      expect(viewModel.error, isNull);
    });

    test('un fallo de red queda como error de conexion y se puede reintentar', () async {
      var offline = true;
      final repository = await _repository((_) async {
        if (offline) throw http.ClientException('sin red');
        return _ok(_careJson);
      });
      final viewModel = ClientCareViewModel(repository, _client);

      await viewModel.load();
      expect(viewModel.error?.isConnection, isTrue);

      offline = false;
      await viewModel.load();
      expect(viewModel.error, isNull);
      expect(viewModel.care, hasLength(3));
    });
  });

  group('ClientCarePage', () {
    testWidgets('lista las atenciones con el arete, el diagnostico y el tratamiento', (tester) async {
      await tester.pumpWidget(_app(await _repository((_) async => _ok(_careJson))));
      await tester.pumpAndSettle();

      expect(find.text('Historial de atenciones'), findsOneWidget);
      expect(find.text('Mastitis'), findsOneWidget);
      expect(find.textContaining('MX-2 · 05/11/2026'), findsOneWidget);
      expect(find.textContaining('Tratamiento: Antibiotico'), findsOneWidget);
      expect(find.textContaining('Próximo control: 10/12/2026'), findsOneWidget);
    });

    testWidgets('sin atenciones muestra el mensaje de historial vacio', (tester) async {
      await tester.pumpWidget(_app(await _repository((_) async => _ok(_emptyJson))));
      await tester.pumpAndSettle();

      expect(find.text('Este cliente aún no tiene atenciones registradas.'), findsOneWidget);
    });

    testWidgets('con un error de red muestra el aviso y Reintentar', (tester) async {
      await tester.pumpWidget(_app(await _repository((_) async => throw http.ClientException('sin red'))));
      await tester.pumpAndSettle();

      expect(find.text('No se pudo conectar con el servidor.'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('en ingles usa los textos en ingles', (tester) async {
      await tester.pumpWidget(_app(await _repository((_) async => _ok(_emptyJson)), locale: const Locale('en')));
      await tester.pumpAndSettle();

      expect(find.text('Care history'), findsOneWidget);
      expect(find.text('This client has no registered care yet.'), findsOneWidget);
    });
  });
}
