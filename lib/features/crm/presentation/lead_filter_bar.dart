import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/breakpoints.dart';
import 'package:nereus_app/core/theme/kilde_icons.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';
import 'package:nereus_app/features/crm/domain/lead_filter.dart';
import 'package:nereus_app/features/crm/domain/lead_priority.dart';

const _statusLabels = <(String, String)>[
  ('NEW', 'Nuevo'),
  ('CONTACTED', 'Contactado'),
  ('QUALIFIED', 'Calificado'),
  ('CONVERTED', 'Cliente'),
  ('LOST', 'Perdido'),
];

/// Botón "Filtros" con contador. Abre un panel (hoja en móvil, diálogo en
/// escritorio) con los grupos de filtro.
class LeadFilterButton extends StatelessWidget {
  const LeadFilterButton({
    super.key,
    required this.filter,
    required this.kanban,
    required this.onChanged,
  });

  final LeadFilter filter;
  final bool kanban;
  final ValueChanged<LeadFilter> onChanged;

  Future<void> _open(BuildContext context) {
    Widget panel(BuildContext _) => _FilterPanel(
      initial: filter,
      kanban: kanban,
      onChanged: onChanged,
    );
    if (context.isCompact) {
      return showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: panel,
      );
    }
    return showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        alignment: Alignment.topRight,
        insetPadding: const EdgeInsets.fromLTRB(16, 150, 24, 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: panel(c),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = filter.activeCount(kanban: kanban);
    return OutlinedButton.icon(
      onPressed: () => _open(context),
      icon: const Icon(KildeIcons.filter, size: 16),
      style: const ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(0, 40)),
      ),
      label: Text(count == 0 ? 'Filtros' : 'Filtros · $count'),
    );
  }
}

class _FilterPanel extends StatefulWidget {
  const _FilterPanel({
    required this.initial,
    required this.kanban,
    required this.onChanged,
  });

  final LeadFilter initial;
  final bool kanban;
  final ValueChanged<LeadFilter> onChanged;

  @override
  State<_FilterPanel> createState() => _FilterPanelState();
}

class _FilterPanelState extends State<_FilterPanel> {
  late LeadFilter _f = widget.initial;

  void _set(LeadFilter next) {
    setState(() => _f = next);
    widget.onChanged(next);
  }

  Widget _group(String title, List<Widget> chips) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: chips),
      ],
    ),
  );

  Widget _chip(String label, bool on, VoidCallback tap) => FilterChip(
    label: Text(label),
    selected: on,
    onSelected: (_) => tap(),
    visualDensity: VisualDensity.compact,
  );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Filtros',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: _f.isActive(kanban: false)
                      ? () => _set(LeadFilter.none)
                      : null,
                  child: const Text('Limpiar'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (!widget.kanban) ...[
              _group('Estado', [
                for (final (code, label) in _statusLabels)
                  _chip(
                    label,
                    _f.statuses.contains(code),
                    () => _set(
                      _f.copyWith(
                        statuses: LeadFilter.toggled(_f.statuses, code),
                      ),
                    ),
                  ),
              ]),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Incluir cerrados'),
                subtitle: const Text('Clientes, perdidos y archivados'),
                value: _f.includeClosed,
                onChanged: _f.statuses.isNotEmpty
                    ? null
                    : (v) => _set(_f.copyWith(includeClosed: v)),
              ),
              const SizedBox(height: 8),
            ],
            _group('Prioridad', [
              for (final p in LeadPriority.all)
                _chip(
                  p.label,
                  _f.priorities.contains(p.code),
                  () => _set(
                    _f.copyWith(
                      priorities: LeadFilter.toggled(_f.priorities, p.code),
                    ),
                  ),
                ),
            ]),
            _group('Salud', [
              _chip(
                'Sin contacto $leadStaleDays+ días',
                _f.stale,
                () => _set(_f.copyWith(stale: !_f.stale)),
              ),
              _chip(
                'Requerimiento vencido',
                _f.overdue,
                () => _set(_f.copyWith(overdue: !_f.overdue)),
              ),
            ]),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Listo'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chips de los filtros activos, con "×" y "Limpiar".
class LeadActiveFilters extends StatelessWidget {
  const LeadActiveFilters({
    super.key,
    required this.filter,
    required this.kanban,
    required this.onChanged,
  });

  final LeadFilter filter;
  final bool kanban;
  final ValueChanged<LeadFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    if (!filter.isActive(kanban: kanban)) return const SizedBox.shrink();
    final labels = {for (final (c, l) in _statusLabels) c: l};
    Widget chip(String label, VoidCallback remove) => InputChip(
      label: Text(label),
      onDeleted: remove,
      deleteIcon: const Icon(KildeIcons.clear, size: 14),
      visualDensity: VisualDensity.compact,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (!kanban)
            for (final s in filter.statuses)
              chip(
                'Estado: ${labels[s] ?? s}',
                () => onChanged(
                  filter.copyWith(
                    statuses: LeadFilter.toggled(filter.statuses, s),
                  ),
                ),
              ),
          if (!kanban && filter.includeClosed)
            chip(
              'Incluye cerrados',
              () => onChanged(filter.copyWith(includeClosed: false)),
            ),
          for (final p in filter.priorities)
            chip(
              'Prioridad: ${LeadPriority.of(p).label}',
              () => onChanged(
                filter.copyWith(
                  priorities: LeadFilter.toggled(filter.priorities, p),
                ),
              ),
            ),
          if (filter.stale)
            chip(
              'Sin contacto $leadStaleDays+ días',
              () => onChanged(filter.copyWith(stale: false)),
            ),
          if (filter.overdue)
            chip(
              'Requerimiento vencido',
              () => onChanged(filter.copyWith(overdue: false)),
            ),
          TextButton(
            onPressed: () => onChanged(LeadFilter.none),
            child: Text(
              'Limpiar',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).brightness == Brightness.dark
                    ? NereusTokens.darkMuted
                    : NereusTokens.inkMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
