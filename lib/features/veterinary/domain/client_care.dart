/// Atencion veterinaria de un cliente (ClientCareResource de GET api/v1/vet/clients/{clientId}/care).
class ClientCare {
  const ClientCare({
    required this.id,
    required this.patientTag,
    required this.diagnosis,
    required this.treatment,
    this.nextControlDate,
    this.occurredAt,
  });

  final String id;

  /// Arete del animal atendido.
  final String patientTag;
  final String diagnosis;
  final String treatment;
  final DateTime? nextControlDate;
  final DateTime? occurredAt;

  factory ClientCare.fromJson(Map<String, dynamic> json) => ClientCare(
        id: json['id'] as String,
        patientTag: json['patientTag'] as String? ?? '',
        diagnosis: json['diagnosis'] as String? ?? '',
        treatment: json['treatment'] as String? ?? '',
        nextControlDate: DateTime.tryParse(json['nextControlDate'] as String? ?? ''),
        occurredAt: DateTime.tryParse(json['occurredAt'] as String? ?? '')?.toLocal(),
      );
}
