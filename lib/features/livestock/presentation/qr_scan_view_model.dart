import 'package:material_ui/material_ui.dart';

import '../../../core/common/result.dart';
import '../data/livestock_repository.dart';
import '../domain/animal.dart';
import 'load_error.dart';

/// US-29: identifica un animal por el codigo de su QR. El codigo llega de la camara o escrito a mano; mientras se
/// consulta uno, los demas que lee la camara se ignoran (la camara repite la misma lectura varias veces por segundo).
class QrScanViewModel extends ChangeNotifier {
  QrScanViewModel(this._repository);

  final LivestockRepository _repository;

  bool _lookingUp = false;
  Animal? _animal;
  LoadError? _error;
  String? _lastCode;
  bool _disposed = false;

  bool get lookingUp => _lookingUp;

  /// Animal identificado; la pantalla lo recibe y abre su ficha.
  Animal? get animal => _animal;

  /// Error de la ultima lectura (codigo sin animal o sin conexion); se limpia al leer otro codigo.
  LoadError? get error => _error;

  /// Busca el animal del [code]. Un codigo vacio o una consulta en curso no hacen nada.
  Future<void> lookup(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty || _lookingUp || _animal != null) return;
    // La camara sigue leyendo el mismo QR sin animal: no se vuelve a consultar hasta que cambie el codigo.
    if (_error != null && trimmed == _lastCode) return;
    _lastCode = trimmed;
    _lookingUp = true;
    _error = null;
    notifyListeners();
    final result = await _repository.getAnimalByQrCode(trimmed);
    if (_disposed) return;
    _lookingUp = false;
    switch (result) {
      case Success(:final data):
        _animal = data;
      case Failure(:final message, :final isConnectionError):
        _error = LoadError(message, isConnection: isConnectionError);
    }
    notifyListeners();
  }

  /// Vuelve a escanear despues de un error o de cerrar la ficha.
  void reset() {
    _animal = null;
    _error = null;
    _lastCode = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
