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
        _Hero(perf: p),
        const SizedBox(height: 8),
        Text(
          'Mide tiempo y esfuerzo; no incluye costo monetario.',
          style: TextStyle(fontSize: 12, color: muted),
        ),
        const SizedBox(height: 22),
        const _SectionTitle(
          'Recorrido',
          'Los hitos por los que pasa un prospecto y los días desde que se creó.',
        ),
        _Timeline(perf: p),
        const SizedBox(height: 22),
        const _SectionTitle(
          'Esfuerzo',
          'Cuánto trabajo se ha dedicado a este prospecto.',
        ),
        _EffortCounters(perf: p),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, this.help);

  final String title;
  final String help;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(help, style: TextStyle(fontSize: 12, color: muted)),
        ],
      ),
    );
  }
}

/// Cifra principal (días abierto) y una lectura en una frase de cómo va.
class _Hero extends StatelessWidget {
  const _Hero({required this.perf});

  final LeadPerformance perf;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    final days = perf.daysOpen;
    final (text, warn) = _reading(perf);
    final status = perf.stage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Días abierto', style: TextStyle(fontSize: 12, color: muted)),
        const SizedBox(height: 2),
        Text(
          days == null ? NereusFormat.placeholder : _dias(days),
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 2),
        Text(
          (perf.converted ?? false)
              ? 'Días entre la creación y la conversión a cliente.'
              : 'Días corridos desde que se creó hasta hoy.',
          style: TextStyle(fontSize: 12, color: muted),
        ),
        if (status != null) ...[
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              style: TextStyle(fontSize: 13, color: muted),
              children: [
                const TextSpan(text: 'Estado del prospecto: '),
                TextSpan(
                  text: leadStatusLabel(status),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                  ),
                ),
              ],
            ),
          ),
        ],
        if (text != null) ...[
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                warn ? Icons.error_outline_rounded : Icons.check_circle_outline,
                size: 16,
                color: warn ? NereusTokens.amber : NereusTokens.hydroBlue,
              ),
              const SizedBox(width: 6),
              Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
            ],
          ),
        ],
      ],
    );
  }

  /// Lectura corta: qué falta o qué sigue. `true` = requiere atención.
  static (String?, bool) _reading(LeadPerformance p) {
    if (p.converted ?? false) {
      return ('Ya es cliente. El proceso de venta se completó.', false);
    }
    final days = p.daysOpen;
    if (p.daysToFirstContact == null && p.contactsCount == 0) {
      return (
        days != null && days > 0
            ? 'Aún no se registra ninguna gestión: lleva $days '
                  '${days == 1 ? 'día' : 'días'} sin tocarse.'
            : 'Aún no se registra ninguna gestión. Registra la primera.',
        true,
      );
    }
    if ((p.opportunitiesCount ?? 0) == 0 && (p.contactsCount ?? 0) > 0) {
      return (
        'Ya hubo contacto. El siguiente paso es crear la oportunidad si hay interés.',
        false,
      );
    }
    final last = p.lastContactAt;
    if (last != null) {
      final ago = DateTime.now().difference(last).inDays;
      if (ago >= 7) {
        return ('Último contacto hace $ago días. Conviene retomarlo.', true);
      }
    }
    return (null, false);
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
    final opps = p.opportunitiesCount ?? 0;
    final milestones = <_Milestone>[
      const _Milestone(
        title: 'Creación',
        detail: 'Día 0',
        note: 'Se registró el prospecto.',
        done: true,
      ),
      _Milestone(
        title: 'Primer contacto',
        detail: p.daysToFirstContact == null
            ? 'Sin contacto'
            : 'Día ${p.daysToFirstContact}',
        note: p.daysToFirstContact == null
            ? 'Todavía no hay ninguna gestión registrada.'
            : 'Primera gestión registrada (llamada, correo, visita…).',
        done: p.daysToFirstContact != null,
        gapBefore: p.daysToFirstContact,
      ),
      _Milestone(
        title: 'Oportunidad',
        detail: opps > 0
            ? '$opps ${opps == 1 ? 'creada' : 'creadas'}'
            : 'Sin oportunidad',
        note: opps > 0
            ? 'Hay una negociación en el Pipeline.'
            : 'Se crea desde la ficha cuando hay interés real.',
        done: opps > 0,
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
        note: 'Pasa a cliente cuando se gana la oportunidad.',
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
    required this.note,
    required this.done,
    this.gapBefore,
  });

  final String title;
  final String detail;

  /// Explicación breve de qué significa el hito.
  final String note;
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
                  if (gap != null && gap > 0)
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
                  Text(
                    milestone.note,
                    style: TextStyle(fontSize: 12, color: muted),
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

/// Esfuerzo: una fila por medida, con la cifra y qué significa.
class _EffortCounters extends StatelessWidget {
  const _EffortCounters({required this.perf});

  final LeadPerformance perf;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    final last = perf.lastContactAt;
    final items = [
      (
        'Gestiones',
        perf.contactsCount?.toString(),
        'Veces que se registró un contacto: llamada, correo, visita…',
      ),
      (
        'Con requerimiento',
        perf.requirementsWithCount?.toString(),
        'Gestiones en que el prospecto pidió algo concreto.',
      ),
      (
        'Actividades',
        perf.activitiesCount?.toString(),
        'Tareas hechas en sus oportunidades (cotizar, visitar, reunión…).',
      ),
      (
        'Oportunidades',
        perf.opportunitiesCount?.toString(),
        'Negociaciones abiertas con este prospecto en el Pipeline.',
      ),
      (
        'Último contacto',
        last == null ? null : NereusFormat.date(last),
        'Fecha de la gestión más reciente.',
      ),
    ];
    return Column(
      children: [
        for (final (label, value, help) in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 64,
                  child: Text(
                    value ?? NereusFormat.placeholder,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(help, style: TextStyle(fontSize: 12, color: muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
