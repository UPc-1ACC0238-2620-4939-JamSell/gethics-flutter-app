import 'package:material_ui/material_ui.dart';

import '../../../core/common/result.dart';
import '../../livestock/domain/farm.dart';
import '../../livestock/presentation/load_error.dart';
import '../data/veterinary_repository.dart';
import '../domain/assigned_client.dart';
import '../domain/client_patient.dart';

/// US-44: detalle de un cliente asignado, con sus granjas y el resumen de sus pacientes. Las granjas y los pacientes
/// se piden a la vez. Si fallan las granjas se muestra el error con reintento; si fallan solo los pacientes, el
/// detalle se muestra igual y el resumen de pacientes queda sin dato.
class ClientDetailViewModel extends ChangeNotifier {
  ClientDetailViewModel(this._repository, this.client);

  final VeterinaryRepository _repository;
  final AssignedClient client;

  List<Farm> _farms = const [];
  List<ClientPatient>? _patients;
  bool _loading = true;
  LoadError? _error;
  bool _disposed = false;

  /// Vacio cuando el cliente no tiene granjas registradas.
  List<Farm> get farms => _farms;

  /// Null mientras carga o si no se pudo traer.
  List<ClientPatient>? get patients => _patients;
  bool get loading => _loading;
  LoadError? get error => _error;

  /// Primera carga y reintento.
  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    final results = await Future.wait([
      _repository.getClientFarms(client.clientId),
      _repository.getClientPatients(client.clientId),
    ]);
    if (_disposed) return;
    _loading = false;
    switch (results[0] as Result<List<Farm>>) {
      case Success(:final data):
        _farms = data;
      case Failure(:final message, :final isConnectionError):
        _error = LoadError(message, isConnection: isConnectionError);
    }
    if (results[1] case Success<List<ClientPatient>>(:final data)) {
      _patients = data;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
