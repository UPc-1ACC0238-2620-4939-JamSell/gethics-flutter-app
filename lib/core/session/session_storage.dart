import 'package:shared_preferences/shared_preferences.dart';

import '../common/uuid.dart';

/// Sesion del usuario guardada en el dispositivo: token JWT, id de IAM, rol y nombre para mostrar.
class SessionStorage {
  SessionStorage(this._preferences);

  static const _tokenKey = 'session.token';
  static const _userIdKey = 'session.userId';
  static const _roleKey = 'session.role';
  static const _nameKey = 'session.name';
  static const _cachePrefix = 'cache.';

  final SharedPreferences _preferences;

  String? get token => _preferences.getString(_tokenKey);

  /// Id de IAM (Long del backend, como texto). Identifica de quien son las operaciones offline (US-35); no es un
  /// ownerId ni un veterinarianId. null en una sesion iniciada antes de US-35: hasta volver a iniciar sesion no hay cola.
  String? get userId => _preferences.getString(_userIdKey);

  /// UUID con el que el backend identifica al veterinario de la sesion (parametro `veterinarianId`); null sin userId.
  String? get veterinarianId => uuidFromUserId(userId);
  String? get role => _preferences.getString(_roleKey);
  String? get name => _preferences.getString(_nameKey);

  bool get isSignedIn => (token ?? '').isNotEmpty;

  Future<void> save({required String token, String? userId, required String role, required String name}) async {
    await _preferences.setString(_tokenKey, token);
    if (userId == null) {
      await _preferences.remove(_userIdKey);
    } else {
      await _preferences.setString(_userIdKey, userId);
    }
    await _preferences.setString(_roleKey, role);
    await _preferences.setString(_nameKey, name);
  }

  /// Datos de consulta guardados para usarlos sin conexion (US-36). Pertenecen a la sesion: se borran al cerrarla.
  String? readCache(String key) => _preferences.getString('$_cachePrefix$key');

  Future<void> writeCache(String key, String value) => _preferences.setString('$_cachePrefix$key', value);

  Future<void> clear() async {
    await _preferences.remove(_tokenKey);
    await _preferences.remove(_userIdKey);
    await _preferences.remove(_roleKey);
    await _preferences.remove(_nameKey);
    for (final key in _preferences.getKeys().where((key) => key.startsWith(_cachePrefix)).toList()) {
      await _preferences.remove(key);
    }
  }
}
