import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/domain/quote_share.dart';
import 'package:nereus_app/features/crm/presentation/quote_create_dialog.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/domain/levantamiento_filters.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';

/// Levantamientos por estado, con filtros Empresa → Planta → Contacto.
class LevantamientosTable extends ConsumerStatefulWidget {
  const LevantamientosTable({
    required this.rows,
    required this.responses,
    super.key,
  });

  final List<Levantamiento> rows;
  final List<LevantamientoRespuesta> responses;

  @override
  ConsumerState<LevantamientosTable> createState() =>
      _LevantamientosTableState();
}

class _LevantamientosTableState extends ConsumerState<LevantamientosTable> {
  /// Null hasta que la persona elige: entonces abre en la primera con datos.
  LevantamientoTab? _picked;
  var _filter = const LevantamientoFilter();

  @override
  Widget build(BuildContext context) {
    final contacts = contactsBySurvey(widget.responses);
    // Los antiguos no tienen empresa ni planta: los filtros no se les aplican.
    List<Levantamiento> of(LevantamientoTab tab) => [
      for (final row in widget.rows)
        if (tab.accepts(row) &&
            (tab == LevantamientoTab.unassigned ||
                _filter.accepts(row, contacts)))
          row,
    ];
    final current =
        _picked ??
        LevantamientoTab.values.firstWhere(
          (t) => of(t).isNotEmpty,
          orElse: () => LevantamientoTab.completed,
        );
    final rows = of(current);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in LevantamientoTab.values)
              FilterPill(
                label: '${t.label} (${of(t).length})',
                selected: t == current,
                onTap: () => setState(() => _picked = t),
              ),
          ],
        ),
        if (current != LevantamientoTab.unassigned) ...[
          const SizedBox(height: 12),
          _filters(contacts),
        ],
        const SizedBox(height: 12),
        if (rows.isEmpty)
          const SizedBox(
            width: double.infinity,
            child: GlassCard(
              child: Text(
                'No hay levantamientos acá. Abre una plantilla con '
                '"Usar en terreno" para empezar uno.',
              ),
            ),
          )
        else
          _table(rows, contacts),
      ],
    );
  }

  Widget _filters(Map<String, String> contacts) {
    final options = levantamientoOptions(widget.rows, _filter, contacts);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _FilterField(
          label: 'Empresa',
          all: 'Todas',
          value: _filter.clientId,
          options: options.clients,
          onChanged: (value) =>
              setState(() => _filter = LevantamientoFilter(clientId: value)),
        ),
        _FilterField(
          label: 'Planta',
          all: 'Todas',
          value: _filter.plantId,
          options: _filter.clientId == null ? const {} : options.plants,
          onChanged: (value) => setState(
            () => _filter = LevantamientoFilter(
              clientId: _filter.clientId,
              plantId: value,
            ),
          ),
        ),
        _FilterField(
          label: 'Contacto',
          all: 'Todos',
          value: _filter.contact,
          options: {for (final name in options.contacts) name: name},
          onChanged: (value) => setState(
            () => _filter = LevantamientoFilter(
              clientId: _filter.clientId,
              plantId: _filter.plantId,
              contact: value,
            ),
          ),
        ),
      ],
    );
  }

  Widget _table(List<Levantamiento> rows, Map<String, String> contacts) {
    final date = DateFormat('dd-MM-yyyy');
    return GlassCard(
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: DataTable(
              columnSpacing: 24,
              columns: const [
                DataColumn(label: Text('Empresa')),
                DataColumn(label: Text('Planta')),
                DataColumn(label: Text('Contacto')),
                DataColumn(label: Text('Fecha')),
                DataColumn(label: Text('Estado')),
                DataColumn(label: Text('Línea de negocio')),
                DataColumn(label: Text('Cotización')),
                DataColumn(label: Text('Acciones')),
              ],
              rows: [
                for (final row in rows)
                  DataRow(
                    key: ValueKey(row.id),
                    cells: [
                      DataCell(_text(row.clientName ?? row.title)),
                      DataCell(_text(row.plantName)),
                      DataCell(_text(contacts[row.id])),
                      DataCell(
                        Text(
                          switch (row.completedAt ?? row.createdAt) {
                            final day? => date.format(day.toLocal()),
                            null => '—',
                          },
                        ),
                      ),
                      DataCell(_status(row)),
                      DataCell(_text(row.businessLineName)),
                      DataCell(_QuoteCell(row: row)),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: () =>
                                  context.go('/levantamientos/fill/${row.id}'),
                              child: Text(
                                row.isCompleted
                                    ? 'Abrir formulario'
                                    : 'Completar',
                              ),
                            ),
                            IconButton(
                              tooltip: 'Borrar levantamiento',
                              icon: const Icon(Icons.delete_outline, size: 18),
                              onPressed: () => _delete(row),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _delete(Levantamiento row) async {
    final confirmed = await confirmAction(
      context,
      title: 'Borrar levantamiento',
      message: 'Se borrará "${row.title}". Esta acción no se puede deshacer.',
      confirmLabel: 'Borrar',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(levantamientoRepositoryProvider).delete(row.id);
      ref.invalidate(levantamientosProvider);
      ref.invalidate(levantamientoRespuestasProvider);
      if (mounted) showFriendlyOk(context, 'Levantamiento borrado.');
    } on Object catch (error) {
      if (mounted) showFriendlyError(context, error);
    }
  }

  Widget _text(String? value) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 220),
    child: Text(value ?? '—', overflow: TextOverflow.ellipsis),
  );

  Widget _status(Levantamiento row) {
    if (row.quotationId != null) {
      return const StatusChip(label: 'Cotizado', tone: NereusTokens.lagoon);
    }
    return row.isCompleted
        ? const StatusChip(label: 'Completado', tone: NereusTokens.emerald)
        : const StatusChip(label: 'Incompleto', tone: NereusTokens.inkMuted);
  }
}

class _QuoteCell extends ConsumerWidget {
  const _QuoteCell({required this.row});

  final Levantamiento row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quoteId = row.quotationId;
    if (quoteId == null) {
      return FilledButton(
        onPressed: row.canCreateQuotation
            ? () => showQuoteCreateDialog(context, ref, survey: row)
            : null,
        child: const Text('Crear cotización'),
      );
    }
    final demo = ref.watch(dataModeProvider) == NereusDataMode.fixture;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton(
          onPressed: () => context.go(quoteSharePath(quoteId, demo: demo)),
          child: const Text('Ver cotización'),
        ),
        IconButton(
          tooltip: 'Copiar enlace de la cotización',
          icon: const Icon(Icons.link, size: 18),
          onPressed: () async {
            await Clipboard.setData(
              ClipboardData(text: quoteShareUrl(quoteId, demo: demo)),
            );
            if (context.mounted) showFriendlyOk(context, 'Enlace copiado');
          },
        ),
      ],
    );
  }
}

class _FilterField extends StatelessWidget {
  const _FilterField({
    required this.label,
    required this.all,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String all;
  final String? value;
  final Map<String, String> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      child: DropdownButtonFormField<String?>(
        isExpanded: true,
        // This Flutter SDK still reads `value` on DropdownButtonFormField.
        // ignore: deprecated_member_use
        value: options.containsKey(value) ? value : null,
        decoration: InputDecoration(labelText: label),
        items: [
          DropdownMenuItem(child: Text(all)),
          for (final entry in options.entries)
            DropdownMenuItem(
              value: entry.key,
              child: Text(entry.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: options.isEmpty ? null : onChanged,
      ),
    );
  }
}
