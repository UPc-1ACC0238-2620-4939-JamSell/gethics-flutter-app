/// Texto que se muestra cuando falta un dato del cliente; no se inventa ninguno.
const String noClientData = '—';

/// "12/05/2022" a partir de la fecha; sin fecha, [noClientData].
String formatClientDate(DateTime? date) {
  if (date == null) return noClientData;
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year}';
}
