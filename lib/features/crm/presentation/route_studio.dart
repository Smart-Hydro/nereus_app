part of 'sales_routes_ui.dart';

const _exampleSteps = [
  SalesRouteStep(stepType: 'CALL', title: 'Llamar a {nombre}', hour: 10),
  SalesRouteStep(
    stepType: 'EMAIL',
    dayOffset: 1,
    hour: 11,
    title: 'Presentar la propuesta de valor',
    subject: 'Una conversación sobre {empresa}',
    body: 'Hola {nombre}, soy {ejecutivo}. ¿Cuándo te acomoda conversar sobre las necesidades de {empresa}?',
  ),
  SalesRouteStep(
    stepType: 'TASK',
    dayOffset: 3,
    hour: 10,
    title: 'Revisar el seguimiento de {nombre}',
    condition: 'NO_CONTACT',
  ),
];

bool _automatic(SalesRouteStep step) =>
    step.isEmail && step.emailMode == 'AUTO';

class _StudioGuide extends StatelessWidget {
  const _StudioGuide(this.onExample);
  final VoidCallback onExample;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('¿Para qué sirve una ruta?', style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          const Text(
            'Prepara una secuencia de acciones una vez y reutilízala con cada prospecto u oportunidad.',
          ),
          const SizedBox(height: 12),
          const Text(
            '1. Define los pasos y guarda la plantilla.\n2. Abre una ficha y elige «Aplicar ruta».\n3. Confirma el plan y sigue las acciones en «Mis pendientes».',
          ),
          const Divider(height: 26),
          Text('Ejemplo de primer contacto', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          for (final (i, step) in _exampleSteps.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(routeStepIcon(step.stepType), color: accent, size: 18),
                  const SizedBox(width: 10),
                  Text(
                    'Día ${step.dayOffset}',
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      const [
                        'Llamar',
                        'Revisar y enviar un correo',
                        'Revisar si falta contacto',
                      ][i],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onExample,
            icon: const Icon(Icons.copy_outlined, size: 16),
            label: const Text('Usar este ejemplo'),
          ),
          const Text(
            'Puedes editarlo antes de guardar. El ejemplo no envía correos por sí solo.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _StudioRoute extends StatelessWidget {
  const _StudioRoute(this.route, this.edit, this.archive);
  final SalesRoute route;
  final VoidCallback edit;
  final VoidCallback archive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(route.name, style: theme.textTheme.titleMedium),
                ),
                if (route.canEdit) ...[
                  IconButton(
                    tooltip: 'Editar',
                    onPressed: edit,
                    icon: const Icon(Icons.edit_outlined, size: 20),
                  ),
                  IconButton(
                    tooltip: 'Archivar',
                    onPressed: archive,
                    icon: const Icon(Icons.archive_outlined, size: 20),
                  ),
                ],
              ],
            ),
            Text(
              [
                routeTargets[route.target] ?? route.target,
                if (route.isTeam) 'Equipo' else route.ownerName ?? 'Personal',
                '${route.steps.length} pasos',
                '${route.activeEnrollments} en curso',
              ].join(' · '),
              style: theme.textTheme.bodySmall,
            ),
            if (route.description.isNotEmpty) Text(route.description),
            if (route.triggerStageName != null)
              Text('Se activa al entrar a ${route.triggerStageName}.'),
            if (route.steps.any(_automatic))
              const Text(
                'Incluye envío automático de correo',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Ver pasos'),
              children: [
                for (final step in route.steps)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(routeStepIcon(step.stepType)),
                    title: Text(step.title),
                    subtitle: Text(
                      [
                        step.summary,
                        if (step.condition != 'ALWAYS')
                          routeConditions[step.condition] ?? step.condition,
                      ].join(' · '),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
