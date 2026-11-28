import 'dart:convert';

import '../../../core/session/session_storage.dart';
import '../domain/animal.dart';

/// US-36: ultimo listado de animales traido del backend, guardado en el dispositivo por estado para consultarlo sin
/// conexion. Es una copia de solo lectura: no se modifica sin conexion. Se guarda con la sesion, asi que no sobrevive
/// al cierre de sesion.
class AnimalCache {
  AnimalCache(this._session);

  final SessionStorage _session;

  String _key(AnimalStatus status) => 'animals.${status.apiName}';

  Future<void> save(AnimalStatus status, List<Animal> animals) =>
      _session.writeCache(_key(status), jsonEncode([for (final animal in animals) animal.toJson()]));

  /// Null si todavia no se guardo ese estado (nunca hubo conexion) o si la copia no se pudo leer.
  List<Animal>? read(AnimalStatus status) {
    final text = _session.readCache(_key(status));
    if (text == null) return null;
    try {
      return [for (final item in jsonDecode(text) as List<dynamic>) Animal.fromJson(item as Map<String, dynamic>)];
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  /// Un animal por id, buscado en las copias de todos los estados.
  Animal? find(String id) {
    for (final status in AnimalStatus.values) {
      for (final animal in read(status) ?? const <Animal>[]) {
        if (animal.id == id) return animal;
      }
    }
    return null;
  }
}
