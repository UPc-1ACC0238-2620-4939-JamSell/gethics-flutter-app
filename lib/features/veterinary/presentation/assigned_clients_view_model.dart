import 'package:material_ui/material_ui.dart';

import '../../../core/common/result.dart';
import '../../livestock/presentation/load_error.dart';
import '../data/veterinary_repository.dart';
import '../domain/assigned_client.dart';

/// Lista de clientes asignados al veterinario, de donde se abre el detalle de cada cliente (US-44).
class AssignedClientsViewModel extends ChangeNotifier {
  AssignedClientsViewModel(this._repository);

  final VeterinaryRepository _repository;

  List<AssignedClient> _clients = const [];
  bool _loading = true;
  LoadError? _error;
  bool _disposed = false;

  List<AssignedClient> get clients => _clients;
  bool get loading => _loading;
  LoadError? get error => _error;

  /// Primera carga y reintento.
  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    final result = await _repository.getAssignedClients();
    if (_disposed) return;
    _loading = false;
    switch (result) {
      case Success(:final data):
        _clients = data;
      case Failure(:final message, :final isConnectionError):
        _error = LoadError(message, isConnection: isConnectionError);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
