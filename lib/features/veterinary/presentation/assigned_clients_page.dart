import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/state_views.dart';
import '../domain/assigned_client.dart';
import 'assigned_clients_view_model.dart';

/// Pestana Clientes: lista de clientes asignados. Se usa dentro de un [AssignedClientsViewModel] provisto por el
/// padre; [onOpenClient] abre el detalle del cliente (US-44).
class AssignedClientsPage extends StatelessWidget {
  const AssignedClientsPage({super.key, required this.onOpenClient});

  final void Function(AssignedClient client) onOpenClient;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewModel = context.watch<AssignedClientsViewModel>();
    final error = viewModel.error;
    if (error != null) {
      return ErrorView(message: error.isConnection ? l10n.connectionError : error.message, onRetry: viewModel.load);
    }
    if (viewModel.loading && viewModel.clients.isEmpty) return const LoadingView();
    if (viewModel.clients.isEmpty) return EmptyView(message: l10n.clientsNone);
    return RefreshIndicator(
      onRefresh: viewModel.load,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: viewModel.clients.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final client = viewModel.clients[index];
          return Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              key: Key('client-${client.clientId}'),
              onTap: () => onOpenClient(client),
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(l10n.clientLabel(client.shortCode)),
              subtitle: Text(client.location ?? l10n.clientNoLocation),
              trailing: const Icon(Icons.chevron_right),
            ),
          );
        },
      ),
    );
  }
}
