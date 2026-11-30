import '../../../core/common/result.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../domain/animal.dart';
import '../domain/farm.dart';
import 'animal_cache.dart';

/// Animales y granjas: GET api/v1/animals, GET api/v1/animals/{id} y GET api/v1/farms/{id}. Solo lectura.
class LivestockRepository {
  LivestockRepository(this._api, {AnimalCache? cache}) : _cache = cache; // ignore: prefer_initializing_formals

  final ApiClient _api;

  /// US-36: copia local para consultar animales sin conexion; null = sin copia (como antes de US-36).
  final AnimalCache? _cache;

  /// true cuando la ultima consulta (listado o ficha) no tuvo conexion y se respondio con la copia guardada.
  bool servedFromCache = false;

  /// [search] busca por arete, nombre o raza (el backend ignora mayusculas); sin texto no se envia el parametro.
  Future<Result<List<Animal>>> getAnimals({String? search, AnimalStatus status = AnimalStatus.active}) async {
    final criterion = search?.trim() ?? '';
    try {
      final json = await _api.get(
        'api/v1/animals',
        query: {if (criterion.isNotEmpty) 'search': criterion, 'status': status.apiName},
      ) as Map<String, dynamic>;
      final animals = (json['animals'] as List<dynamic>? ?? const [])
          .map((item) => Animal.fromJson(item as Map<String, dynamic>))
          .toList();
      servedFromCache = false;
      // Solo el listado completo del estado se guarda: una busqueda es un subconjunto y no debe reemplazarlo.
      if (criterion.isEmpty) await _cache?.save(status, animals);
      return Success(animals);
    } on ApiException catch (e) {
      // US-36: sin conexion se responde con el ultimo listado guardado de ese estado, filtrado aqui por la busqueda.
      final cached = e.isConnectionError ? _cache?.read(status) : null;
      if (cached != null) {
        servedFromCache = true;
        return Success(_matching(cached, criterion));
      }
      servedFromCache = false;
      return Failure(e.message, isConnectionError: e.isConnectionError);
    }
  }

  /// Misma busqueda del backend (arete, nombre o raza, sin distinguir mayusculas) sobre la copia local.
  static List<Animal> _matching(List<Animal> animals, String criterion) {
    if (criterion.isEmpty) return animals;
    final text = criterion.toLowerCase();
    return animals
        .where((animal) => [animal.tag, animal.name ?? '', animal.breed].any((field) => field.toLowerCase().contains(text)))
        .toList();
  }

  /// 404 si el animal no existe. Sin conexion se responde con la copia guardada del animal, si la hay.
  Future<Result<Animal>> getAnimal(String id) async {
    try {
      final json = await _api.get('api/v1/animals/$id') as Map<String, dynamic>;
      servedFromCache = false;
      return Success(Animal.fromJson(json));
    } on ApiException catch (e) {
      final cached = e.isConnectionError ? _cache?.find(id) : null;
      if (cached != null) {
        servedFromCache = true;
        return Success(cached);
      }
      servedFromCache = false;
      return Failure(e.message, isConnectionError: e.isConnectionError);
    }
  }

  /// US-29: animal identificado por el codigo de su QR (GET api/v1/animals/qr/{code}); 404 si ningun animal lo tiene.
  Future<Result<Animal>> getAnimalByQrCode(String code) async {
    try {
      final json = await _api.get('api/v1/animals/qr/${Uri.encodeComponent(code.trim())}') as Map<String, dynamic>;
      return Success(Animal.fromJson(json));
    } on ApiException catch (e) {
      return Failure(e.message, isConnectionError: e.isConnectionError);
    }
  }

  /// 404 si la granja no existe, 400 si el id no es un UUID.
  Future<Result<Farm>> getFarm(String id) async {
    try {
      final json = await _api.get('api/v1/farms/$id') as Map<String, dynamic>;
      return Success(Farm.fromJson(json));
    } on ApiException catch (e) {
      return Failure(e.message, isConnectionError: e.isConnectionError);
    }
  }
}
