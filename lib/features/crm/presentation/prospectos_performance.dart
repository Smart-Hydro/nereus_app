part of 'prospectos_screen.dart';

/// Pestaña Rendimiento: línea de tiempo del prospecto y contadores de esfuerzo.
/// Tiempo y esfuerzo; no incluye costo monetario.
class _PerformanceTab extends ConsumerWidget {
  const _PerformanceTab({required this.leadId});

  final String leadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(leadPerformanceProvider(leadId));
    final error = async.error;
    return AsyncBody(
      isLoading: async.isLoading && !async.hasValue,
      hasError: async.hasError && !async.hasValue,
      isEmpty: !async.hasValue,
      errorMessage: userFacingErrorMessage(error ?? 'Error'),
      isNetworkError: isNetworkFailure(error ?? 'Error'),
      onRetry: () => ref.invalidate(leadPerformanceProvider(leadId)),
      child: async.hasValue
          ? _PerformanceContent(perf: async.requireValue)
          : const SizedBox.shrink(),
    );
  }
}

class _PerformanceContent extends StatelessWidget {
  const _PerformanceContent({required this.perf});

  final LeadPerformance perf;

  @override
  Widget build(BuildContext context) {
    final p = perf;
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    final empty =
        p.daysOpen == null &&
        p.daysToFirstContact == null &&
        p.contactsCount == null &&
        p.opportunitiesCount == null &&
        p.lastContactAt == null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        if (empty)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'Todavía no hay datos de rendimiento para este prospecto.',
            ),
          ),
        _Hero(days: p.daysOpen),
        const SizedBox(height: 20),
        _Timeline(perf: p),
        const SizedBox(height: 20),
        _EffortCounters(perf: p),
        const SizedBox(height: 16),
        Text(
          'Mide tiempo y esfuerzo; no incluye costo monetario.',
          style: TextStyle(fontSize: 12, color: muted),
        ),
      ],
    );
  }
}

/// Cifra principal: días que lleva abierto el prospecto.
class _Hero extends StatelessWidget {
  const _Hero({required this.days});

  final int? days;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Días abierto', style: TextStyle(fontSize: 12, color: muted)),
        const SizedBox(height: 2),
        Text(
          days == null ? NereusFormat.placeholder : _dias(days!),
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ],
    );
  }

  static String _dias(int value) => '$value ${value == 1 ? 'día' : 'días'}';
}

/// Hitos del prospecto con los días entre ellos. Los hitos sin dato quedan en gris.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.perf});

  final LeadPerformance perf;

  @override
  Widget build(BuildContext context) {
    final p = perf;
    final gapToConversion =
        p.daysToConversion != null && p.daysToFirstContact != null
        ? p.daysToConversion! - p.daysToFirstContact!
        : null;
    final milestones = <_Milestone>[
      const _Milestone(title: 'Creación', detail: 'Día 0', done: true),
      _Milestone(
        title: 'Primer contacto',
        detail: p.daysToFirstContact == null
            ? NereusFormat.placeholder
            : 'Día ${p.daysToFirstContact}',
        done: p.daysToFirstContact != null,
        gapBefore: p.daysToFirstContact,
      ),
      _Milestone(
        title: 'Oportunidad',
        detail:
            p.stage ??
            ((p.opportunitiesCount ?? 0) > 0
                ? '${p.opportunitiesCount} abierta(s)'
                : NereusFormat.placeholder),
        done: (p.opportunitiesCount ?? 0) > 0,
        gapBefore: null,
      ),
      _Milestone(
        title: 'Conversión',
        detail: switch (p.converted) {
          true =>
            p.daysToConversion == null
                ? 'Convertido'
                : 'Día ${p.daysToConversion}',
          false => 'Pendiente',
          null => NereusFormat.placeholder,
        },
        done: p.converted ?? false,
        gapBefore: gapToConversion,
      ),
    ];
    return Column(
      children: [
        for (var i = 0; i < milestones.length; i++)
          _MilestoneRow(
            milestone: milestones[i],
            isLast: i == milestones.length - 1,
          ),
      ],
    );
  }
}

class _Milestone {
  const _Milestone({
    required this.title,
    required this.detail,
    required this.done,
    this.gapBefore,
  });

  final String title;
  final String detail;
  final bool done;

  /// Días transcurridos desde el hito anterior, si se conocen.
  final int? gapBefore;
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({required this.milestone, required this.isLast});

  final _Milestone milestone;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    final line = dark ? NereusTokens.darkLine : NereusTokens.line;
    final dot = milestone.done ? NereusTokens.hydroBlue : line;
    final gap = milestone.gapBefore;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(top: 5),
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                if (!isLast)
                  Expanded(child: Container(width: 1.5, color: line)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (gap != null)
                    Text(
                      '+$gap ${gap == 1 ? 'día' : 'días'}',
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          milestone.title,
                          style: TextStyle(
                            fontSize: 13,
                            color: milestone.done ? null : muted,
                          ),
                        ),
                      ),
                      Text(
                        milestone.detail,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Esfuerzo: contadores sin cajas, cifra grande y etiqueta pequeña.
class _EffortCounters extends StatelessWidget {
  const _EffortCounters({required this.perf});

  final LeadPerformance perf;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    final items = [
      ('Contactos', perf.contactsCount),
      ('Con requerimiento', perf.requirementsWithCount),
      ('Actividades', perf.activitiesCount),
      ('Oportunidades', perf.opportunitiesCount),
    ];
    return Wrap(
      spacing: 28,
      runSpacing: 14,
      children: [
        for (final (label, value) in items)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value?.toString() ?? NereusFormat.placeholder,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(label, style: TextStyle(fontSize: 12, color: muted)),
            ],
          ),
      ],
    );
  }
}
