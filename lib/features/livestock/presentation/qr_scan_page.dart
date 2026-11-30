import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../../l10n/app_localizations.dart';
import '../data/livestock_repository.dart';
import 'qr_scan_view_model.dart';

/// Construye la vista de la camara; [onCode] se llama con cada codigo leido. Se puede reemplazar en las pruebas, donde
/// no hay camara.
typedef QrScannerBuilder = Widget Function(BuildContext context, void Function(String code) onCode);

/// US-29: ruta del escaner de QR. Al identificar un animal se cierra y devuelve su id para abrir la ficha.
Route<String> qrScanRoute(LivestockRepository repository, {QrScannerBuilder scannerBuilder = cameraScanner}) {
  return MaterialPageRoute<String>(
    builder: (_) => ChangeNotifierProvider(
      create: (_) => QrScanViewModel(repository),
      child: QrScanPage(scannerBuilder: scannerBuilder),
    ),
  );
}

/// Camara con el lector de QR del dispositivo. Si no se puede usar (permiso denegado o sin camara) muestra el aviso y
/// el codigo se puede escribir a mano.
Widget cameraScanner(BuildContext context, void Function(String code) onCode) {
  final l10n = AppLocalizations.of(context);
  return MobileScanner(
    onDetect: (capture) {
      for (final barcode in capture.barcodes) {
        final value = barcode.rawValue;
        if (value != null && value.isNotEmpty) {
          onCode(value);
          return;
        }
      }
    },
    errorBuilder: (context, error) => Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(l10n.qrCameraUnavailable, textAlign: TextAlign.center),
      ),
    ),
  );
}

/// US-29: lee el QR del animal con la camara o recibe su codigo escrito a mano y abre la ficha del animal. Un codigo sin
/// animal muestra el aviso y permite volver a intentar. Se usa dentro de un [QrScanViewModel] provisto por la ruta.
class QrScanPage extends StatefulWidget {
  const QrScanPage({super.key, required this.scannerBuilder});

  final QrScannerBuilder scannerBuilder;

  @override
  State<QrScanPage> createState() => _QrScanPageState();
}

class _QrScanPageState extends State<QrScanPage> {
  final _codeController = TextEditingController();
  bool _closing = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _submitManual(QrScanViewModel viewModel) {
    // Reintentar el mismo codigo escrito a mano (por ejemplo, tras un error de conexion) debe volver a consultar.
    viewModel.reset();
    viewModel.lookup(_codeController.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewModel = context.watch<QrScanViewModel>();
    final animal = viewModel.animal;
    if (animal != null && !_closing) {
      _closing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop(animal.id);
      });
    }
    final error = viewModel.error;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.qrScanTitle)),
      body: Column(
        children: [
          Expanded(child: widget.scannerBuilder(context, viewModel.lookup)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (viewModel.lookingUp) const LinearProgressIndicator(),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      error.isConnection
                          ? l10n.connectionError
                          : (error.message.isEmpty ? l10n.qrNotFound : error.message),
                      key: const Key('qr-error'),
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
                TextField(
                  key: const Key('qr-code-field'),
                  controller: _codeController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _submitManual(viewModel),
                  decoration: InputDecoration(
                    labelText: l10n.qrManualCode,
                    suffixIcon: IconButton(
                      key: const Key('qr-search'),
                      tooltip: l10n.qrSearch,
                      icon: const Icon(Icons.search),
                      onPressed: () => _submitManual(viewModel),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
