import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/di/app_dependencies.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/state_views.dart';
import '../data/veterinary_repository.dart';
import '../domain/assigned_client.dart';
import 'client_care_page.dart';
import 'client_detail_view_model.dart';
import 'client_format.dart';

/// US-44: ruta del detalle de un cliente asignado.
Route<void> clientDetailRoute(VeterinaryRepository repository, AssignedClient client) {
  return MaterialPageRoute<void>(
    builder: (_) => ChangeNotifierProvider(
      create: (_) => ClientDetailViewModel(repository, client)..load(),
      child: const ClientDetailPage(),
    ),
  );
}

/// US-44: datos del cliente (ubicacion y fecha de asignacion), sus granjas y el resumen de sus pacientes. Un cliente sin
/// granjas muestra un aviso y el resto de la pantalla sigue visible. Se usa dentro de un [ClientDetailViewModel].
class ClientDetailPage extends StatelessWidget {
  const ClientDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewModel = context.watch<ClientDetailViewModel>();
    final client = viewModel.client;
    final error = viewModel.error;
    final Widget body;
    if (error != null) {
      body = ErrorView(message: error.isConnection ? l10n.connectionError : error.message, onRetry: viewModel.load);
    } else if (viewModel.loading) {
      body = const LoadingView();
    } else {
      body = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                _InfoTile(icon: Icons.place_outlined, label: l10n.clientLocation, value: client.location ?? l10n.clientNoLocation),
                _InfoTile(
                  icon: Icons.event_outlined,
                  label: l10n.clientAssignedSince,
                  value: formatClientDate(client.assignedAt),
                ),
                _InfoTile(
                  icon: Icons.pets_outlined,
                  label: l10n.clientPatientsTitle,
                  value: viewModel.patients == null ? noClientData : l10n.clientPatientsCount(viewModel.patients!.length),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // US-45: historial de atenciones del cliente.
          OutlinedButton.icon(
            key: const Key('client-care-history'),
            onPressed: () => Navigator.of(context).push(
              clientCareRoute(context.read<AppDependencies>().veterinaryRepository, client),
            ),
            icon: const Icon(Icons.history),
            label: Text(l10n.clientCareAction),
          ),
          const SizedBox(height: 16),
          Text(l10n.clientFarmsTitle, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (viewModel.farms.isEmpty)
            EmptyView(message: l10n.clientNoFarms)
          else
            for (final farm in viewModel.farms)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.agriculture_outlined),
                  title: Text(farm.name),
                  subtitle: Text(farm.location ?? noClientData),
                ),
              ),
          if (viewModel.patients != null && viewModel.patients!.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(l10n.clientPatientsTitle, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final patient in viewModel.patients!)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.pets),
                  title: Text(patient.tag),
                  subtitle: Text(patient.breed),
                  trailing: Text(l10n.clientPatientEvents(patient.totalClinicalEvents)),
                ),
              ),
          ],
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.clientLabel(client.shortCode))),
      body: body,
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => ListTile(leading: Icon(icon), title: Text(label), subtitle: Text(value));
}
