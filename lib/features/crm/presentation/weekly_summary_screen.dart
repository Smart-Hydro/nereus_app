import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/page_header.dart';
import 'package:nereus_app/features/crm/domain/weekly_summary.dart';
import 'package:nereus_app/features/crm/presentation/kpi_widgets.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

/// Resumen de actividad comercial de 7 o 30 días, con una ayuda por métrica.
class WeeklySummaryScreen extends ConsumerStatefulWidget {
  const WeeklySummaryScreen({super.key});

  @override
  ConsumerState<WeeklySummaryScreen> createState() =>
      _WeeklySummaryScreenState();
}

class _WeeklySummaryScreenState extends ConsumerState<WeeklySummaryScreen> {
  int _days = 7;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(weeklySummaryProvider(_days));
    final summary = async.value;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          const PageHeader(
            kicker: 'Kilde',
            title: 'Resumen semanal',
            subtitle: 'Cómo va la gestión comercial en el período',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 7, label: Text('7 días')),
                  ButtonSegment(value: 30, label: Text('30 días')),
                ],
                selected: {_days},
                onSelectionChanged: (value) =>
                    setState(() => _days = value.first),
              ),
            ),
          ),
          Expanded(
            child: AsyncBody(
              isLoading: async.isLoading && summary == null,
              hasError: async.hasError && summary == null,
              isEmpty: summary == null,
              errorMessage: userFacingErrorMessage(async.error ?? 'Error'),
              isNetworkError: isNetworkFailure(async.error ?? 'Error'),
              onRetry: () => ref.invalidate(weeklySummaryProvider(_days)),
              child: summary == null
                  ? const SizedBox.shrink()
                  : _SummaryGrid(summary: summary),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.summary});

  final WeeklySummary summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final figures = <KpiFigure>[
      KpiFigure(
        value: _count(s.contacts),
        label: 'Contactos',
        help: 'Contactos registrados en el período.',
      ),
      KpiFigure(
        value: _count(s.newLeads),
        label: 'Nuevos prospectos',
        help: 'Prospectos creados en el período.',
      ),
      KpiFigure(
        value: _count(s.openRequirements),
        label: 'Requerimientos abiertos',
        help: 'Prospectos con requerimiento que aún no se cierra.',
      ),
      KpiFigure(
        value: _count(s.overdue),
        label: 'Vencidos',
        help: 'Requerimientos con fecha comprometida ya pasada.',
        alert: (s.overdue ?? 0) > 0,
      ),
      KpiFigure(
        value: _count(s.converted),
        label: 'Convertidos',
        help: 'Prospectos que pasaron a cliente.',
      ),
      KpiFigure(
        value: _count(s.lost),
        label: 'Perdidos',
        help: 'Prospectos cerrados sin avanzar.',
      ),
      KpiFigure(
        value: _days(s.avgDaysToFirstContact),
        label: 'Primer contacto',
        help: 'Promedio entre la creación y el primer contacto.',
      ),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Wrap(
          spacing: 36,
          runSpacing: 24,
          children: [
            KpiRing(
              percent: s.contactedWithin48hPct,
              label: 'Contactados en 48 h',
              caption: 'Del período',
            ),
            KpiRing(
              percent: s.conversionRatePct,
              label: 'Tasa de conversión',
              caption: 'Del período',
            ),
          ],
        ),
        const SizedBox(height: 32),
        Wrap(
          spacing: 36,
          runSpacing: 24,
          children: [for (final f in figures) f],
        ),
      ],
    );
  }

  static String _count(int? value) => value?.toString() ?? '—';

  static String _days(double? value) =>
      value == null ? '—' : '${_fmt(value, 1)} días';

  /// Decimal con coma, como se escribe en Chile.
  static String _fmt(double value, int decimals) =>
      value.toStringAsFixed(decimals).replaceAll('.', ',');
}
