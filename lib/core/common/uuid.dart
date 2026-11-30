import 'dart:math';

/// UUID v4 aleatorio (el backend lo usa como clientRequestId para que un reintento no duplique el registro).
String newUuidV4([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variante RFC 4122
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// UUID del veterinario a partir del id numerico de IAM: el backend identifica al veterinario con un UUID en
/// `veterinarianId`, pero el login solo devuelve el id numerico. El numero va en hexadecimal en los ultimos 12 digitos
/// (id 255 -> 00000000-0000-4000-8000-0000000000ff). Null si [userId] no es un entero positivo.
String? uuidFromUserId(String? userId) {
  final number = int.tryParse(userId ?? '');
  if (number == null || number <= 0) return null;
  return '00000000-0000-4000-8000-${number.toRadixString(16).padLeft(12, '0')}';
}
