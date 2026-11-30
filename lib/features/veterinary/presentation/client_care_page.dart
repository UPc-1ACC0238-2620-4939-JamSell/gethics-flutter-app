import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/state_views.dart';
import '../data/veterinary_repository.dart';
import '../domain/assigned_client.dart';
import 'client_care_view_model.dart';
import 'client_format.dart';

/// US-45: ruta del historial de atenciones de un cliente asignado.
Route<void> clientCareRoute(VeterinaryRepository repository, AssignedClient client) {
  return MaterialPageRoute<void>(
    builder: (_) => ChangeNotifierProvider(
      create: (_) => ClientCareViewModel(repository, client)..load(),
      child: const ClientCarePage(),
    ),
  );
}

/// US-45: atenciones del cliente ordenadas por fecha, cada una con el arete del animal, su diagnostico y su tratamiento.
/// Sin atenciones muestra un mensaje; si falla la carga, el error con la opcion de reintentar.
class ClientCarePage extends StatelessWidget {
  const ClientCarePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewModel = context.watch<ClientCareViewModel>();
    final error = viewModel.error;
    final Widget body;
    if (error != null) {
      body = ErrorView(message: error.isConnection ? l10n.connectionError : error.message, onRetry: viewModel.load);
    } else if (viewModel.loading) {
      body = const LoadingView();
    } else if (viewModel.care.isEmpty) {
      body = EmptyView(message: l10n.clientCareNone);
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: viewModel.care.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final care = viewModel.care[index];
          return Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.medical_services_outlined)),
              title: Text(care.diagnosis),
              subtitle: Text(
                [
                  '${care.patientTag} · ${formatClientDate(care.occurredAt)}',
                  '${l10n.clientCareTreatment}: ${care.treatment}',
                  if (care.nextControlDate != null)
                    '${l10n.clientCareNextControl}: ${formatClientDate(care.nextControlDate)}',
                ].join('\n'),
              ),
              isThreeLine: true,
            ),
          );
        },
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.clientCareTitle)),
      body: body,
    );
  }
}
