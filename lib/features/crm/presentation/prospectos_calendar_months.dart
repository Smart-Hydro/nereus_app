part of 'prospectos_screen.dart';

/// Dos meses seguidos (escritorio). Lado a lado si caben (celdas de alto
/// ajustado al espacio, mínimo 40 px); si no, apilados. Si aun así no caben
/// en el alto, el bloque tiene su propio scroll.
class _TwoMonthsGrid extends StatelessWidget {
  const _TwoMonthsGrid({
    required this.first,
    required this.selected,
    required this.events,
    required this.onSelect,
  });

  /// Día 1 del mes seleccionado; el segundo mes es el siguiente.
  final DateTime first;
  final DateTime selected;
  final List<LeadCalendarEvent> events;
  final ValueChanged<DateTime> onSelect;

  static const minCell = 40.0;
  static const _gap = 16.0;
  static const _titleH = 20.0;
  static const _weekdayH = 22.0;
  static const _blockExtra = _titleH + _weekdayH + 4;

  /// Filas de semana que ocupa el mes (lunes a domingo).
  static int rowsOf(DateTime month) {
    final blanks = DateTime(month.year, month.month).weekday - 1;
    final count = DateTime(month.year, month.month + 1, 0).day;
    return ((blanks + count) / 7).ceil();
  }

  /// Celdas del mes desde el lunes previo al día 1, completando [rows] filas.
  static List<DateTime> cellsOf(DateTime month, int rows) {
    final firstDay = DateTime(month.year, month.month);
    final start = DateTime(
      firstDay.year,
      firstDay.month,
      firstDay.day - (firstDay.weekday - 1),
    );
    return [
      for (var i = 0; i < rows * 7; i++)
        DateTime(start.year, start.month, start.day + i),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final months = [first, DateTime(first.year, first.month + 1, 1)];
    final rows = [for (final m in months) rowsOf(m)];
    final maxRows = rows.reduce((a, b) => a > b ? a : b);
    return LayoutBuilder(
      builder: (context, box) {
        final side = box.maxWidth >= 2 * 7 * minCell + _gap;
        final monthWidth = side ? (box.maxWidth - _gap) / 2 : box.maxWidth;
        final cellW = monthWidth / 7;
        final bounded = box.hasBoundedHeight;
        final double cellH;
        final double total;
        if (side) {
          final avail = bounded
              ? (box.maxHeight - _blockExtra) / maxRows
              : cellW;
          cellH = avail.clamp(minCell, cellW * 2).toDouble();
          total = _blockExtra + maxRows * cellH;
        } else {
          cellH = cellW < minCell ? minCell : cellW;
          total =
              (_blockExtra + rows[0] * cellH) +
              _gap +
              (_blockExtra + rows[1] * cellH);
        }
        final blocks = [
          for (var i = 0; i < 2; i++)
            _month(context, months[i], side ? maxRows : rows[i], cellH),
        ];
        final body = side
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: blocks[0]),
                  const SizedBox(width: _gap),
                  Expanded(child: blocks[1]),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  blocks[0],
                  const SizedBox(height: _gap),
                  blocks[1],
                ],
              );
        if (bounded && total > box.maxHeight) {
          return SingleChildScrollView(child: body);
        }
        return body;
      },
    );
  }

  Widget _month(
    BuildContext context,
    DateTime month,
    int rows,
    double cellH,
  ) {
    final muted = inkOf(context);
    final today = DateTime.now();
    const labels = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
    final days = cellsOf(month, rows);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: _titleH,
          child: Text(
            _CalendarViewState._monthLabel(month),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
        SizedBox(
          height: _weekdayH,
          child: Row(
            children: [
              for (final l in labels)
                Expanded(
                  child: Center(
                    child: Text(
                      l,
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                  ),
                ),
            ],
          ),
        ),
        for (var row = 0; row < days.length; row += 7)
          Row(
            children: [
              for (final day in days.sublist(row, row + 7))
                Expanded(
                  child: SizedBox(
                    height: cellH,
                    child: _DayCell(
                      day: day,
                      height: cellH - 4,
                      inMonth: day.month == month.month,
                      isToday: _sameCalendarDay(day, today),
                      isSelected: _sameCalendarDay(day, selected),
                      events: [
                        for (final e in events)
                          if (_dayOf(e) == day) e,
                      ],
                      onTap: () => onSelect(day),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

bool _sameCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
