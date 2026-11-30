/// Cliente (ganadero) asignado al veterinario (AssignedClientResource de GET api/v1/vet/clients).
class AssignedClient {
  const AssignedClient({required this.assignmentId, required this.clientId, this.location, this.assignedAt});

  final String assignmentId;
  final String clientId;

  /// Ubicacion de la primera granja del cliente; null si todavia no tiene granjas.
  final String? location;
  final DateTime? assignedAt;

  factory AssignedClient.fromJson(Map<String, dynamic> json) => AssignedClient(
        assignmentId: json['assignmentId'] as String,
        clientId: json['clientId'] as String,
        location: json['location'] as String?,
        assignedAt: DateTime.tryParse(json['assignedAt'] as String? ?? ''),
      );

  /// El backend no guarda el nombre del cliente: se identifica por los primeros 8 caracteres de su id.
  String get shortCode => clientId.length <= 8 ? clientId : clientId.substring(0, 8);
}
