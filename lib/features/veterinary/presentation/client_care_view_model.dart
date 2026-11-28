import 'package:material_ui/material_ui.dart';

import '../../../core/common/result.dart';
import '../../livestock/presentation/load_error.dart';
import '../data/veterinary_repository.dart';
import '../domain/assigned_client.dart';
import '../domain/client_care.dart';

/// US-45: historial de atenciones de un cliente asignado, de la mas reciente a la mas antigua. Las atenciones sin fecha
/// quedan al final.
class ClientCareViewModel extends ChangeNotifier {
  ClientCareViewModel(this._repository, this.client);

  final VeterinaryRepository _repository;
  final AssignedClient client;

  List<ClientCare> _care = const [];
  bool _loading = true;
  LoadError? _error;
  bool _disposed = false;

  /// Vacio cuando el cliente aun no tiene atenciones registradas.
  List<ClientCare> get care => _care;
  bool get loading => _loading;
  LoadError? get error => _error;

  /// Primera carga y reintento.
  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    final result = await _repository.getClientCare(client.clientId);
    if (_disposed) return;
    _loading = false;
    switch (result) {
      case Success(:final data):
        _care = _newestFirst(data);
      case Failure(:final message, :final isConnectionError):
        _error = LoadError(message, isConnection: isConnectionError);
    }
    notifyListeners();
  }

  static List<ClientCare> _newestFirst(List<ClientCare> care) {
    final sorted = [...care];
    sorted.sort((a, b) {
      final first = a.occurredAt;
      final second = b.occurredAt;
      if (first == null && second == null) return 0;
      if (first == null) return 1;
      if (second == null) return -1;
      return second.compareTo(first);
    });
    return sorted;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
