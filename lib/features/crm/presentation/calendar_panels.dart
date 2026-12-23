import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/tokens.dart';

/// Layout del Calendario de Prospectos. En escritorio (>=1100 px) calendario a
/// la izquierda y agenda + esfuerzo a la derecha, cada cuadro con scroll propio.
/// Más angosto: apilado, con agenda y esfuerzo plegables.
class CalendarPanels extends StatelessWidget {
  const CalendarPanels({
    super.key,
    required this.calendar,
    required this.agenda,
    required this.effort,
    this.calendarFill,
    this.effortTitle = 'Esfuerzo por cliente',
  });

  final String effortTitle;

  final Widget calendar;

  /// Versión que ocupa el alto del cuadro (escritorio). Si es null se usa [calendar].
  final Widget? calendarFill;
  final Widget agenda;
  final Widget effort;

  static const wideBreakpoint = 1100.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth >= wideBreakpoint) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  key: const ValueKey('calendar-panel'),
                  flex: 5,
                  child: CalendarCard(
                    fill: calendarFill != null,
                    child: calendarFill ?? calendar,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 4,
                  child: Column(
                    children: [
                      Expanded(
                        key: const ValueKey('agenda-panel'),
                        child: CalendarCard(
                          title: 'Agenda del día',
                          child: agenda,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        key: const ValueKey('effort-panel'),
                        child: CalendarCard(title: effortTitle, child: effort),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            CalendarSurface(child: calendar),
            const SizedBox(height: 12),
            CalendarFoldSection(
              title: 'Agenda del día',
              initiallyExpanded: true,
              child: agenda,
            ),
            const SizedBox(height: 12),
            CalendarFoldSection(title: effortTitle, child: effort),
          ],
        );
      },
    );
  }
}

/// Cuadro de escritorio con título y scroll propio dentro del cuadro.
class CalendarCard extends StatelessWidget {
  const CalendarCard({
    super.key,
    required this.child,
    this.title,
    this.fill = false,
  });

  final Widget child;
  final String? title;

  /// Si es true, el contenido recibe el alto del cuadro en vez de desplazarse.
  final bool fill;

  @override
  Widget build(BuildContext context) {
    return CalendarSurface(
      child: Column(
        // Ancho fijo del panel aunque la agenda esté vacía.
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(title!, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
          ],
          Expanded(child: fill ? child : SingleChildScrollView(child: child)),
        ],
      ),
    );
  }
}

/// Sección plegable para pantallas angostas.
class CalendarFoldSection extends StatelessWidget {
  const CalendarFoldSection({
    super.key,
    required this.title,
    required this.child,
    this.initiallyExpanded = false,
  });

  final String title;
  final Widget child;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    return CalendarSurface(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          title: Text(title, style: Theme.of(context).textTheme.titleSmall),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          children: [child],
        ),
      ),
    );
  }
}

/// Tarjeta de esquinas suaves: superficie blanca con borde fino.
class CalendarSurface extends StatelessWidget {
  const CalendarSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(NereusTokens.radiusLg),
        border: Border.all(
          color: dark ? NereusTokens.darkLine : NereusTokens.line,
        ),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
