import '../../../core/common/result.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/session/session_storage.dart';
import '../../livestock/domain/farm.dart';
import '../domain/assigned_client.dart';
import '../domain/client_care.dart';
import '../domain/client_patient.dart';

/// Clientes del veterinario: GET api/v1/vet/clients, GET api/v1/farms?ownerId= y GET api/v1/vet/clients/{id}/animals.
/// El `veterinarianId` sale de la sesion; sin el no se consulta y se devuelve el error generico.
class VeterinaryRepository {
  VeterinaryRepository(this._api, this._session);

  final ApiClient _api;
  final SessionStorage _session;

  /// Clientes con asignacion activa; vacio cuando el veterinario aun no tiene clientes.
  Future<Result<List<AssignedClient>>> getAssignedClients() async {
    final veterinarianId = _session.veterinarianId;
    if (veterinarianId == null) return const Failure('');
    try {
      final json = await _api.get('api/v1/vet/clients', query: {'veterinarianId': veterinarianId}) as Map<String, dynamic>;
      final clients = (json['clients'] as List<dynamic>? ?? const [])
          .map((item) => AssignedClient.fromJson(item as Map<String, dynamic>))
          .toList();
      return Success(clients);
    } on ApiException catch (e) {
      return Failure(e.message, isConnectionError: e.isConnectionError);
    }
  }

  /// Granjas del cliente (el id del cliente es el ownerId de sus granjas); vacio si no tiene.
  Future<Result<List<Farm>>> getClientFarms(String clientId) async {
    try {
      final json = await _api.get('api/v1/farms', query: {'ownerId': clientId}) as Map<String, dynamic>;
      final farms = (json['farms'] as List<dynamic>? ?? const [])
          .map((item) => Farm.fromJson(item as Map<String, dynamic>))
          .toList();
      return Success(farms);
    } on ApiException catch (e) {
      return Failure(e.message, isConnectionError: e.isConnectionError);
    }
  }

  /// Animales activos del cliente; 403 si el cliente no esta asignado a este veterinario.
  Future<Result<List<ClientPatient>>> getClientPatients(String clientId) async {
    final veterinarianId = _session.veterinarianId;
    if (veterinarianId == null) return const Failure('');
    try {
      final json = await _api.get(
        'api/v1/vet/clients/$clientId/animals',
        query: {'veterinarianId': veterinarianId},
      ) as Map<String, dynamic>;
      final patients = (json['patients'] as List<dynamic>? ?? const [])
          .map((item) => ClientPatient.fromJson(item as Map<String, dynamic>))
          .toList();
      return Success(patients);
    } on ApiException catch (e) {
      return Failure(e.message, isConnectionError: e.isConnectionError);
    }
  }

  /// Atenciones registradas a los animales del cliente; vacio si todavia no tiene. 403 si el cliente no esta asignado.
  Future<Result<List<ClientCare>>> getClientCare(String clientId) async {
    final veterinarianId = _session.veterinarianId;
    if (veterinarianId == null) return const Failure('');
    try {
      final json = await _api.get(
        'api/v1/vet/clients/$clientId/care',
        query: {'veterinarianId': veterinarianId},
      ) as Map<String, dynamic>;
      final care = (json['care'] as List<dynamic>? ?? const [])
          .map((item) => ClientCare.fromJson(item as Map<String, dynamic>))
          .toList();
      return Success(care);
    } on ApiException catch (e) {
      return Failure(e.message, isConnectionError: e.isConnectionError);
    }
  }
}
