import 'package:flutter_test/flutter_test.dart';
import 'package:gethics/core/common/result.dart';
import 'package:gethics/core/common/uuid.dart';
import 'package:gethics/core/network/api_client.dart';
import 'package:gethics/core/session/session_storage.dart';
import 'package:gethics/features/veterinary/data/veterinary_repository.dart';
import 'package:gethics/features/veterinary/domain/assigned_client.dart';
import 'package:gethics/features/veterinary/presentation/assigned_clients_view_model.dart';
import 'package:gethics/features/veterinary/presentation/client_detail_view_model.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
const _vetId = '00000000-0000-4000-8000-00000000000c';
const _clientsJson = '{"clients":[{"assignmentId":"as-1","clientId":"c1234567-89ab","location":"Jauja, Junin",'
    '"assignedAt":"2026-11-02T10:00:00Z"}],"message":null}';
const _farmsJson = '{"farms":[{"id":"f1","ownerId":"c1","name":"Fundo Sur","location":"Jauja","sizeHectares":12.5,'
    '"status":"ACTIVE"}],"message":null}';
const _noFarmsJson = '{"farms":[],"message":"No hay granjas registradas."}';
const _patientsJson = '{"patients":[{"patientId":"p1","name":null,"tag":"MX-1","breed":"Holstein","status":"ACTIVE",'
    '"totalClinicalEvents":3,"lastEventDate":"2026-10-20","lastEventType":"VACCINATION"}],"message":null}';

const _client = AssignedClient(assignmentId: 'as-1', clientId: 'c1', location: 'Jauja, Junin');

http.Response _ok(String body) => http.Response(body, 200, headers: _jsonHeaders);

Future<VeterinaryRepository> _repository(
  Future<http.Response> Function(http.Request) handler, {
  String? userId = '12',
  List<http.Request>? sent,
}) async {
  SharedPreferences.setMockInitialValues({'session.token': 't', 'session.userId': ?userId});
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

void main() {
  test('uuidFromUserId pasa el id de IAM a hexadecimal en un UUID', () {
    expect(uuidFromUserId('12'), _vetId);
    expect(uuidFromUserId('255'), '00000000-0000-4000-8000-0000000000ff');
    expect(uuidFromUserId(null), isNull);
    expect(uuidFromUserId('abc'), isNull);
    expect(uuidFromUserId('0'), isNull);
  });

  group('VeterinaryRepository', () {
    test('getAssignedClients envia el veterinarianId de la sesion y devuelve los clientes', () async {
      final sent = <http.Request>[];
      final repository = await _repository((_) async => _ok(_clientsJson), sent: sent);

      final result = await repository.getAssignedClients();

      expect(sent.single.url.path, '/api/v1/vet/clients');
      expect(sent.single.url.queryParameters, {'veterinarianId': _vetId});
      final clients = (result as Success<List<AssignedClient>>).data;
      expect(clients.single.location, 'Jauja, Junin');
      expect(clients.single.shortCode, 'c1234567');
    });

    test('sin userId en la sesion no consulta y devuelve el error generico', () async {
      final sent = <http.Request>[];
      final repository = await _repository((_) async => _ok(_clientsJson), userId: null, sent: sent);

      final result = await repository.getAssignedClients();

      expect(sent, isEmpty);
      expect((result as Failure).message, isEmpty);
    });

    test('getClientFarms usa el id del cliente como ownerId', () async {
      final sent = <http.Request>[];
      final repository = await _repository((_) async => _ok(_farmsJson), sent: sent);

      await repository.getClientFarms('c1');

      expect(sent.single.url.path, '/api/v1/farms');
      expect(sent.single.url.queryParameters, {'ownerId': 'c1'});
    });

    test('un error del backend devuelve su message', () async {
      final repository = await _repository(
        (_) async => http.Response('{"message":"Client not assigned"}', 403, headers: _jsonHeaders),
      );

      final result = await repository.getClientPatients('c1');

      expect((result as Failure).message, 'Client not assigned');
    });
  });

  group('AssignedClientsViewModel', () {
    test('load trae los clientes asignados', () async {
      final repository = await _repository((_) async => _ok(_clientsJson));
      final viewModel = AssignedClientsViewModel(repository);

      expect(viewModel.loading, isTrue);
      await viewModel.load();

      expect(viewModel.loading, isFalse);
      expect(viewModel.clients, hasLength(1));
      expect(viewModel.error, isNull);
    });

    test('sin clientes queda la lista vacia sin error', () async {
      final repository = await _repository((_) async => _ok('{"clients":[],"message":"No linked clients"}'));
      final viewModel = AssignedClientsViewModel(repository);

      await viewModel.load();

      expect(viewModel.clients, isEmpty);
      expect(viewModel.error, isNull);
    });

    test('un fallo de conexion se marca como error de conexion', () async {
      final repository = await _repository((_) async => throw http.ClientException('sin red'));
      final viewModel = AssignedClientsViewModel(repository);

      await viewModel.load();

      expect(viewModel.error?.isConnection, isTrue);
    });
  });

  group('ClientDetailViewModel', () {
    test('load trae las granjas y los pacientes del cliente', () async {
      final repository = await _repository(
        (request) async => _ok(request.url.path.startsWith('/api/v1/farms') ? _farmsJson : _patientsJson),
      );
      final viewModel = ClientDetailViewModel(repository, _client);

      await viewModel.load();

      expect(viewModel.farms.single.name, 'Fundo Sur');
      expect(viewModel.patients?.single.totalClinicalEvents, 3);
      expect(viewModel.error, isNull);
    });

    test('un cliente sin granjas queda con la lista vacia y sin error', () async {
      final repository = await _repository(
        (request) async => _ok(request.url.path.startsWith('/api/v1/farms') ? _noFarmsJson : _patientsJson),
      );
      final viewModel = ClientDetailViewModel(repository, _client);

      await viewModel.load();

      expect(viewModel.farms, isEmpty);
      expect(viewModel.error, isNull);
      expect(viewModel.patients, hasLength(1));
    });

    test('si fallan solo los pacientes el detalle se muestra igual', () async {
      final repository = await _repository(
        (request) async => request.url.path.startsWith('/api/v1/farms')
            ? _ok(_farmsJson)
            : http.Response('{"message":"x"}', 403, headers: _jsonHeaders),
      );
      final viewModel = ClientDetailViewModel(repository, _client);

      await viewModel.load();

      expect(viewModel.error, isNull);
      expect(viewModel.farms, hasLength(1));
      expect(viewModel.patients, isNull);
    });

    test('si fallan las granjas queda el error y se puede reintentar', () async {
      var failing = true;
      final repository = await _repository((request) async {
        if (request.url.path.startsWith('/api/v1/farms')) {
          return failing ? http.Response('{"message":"boom"}', 500, headers: _jsonHeaders) : _ok(_farmsJson);
        }
        return _ok(_patientsJson);
      });
      final viewModel = ClientDetailViewModel(repository, _client);

      await viewModel.load();
      expect(viewModel.error?.message, 'boom');

      failing = false;
      await viewModel.load();
      expect(viewModel.error, isNull);
      expect(viewModel.farms, hasLength(1));
    });
  });
}
