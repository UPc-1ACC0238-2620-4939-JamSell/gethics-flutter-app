import 'package:flutter_test/flutter_test.dart';
import 'package:gethics/core/common/result.dart';
import 'package:gethics/core/network/api_client.dart';
import 'package:gethics/core/session/session_storage.dart';
import 'package:gethics/features/livestock/data/animal_cache.dart';
import 'package:gethics/features/livestock/data/livestock_repository.dart';
import 'package:gethics/features/livestock/domain/animal.dart';
import 'package:gethics/features/livestock/presentation/animal_detail_view_model.dart';
import 'package:gethics/features/livestock/presentation/animal_list_view_model.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

String _animalJson(String id, String tag, {String breed = 'Holstein', String status = 'ACTIVE'}) =>
    '{"id":"$id","farmId":null,"tag":"$tag","qrCode":"GTH-$id","name":null,"breed":"$breed","sex":"FEMALE",'
    '"birthDate":"2022-05-12","initialWeightKg":650.5,"photoUrl":null,"status":"$status"}';

/// Backend que se puede "desconectar": con [online] en false toda consulta falla como sin red.
class _Backend {
  bool online = true;
  final animals = [_animalJson('a1', 'MX-1'), _animalJson('a2', 'MX-2', breed: 'Brown Swiss')];

  Future<http.Response> handle(http.Request request) async {
    if (!online) throw http.ClientException('sin red');
    final path = request.url.path;
    if (path == '/api/v1/animals') {
      return http.Response('{"animals":[${animals.join(',')}],"message":null}', 200, headers: _jsonHeaders);
    }
    final id = path.split('/').last;
    final found = animals.where((json) => json.contains('"id":"$id"'));
    return found.isEmpty
        ? http.Response('{"message":"Animal not found"}', 404, headers: _jsonHeaders)
        : http.Response(found.first, 200, headers: _jsonHeaders);
  }
}

Future<({LivestockRepository repository, _Backend backend, SessionStorage session})> _setup({bool cache = true}) async {
  SharedPreferences.setMockInitialValues({'session.token': 't', 'session.userId': '1'});
  final session = SessionStorage(await SharedPreferences.getInstance());
  final backend = _Backend();
  final repository = LivestockRepository(
    ApiClient(baseUrl: 'https://api.example.com', client: MockClient(backend.handle)),
    cache: cache ? AnimalCache(session) : null,
  );
  return (repository: repository, backend: backend, session: session);
}

void main() {
  group('LivestockRepository sin conexion', () {
    test('con red devuelve los animales del backend y no marca copia', () async {
      final setup = await _setup();

      final result = await setup.repository.getAnimals();

      expect((result as Success<List<Animal>>).data, hasLength(2));
      expect(setup.repository.servedFromCache, isFalse);
    });

    test('sin red devuelve el ultimo listado guardado y lo marca como copia', () async {
      final setup = await _setup();
      await setup.repository.getAnimals();
      setup.backend.online = false;

      final result = await setup.repository.getAnimals();

      final animals = (result as Success<List<Animal>>).data;
      expect(animals.map((animal) => animal.tag), ['MX-1', 'MX-2']);
      expect(animals.first.weightKg, 650.5);
      expect(animals.first.birthDate, DateTime(2022, 5, 12));
      expect(setup.repository.servedFromCache, isTrue);
    });

    test('sin red la busqueda filtra la copia por arete, nombre o raza sin distinguir mayusculas', () async {
      final setup = await _setup();
      await setup.repository.getAnimals();
      setup.backend.online = false;

      final byBreed = await setup.repository.getAnimals(search: 'brown');
      final byTag = await setup.repository.getAnimals(search: 'mx-1');
      final none = await setup.repository.getAnimals(search: 'zzz');

      expect((byBreed as Success<List<Animal>>).data.single.tag, 'MX-2');
      expect((byTag as Success<List<Animal>>).data.single.tag, 'MX-1');
      expect((none as Success<List<Animal>>).data, isEmpty);
    });

    test('una busqueda con red no reemplaza el listado guardado', () async {
      final setup = await _setup();
      await setup.repository.getAnimals();
      await setup.repository.getAnimals(search: 'mx-1');
      setup.backend.online = false;

      final result = await setup.repository.getAnimals();

      expect((result as Success<List<Animal>>).data, hasLength(2));
    });

    test('la copia es por estado: sin guardar ese estado hay error de conexion', () async {
      final setup = await _setup();
      await setup.repository.getAnimals();
      setup.backend.online = false;

      final result = await setup.repository.getAnimals(status: AnimalStatus.sold);

      expect((result as Failure).isConnectionError, isTrue);
      expect(setup.repository.servedFromCache, isFalse);
    });

    test('sin copia guardada y sin red devuelve el error de conexion', () async {
      final setup = await _setup();
      setup.backend.online = false;

      final result = await setup.repository.getAnimals();

      expect((result as Failure).isConnectionError, isTrue);
    });

    test('sin cache configurada se comporta como antes: error de conexion', () async {
      final setup = await _setup(cache: false);
      await setup.repository.getAnimals();
      setup.backend.online = false;

      final result = await setup.repository.getAnimals();

      expect((result as Failure).isConnectionError, isTrue);
    });

    test('un error del backend con red no usa la copia', () async {
      final setup = await _setup();
      await setup.repository.getAnimals();

      final result = await setup.repository.getAnimal('desconocido');

      expect((result as Failure).message, 'Animal not found');
      expect(setup.repository.servedFromCache, isFalse);
    });

    test('la ficha de un animal se consulta sin red con la copia del listado', () async {
      final setup = await _setup();
      await setup.repository.getAnimals();
      setup.backend.online = false;

      final result = await setup.repository.getAnimal('a2');

      expect((result as Success<Animal>).data.breed, 'Brown Swiss');
      expect(setup.repository.servedFromCache, isTrue);
    });

    test('cerrar la sesion borra la copia guardada', () async {
      final setup = await _setup();
      await setup.repository.getAnimals();

      await setup.session.clear();
      setup.backend.online = false;
      final result = await setup.repository.getAnimals();

      expect((result as Failure).isConnectionError, isTrue);
    });
  });

  group('ViewModels sin conexion', () {
    test('la lista marca offline cuando sale de la copia y deja de marcarlo al recuperar la red', () async {
      final setup = await _setup();
      final viewModel = AnimalListViewModel(setup.repository);
      await viewModel.load();
      expect(viewModel.offline, isFalse);

      setup.backend.online = false;
      await viewModel.load();
      expect(viewModel.offline, isTrue);
      expect(viewModel.animals, hasLength(2));
      expect(viewModel.error, isNull);

      setup.backend.online = true;
      await viewModel.load();
      expect(viewModel.offline, isFalse);
    });

    test('la ficha marca offline cuando sale de la copia', () async {
      final setup = await _setup();
      await setup.repository.getAnimals();
      setup.backend.online = false;
      final viewModel = AnimalDetailViewModel(setup.repository, 'a1');

      await viewModel.load();

      expect(viewModel.offline, isTrue);
      expect(viewModel.animal?.tag, 'MX-1');
      expect(viewModel.error, isNull);
    });
  });
}
