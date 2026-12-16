part of 'prospectos_screen.dart';

enum _LeadSort { name, stage, priority, due, owner, contact }

/// Lista de prospectos: tabla ordenable en escritorio y filas compactas en móvil.
class _LeadListView extends StatefulWidget {
  const _LeadListView({
    required this.items,
    required this.canWrite,
    required this.actions,
    required this.onEdit,
    required this.onOpen,
  });

  final List<LeadItem> items;
  final bool canWrite;
  final _LeadActions actions;
  final ValueChanged<LeadItem> onEdit;
  final ValueChanged<LeadItem> onOpen;

  @override
  State<_LeadListView> createState() => _LeadListViewState();
}

class _LeadListViewState extends State<_LeadListView> {
  var _sort = _LeadSort.name;
  var _ascending = true;

  void _sortBy(_LeadSort column) {
    setState(() {
      if (_sort == column) {
        _ascending = !_ascending;
      } else {
        _sort = column;
        _ascending = true;
      }
    });
  }

  List<LeadItem> get _sorted {
    final rows = List<LeadItem>.of(widget.items);
    int compare(LeadItem a, LeadItem b) => switch (_sort) {
      _LeadSort.name => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      _LeadSort.stage => leadColumnOf(a).index.compareTo(leadColumnOf(b).index),
      _LeadSort.priority =>
        LeadPriority.all
            .indexOf(LeadPriority.of(a.priority))
            .compareTo(LeadPriority.all.indexOf(LeadPriority.of(b.priority))),
      _LeadSort.due => (a.requirementDueDate ?? DateTime(9999)).compareTo(
        b.requirementDueDate ?? DateTime(9999),
      ),
      _LeadSort.owner => _owner(a).toLowerCase().compareTo(
        _owner(b).toLowerCase(),
      ),
      _LeadSort.contact => (a.lastContactAt ?? DateTime(1900)).compareTo(
        b.lastContactAt ?? DateTime(1900),
      ),
    };
    rows.sort((a, b) => _ascending ? compare(a, b) : compare(b, a));
    return rows;
  }

  static String _owner(LeadItem lead) =>
      lead.requirementAssignedToName ?? lead.assignedToName ?? '';

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final rows = _sorted;
    if (!wide) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          for (final lead in rows)
            _CompactLeadRow(
              lead: lead,
              onOpen: () => widget.onOpen(lead),
            ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      children: [
        _TableHeader(
          sort: _sort,
          ascending: _ascending,
          onSort: _sortBy,
        ),
        for (final lead in rows)
          _TableRow(
            lead: lead,
            canWrite: widget.canWrite,
            actions: widget.actions,
            onEdit: () => widget.onEdit(lead),
            onOpen: () => widget.onOpen(lead),
          ),
      ],
    );
  }
}

/// Anchos proporcionales de las columnas de escritorio.
const _tableFlex = [5, 3, 4, 2, 3, 2];

/// Columna de acciones: ancho fijo para que quepan ícono y menú.
const _actionsWidth = 150.0;

class _TableHeader extends StatelessWidget {
  const _TableHeader({
    required this.sort,
    required this.ascending,
    required this.onSort,
  });

  final _LeadSort sort;
  final bool ascending;
  final ValueChanged<_LeadSort> onSort;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium;
    Widget cell(int i, String label, _LeadSort? column) {
      final active = column != null && column == sort;
      final content = Row(
        children: [
          Flexible(
            child: Text(label, style: style, overflow: TextOverflow.ellipsis),
          ),
          if (active)
            Icon(
              ascending
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
              size: 13,
            ),
        ],
      );
      return Expanded(
        flex: _tableFlex[i],
        child: column == null
            ? Padding(padding: const EdgeInsets.all(8), child: content)
            : InkWell(
                onTap: () => onSort(column),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: content,
                ),
              ),
      );
    }

    return Row(
      children: [
        cell(0, 'Prospecto', _LeadSort.name),
        cell(1, 'Etapa', _LeadSort.stage),
        cell(2, 'Prioridad', _LeadSort.priority),
        cell(3, 'Vence', _LeadSort.due),
        cell(4, 'Responsable', _LeadSort.owner),
        cell(5, 'Último requerimiento', _LeadSort.contact),
        SizedBox(
          width: _actionsWidth,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text('Acciones', style: style),
          ),
        ),
      ],
    );
  }
}

class _TableRow extends StatelessWidget {
  const _TableRow({
    required this.lead,
    required this.canWrite,
    required this.actions,
    required this.onEdit,
    required this.onOpen,
  });

  final LeadItem lead;
  final bool canWrite;
  final _LeadActions actions;
  final VoidCallback onEdit;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    final line = dark ? NereusTokens.darkLine : NereusTokens.line;
    final due = lead.requirementDueDate;
    final overdue =
        due != null && !lead.isClosed && due.isBefore(DateTime.now());
    final owner = _LeadListViewState._owner(lead);
    Widget text(int i, String value, {Color? color}) => Expanded(
      flex: _tableFlex[i],
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          value.isEmpty ? NereusFormat.placeholder : value,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13, color: color),
        ),
      ),
    );

    return InkWell(
      onTap: onOpen,
      child: Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: line, width: 0.8)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              flex: _tableFlex[0],
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lead.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if ((lead.jobTitleName ?? '').isNotEmpty)
                      Text(
                        lead.jobTitleName!,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    if ((lead.company ?? '').isNotEmpty)
                      Text(
                        lead.company!,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    if (lead.createdAt case final created?)
                      Text(
                        'Creado ${NereusFormat.dateOf(created.toLocal())}',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: muted),
                      ),
                  ],
                ),
              ),
            ),
            text(1, leadColumnOf(lead).label),
            Expanded(
              flex: _tableFlex[2],
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: LeadPriorityChip(priority: lead.priority),
                ),
              ),
            ),
            text(
              3,
              due == null ? '' : NereusFormat.dateOf(due),
              color: overdue
                  ? NereusTokens.readable(context, NereusTokens.danger)
                  : null,
            ),
            text(4, owner),
            text(5, leadLastRequirementValue(lead)),
            SizedBox(
              width: _actionsWidth,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  IconButton(
                    tooltip: 'Abrir ficha',
                    onPressed: onOpen,
                    icon: const Icon(Icons.chevron_right_rounded, size: 20),
                  ),
                  if (canWrite)
                    IconButton(
                      tooltip: 'Editar prospecto',
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                    ),
                  if (canWrite) _RowMenu(lead: lead, actions: actions),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
