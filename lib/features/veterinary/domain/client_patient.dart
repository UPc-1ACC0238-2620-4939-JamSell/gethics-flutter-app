/// Paciente (animal activo) de un cliente (PatientResource de GET api/v1/vet/clients/{clientId}/animals).
class ClientPatient {
  const ClientPatient({
    required this.patientId,
    required this.tag,
    required this.breed,
    this.name,
    this.status,
    this.totalClinicalEvents = 0,
    this.lastEventDate,
  });

  final String patientId;
  final String tag;
  final String breed;
  final String? name;
  final String? status;
  final int totalClinicalEvents;
  final DateTime? lastEventDate;

  factory ClientPatient.fromJson(Map<String, dynamic> json) => ClientPatient(
        patientId: json['patientId'] as String,
        tag: json['tag'] as String? ?? '',
        breed: json['breed'] as String? ?? '',
        name: json['name'] as String?,
        status: json['status'] as String?,
        totalClinicalEvents: (json['totalClinicalEvents'] as num?)?.toInt() ?? 0,
        lastEventDate: DateTime.tryParse(json['lastEventDate'] as String? ?? ''),
      );
}
