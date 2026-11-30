import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../data/sanitary_sync_service.dart';

/// US-40: tarjeta con el estado de la cola offline ("Pendientes: N · Con error: M") y el boton "Reintentar
/// sincronizacion". Se actualiza sola cuando la cola cambia y no ocupa espacio si no hay nada que mostrar. Tras
/// reintentar avisa el resultado: completado, rechazado por el servidor (sigue guardado) o sin conexion (nada se pierde).
class SyncQueueCard extends StatefulWidget {
  const SyncQueueCard({super.key, required this.sync, this.onSynced});

  final SanitarySyncService sync;

  /// Se llama cuando el reintento envio algo (la pantalla recarga el calendario).
  final Future<void> Function()? onSynced;

  @override
  State<SyncQueueCard> createState() => _SyncQueueCardState();
}

class _SyncQueueCardState extends State<SyncQueueCard> {
  ({int pending, int failed}) _counts = (pending: 0, failed: 0);
  RetryReport? _report;
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    widget.sync.addListener(_refresh);
    _refresh();
  }

  @override
  void didUpdateWidget(SyncQueueCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sync != widget.sync) {
      oldWidget.sync.removeListener(_refresh);
      widget.sync.addListener(_refresh);
      _refresh();
    }
  }

  @override
  void dispose() {
    widget.sync.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final counts = await widget.sync.counts();
      if (!mounted) return;
      setState(() => _counts = counts);
    } catch (_) {
      // Sin poder leer la cola local no se muestra la tarjeta; los datos siguen guardados.
    }
  }

  Future<void> _retry() async {
    if (_retrying) return;
    setState(() {
      _retrying = true;
      _report = null;
    });
    final report = await widget.sync.retryAll();
    if (!mounted) return;
    setState(() {
      _retrying = false;
      _report = report;
    });
    await _refresh();
    if (report.result != RetryResult.unavailable && mounted) await widget.onSynced?.call();
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final hasQueue = _counts.pending + _counts.failed > 0;
    if (!hasQueue && report == null) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    String? message;
    if (report != null) {
      message = switch (report.result) {
        RetryResult.done => l10n.syncDone,
        RetryResult.rejected => l10n.syncRejected(report.failed),
        RetryResult.unavailable => l10n.syncUnavailable,
      };
    }
    final isError = report != null && report.result != RetryResult.done;

    return Card(
      key: const Key('sync-card'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasQueue) ...[
              Row(
                children: [
                  Icon(Icons.sync, size: 20, color: colors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.syncQueueSummary(_counts.pending, _counts.failed),
                      key: const Key('sync-summary'),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  key: const Key('sync-retry'),
                  onPressed: _retrying ? null : _retry,
                  child: Text(_retrying ? l10n.syncRetrying : l10n.syncRetryAction),
                ),
              ),
            ],
            if (message != null) ...[
              if (hasQueue) const SizedBox(height: 8),
              Semantics(
                liveRegion: true, // el lector de pantalla anuncia el resultado
                child: Text(
                  message,
                  key: const Key('sync-message'),
                  style: TextStyle(color: isError ? colors.error : colors.onSurfaceVariant),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}