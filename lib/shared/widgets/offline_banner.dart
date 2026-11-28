import 'package:material_ui/material_ui.dart';

/// Aviso fijo de que lo que se ve es la ultima copia guardada en el dispositivo porque no hay conexion (US-36).
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      key: const Key('offline-banner'),
      width: double.infinity,
      color: colors.secondaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(Icons.cloud_off_outlined, size: 18, color: colors.onSecondaryContainer),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: TextStyle(color: colors.onSecondaryContainer))),
        ],
      ),
    );
  }
}
