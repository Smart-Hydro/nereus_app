import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/domain/sales_routes.dart';
import 'package:nereus_app/features/crm/presentation/route_actions.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:url_launcher/url_launcher.dart';

part 'route_studio.dart';

final salesRoutesProvider = FutureProvider<List<SalesRoute>>(
  (ref) => ref.watch(crmRepositoryProvider).salesRoutes(),
);

final opportunityRoutesProvider =
    FutureProvider.family<List<SalesRouteEnrollment>, String>(
      (ref, id) => ref.watch(crmRepositoryProvider).opportunityRoutes(id),
    );

final leadRoutesProvider =
    FutureProvider.family<List<SalesRouteEnrollment>, String>(
      (ref, id) => ref.watch(crmRepositoryProvider).leadRoutes(id),
    );

final myRouteRunsProvider = FutureProvider<List<MyRouteRun>>(
  (ref) => ref.watch(crmRepositoryProvider).myRouteRuns(),
);

const _routePlaceholders =
    'Puedes usar {nombre}, {empresa}, {oportunidad} y {ejecutivo}.';

bool _seesTeam(WidgetRef ref) {
  final role = ref.read(sessionProvider).value?.currentBranch?.roleCode;
  return role != null && kildeSeesTeam(role);
}

/// Rutas de una oportunidad.
class OpportunityRoutesCard extends RoutesCard {
  const OpportunityRoutesCard({
    super.key,
    required String opportunityId,
    required super.canWrite,
    required super.onChanged,
  }) : super(opportunityId: opportunityId);
}

/// Rutas de un prospecto u oportunidad: aplicar una (viendo el plan antes de
/// confirmar), hacer cada acción cuando toca y ver lo que ya se hizo.
class RoutesCard extends ConsumerWidget {
  const RoutesCard({
    super.key,
    this.leadId,
    this.opportunityId,
    required this.canWrite,
    required this.onChanged,
  }) : assert(
         leadId != null || opportunityId != null,
         'Indica el prospecto o la oportunidad.',
       );

  final String? leadId;
  final String? opportunityId;
  final bool canWrite;
  final Future<void> Function() onChanged;

  bool get _forLead => opportunityId == null;
  String get _target => _forLead ? 'LEAD' : 'OPPORTUNITY';

  FutureProvider<List<SalesRouteEnrollment>> get _provider => _forLead
      ? leadRoutesProvider(leadId!)
      : opportunityRoutesProvider(opportunityId!);

  Future<void> _reload(WidgetRef ref) async {
    ref
      ..invalidate(_provider)
      ..invalidate(myRouteRunsProvider)
      ..invalidate(salesRoutesProvider);
    await onChanged();
  }

  Future<void> _enroll(BuildContext context, WidgetRef ref) async {
    final all = await ref.read(salesRoutesProvider.future);
    final routes = [
      for (final route in all)
        if (route.target == _target) route,
    ];
    if (!context.mounted) return;
    final route = await showDialog<SalesRoute>(
      context: context,
      builder: (context) => _PickRouteDialog(routes: routes, target: _target),
    );
    if (route == null || !context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => RoutePlanDialog(route: route),
    );
    if (!(ok ?? false) || !context.mounted) return;
    try {
      final repo = ref.read(crmRepositoryProvider);
      if (_forLead) {
        await repo.enrollLeadInRoute(leadId!, route.id);
      } else {
        await repo.enrollInRoute(opportunityId!, route.id);
      }
      await _reload(ref);
      if (context.mounted) {
        showFriendlyOk(
          context,
          'Ruta «${route.name}» aplicada. Las acciones te aparecen cuando tocan.',
        );
      }
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _stop(
    BuildContext context,
    WidgetRef ref,
    SalesRouteEnrollment enrollment,
  ) async {
    final ok = await confirmAction(
      context,
      title: 'Detener ruta',
      message:
          'Se cancelan las acciones que faltan de «${enrollment.routeName}». '
          'Lo ya hecho queda registrado.',
      confirmLabel: 'Detener',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(crmRepositoryProvider).stopRouteEnrollment(enrollment.id);
      await _reload(ref);
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _act(
    BuildContext context,
    WidgetRef ref,
    SalesRouteEnrollment enrollment,
    SalesRouteRun run,
  ) async {
    final done = await runRouteAction(
      context,
      run: run,
      routeName: enrollment.routeName,
      contact: enrollment.contact,
    );
    if (done) await _reload(ref);
  }

  Future<void> _skip(
    BuildContext context,
    WidgetRef ref,
    SalesRouteRun run,
  ) async {
    if (await skipRouteAction(context, ref, run)) await _reload(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(_provider);
    final rows = snap.value ?? const <SalesRouteEnrollment>[];
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.route_outlined, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Rutas',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (canWrite)
                TextButton.icon(
                  onPressed: () => _enroll(context, ref),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Aplicar ruta'),
                ),
            ],
          ),
          if (snap.isLoading && rows.isEmpty) const LinearProgressIndicator(),
          if (snap.hasError)
            Text(
              userFacingErrorMessage(snap.error!),
              style: TextStyle(color: muted, fontSize: 12.5),
            )
          else if (!snap.isLoading && rows.isEmpty)
            Text(
              'Sin rutas. Una ruta te programa reuniones, correos, WhatsApp '
              'y llamadas; tú confirmas cada una cuando toca.',
              style: TextStyle(color: muted, fontSize: 12.5),
            ),
          for (final enrollment in rows) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    enrollment.routeName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  routeEnrollmentStatuses[enrollment.status] ??
                      enrollment.status,
                  style: TextStyle(fontSize: 12, color: muted),
                ),
                if (canWrite && enrollment.isActive)
                  IconButton(
                    tooltip: 'Detener ruta',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _stop(context, ref, enrollment),
                    icon: const Icon(Icons.stop_circle_outlined, size: 18),
                  ),
              ],
            ),
            if (enrollment.stopReason.isNotEmpty)
              Text(
                enrollment.stopReason,
                style: TextStyle(fontSize: 12, color: muted),
              ),
            for (final run in enrollment.runs)
              RouteRunLine(
                run: run,
                onAct: canWrite && run.isOpen
                    ? () => _act(context, ref, enrollment, run)
                    : null,
                onSkip: canWrite && run.isOpen
                    ? () => _skip(context, ref, run)
                    : null,
              ),
          ],
        ],
      ),
    );
  }
}

class _PickRouteDialog extends ConsumerWidget {
  const _PickRouteDialog({required this.routes, required this.target});

  final List<SalesRoute> routes;
  final String target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlertDialog(
      title: const Text('Aplicar una ruta'),
      content: SizedBox(
        width: 460,
        child: routes.isEmpty
            ? Text(
                'Aún no tienes rutas para '
                '${routeTargets[target]?.toLowerCase() ?? ''}. Crea la tuya: '
                'por ejemplo, reunión con Meet el día 0, WhatsApp el día 1 '
                'y correo de seguimiento el día 3.',
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final route in routes)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      onTap: () => Navigator.pop(context, route),
                      leading: Icon(
                        route.isTeam
                            ? Icons.groups_outlined
                            : Icons.person_outline,
                      ),
                      title: Text(route.name),
                      subtitle: Text(
                        [
                          "${route.steps.length} ${route.steps.length == 1 ? 'acción' : 'acciones'}",
                          if (route.isTeam) 'del equipo' else 'personal',
                          if (route.description.isNotEmpty) route.description,
                        ].join(' · '),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            final saved = await showDialog<bool>(
              context: context,
              builder: (_) => SalesRouteEditor(
                target: target,
                canShareWithTeam: _seesTeam(ref),
              ),
            );
            if ((saved ?? false) && context.mounted) {
              ref.invalidate(salesRoutesProvider);
              Navigator.pop(context);
            }
          },
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Crear ruta'),
        ),
      ],
    );
  }
}

/// Plan de la ruta con las fechas de cada acción, para confirmar.
class RoutePlanDialog extends StatelessWidget {
  const RoutePlanDialog({super.key, required this.route, this.now});

  final SalesRoute route;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final plan = routePlan(route, now ?? DateTime.now());
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    return AlertDialog(
      scrollable: true,
      title: Text('Plan: ${route.name}'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Al confirmar, las acciones se programan y aparecen en «Mis pendientes» cuando llega su hora.',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 8),
            if (route.steps.any(_automatic))
              const Text(
                'Atención. Los correos con «Enviar solo» pueden salir al confirmar si ya llegó su hora.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            for (final (date, step) in plan)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(routeStepIcon(step.stepType)),
                title: Text(step.title),
                subtitle: Text(
                  [
                    '${NereusFormat.dateOf(date)} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}',
                    routeStepTypes[step.stepType] ?? step.stepType,
                    if (step.isEmail)
                      routeEmailModes[step.emailMode] ?? step.emailMode,
                    if (step.isMeeting) '${step.durationMinutes} min',
                    if (step.condition != 'ALWAYS')
                      routeConditions[step.condition] ?? step.condition,
                  ].join(' · '),
                  style: TextStyle(color: muted),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(Icons.check, size: 18),
          label: const Text('Confirmar ruta'),
        ),
      ],
    );
  }
}

/// Una acción de la ruta: cuándo, qué, estado y su botón cuando toca.
class RouteRunLine extends StatelessWidget {
  const RouteRunLine({super.key, required this.run, this.onAct, this.onSkip});

  final SalesRouteRun run;
  final VoidCallback? onAct;
  final VoidCallback? onSkip;

  IconData get _icon => switch (run.status) {
    'SENT' => Icons.mark_email_read_outlined,
    'DONE' => Icons.check_circle_outline,
    'TASK' => routeStepIcon(run.stepType),
    'SKIPPED' => Icons.redo,
    'CANCELLED' => Icons.block,
    _ => Icons.schedule,
  };

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    final due = run.dueAt;
    final type = routeStepTypes[run.stepType] ?? run.stepType;
    final link = run.meetUrl.isNotEmpty
        ? (run.meetUrl, 'Abrir Meet')
        : run.externalUrl.isNotEmpty
        ? (run.externalUrl, 'Abrir en Keep')
        : null;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(_icon, size: 15, color: run.isOpen ? null : muted),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              [
                if (due != null) NereusFormat.date(due),
                type,
                run.title,
                routeRunStatuses[run.status] ?? run.status,
                if (run.result.isNotEmpty) run.result,
                if (run.note.isNotEmpty) run.note,
              ].join(' · '),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: run.isOpen ? FontWeight.w600 : null,
              ),
            ),
          ),
          if (link != null)
            TextButton(
              onPressed: () => launchUrl(
                Uri.parse(link.$1),
                mode: LaunchMode.externalApplication,
              ),
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: Text(link.$2),
            ),
          if (onSkip != null)
            IconButton(
              tooltip: 'Omitir',
              visualDensity: VisualDensity.compact,
              onPressed: onSkip,
              icon: const Icon(Icons.redo, size: 16),
            ),
          if (onAct != null)
            FilledButton.tonal(
              onPressed: onAct,
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              child: Text(routeActionLabel(run.stepType)),
            ),
        ],
      ),
    );
  }
}

/// Abre el gestor de rutas: el líder ve todas y crea rutas del equipo; el
/// vendedor ve las del equipo y crea las suyas.
Future<void> showRoutesManager(
  BuildContext context,
  WidgetRef ref, {
  String? target,
}) => showDialog<void>(
  context: context,
  builder: (_) =>
      _RoutesManager(canShareWithTeam: _seesTeam(ref), target: target),
);

/// Resumen de rutas para el líder en Equipo, con acceso al editor.
class SalesRoutesSection extends ConsumerWidget {
  const SalesRoutesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(salesRoutesProvider);
    final routes = snap.value ?? const <SalesRoute>[];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: GlassCard(
        child: Row(
          children: [
            const Icon(Icons.route_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Rutas de venta',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    snap.isLoading && routes.isEmpty
                        ? 'Cargando…'
                        : routes.isEmpty
                        ? 'Paquetes de reuniones, correos, WhatsApp y '
                              'llamadas para prospectos y oportunidades.'
                        : '${routes.length} ruta${routes.length == 1 ? '' : 's'} · '
                              '${routes.fold<int>(0, (sum, r) => sum + r.activeEnrollments)} '
                              'en curso',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ],
              ),
            ),
            FilledButton.tonal(
              onPressed: () => showRoutesManager(context, ref),
              child: const Text('Gestionar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoutesManager extends ConsumerWidget {
  const _RoutesManager({required this.canShareWithTeam, this.target});
  final String? target;

  final bool canShareWithTeam;

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, [
    SalesRoute? route,
    bool example = false,
  ]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => SalesRouteEditor(
        initial: route,
        example: example,
        target: example ? 'LEAD' : target,
        canShareWithTeam: canShareWithTeam,
      ),
    );
    if (saved ?? false) ref.invalidate(salesRoutesProvider);
  }

  Future<void> _archive(
    BuildContext context,
    WidgetRef ref,
    SalesRoute route,
  ) async {
    final ok = await confirmAction(
      context,
      title: 'Archivar ruta',
      message: route.activeEnrollments > 0
          ? 'Se detiene en ${route.activeEnrollments} prospecto(s) u '
                'oportunidad(es) en curso.'
          : '¿Archivar «${route.name}»?',
      confirmLabel: 'Archivar',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(crmRepositoryProvider).archiveSalesRoute(route.id);
      ref.invalidate(salesRoutesProvider);
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(salesRoutesProvider);
    final routes = [
      for (final route in snap.value ?? const <SalesRoute>[])
        if (target == null || route.target == target) route,
    ];
    return AlertDialog(
      title: const Text('Estudio de rutas'),
      content: SizedBox(
        width: 640,
        child: ListView(
          shrinkWrap: true,
          children: [
            _StudioGuide(() => _edit(context, ref, null, true)),
            const SizedBox(height: 18),
            Text(
              target == 'LEAD'
                  ? 'Rutas para prospectos (${routes.length})'
                  : 'Rutas disponibles (${routes.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            if (snap.isLoading)
              const LinearProgressIndicator()
            else if (snap.hasError)
              TextButton(
                onPressed: () => ref.invalidate(salesRoutesProvider),
                child: const Text(
                  'No se pudieron cargar las rutas. Reintentar',
                ),
              )
            else if (routes.isEmpty)
              const Text(
                'Usa el ejemplo o elige «Nueva ruta» para empezar desde cero.',
              ),
            for (final route in routes)
              _StudioRoute(
                route,
                () => _edit(context, ref, route),
                () => _archive(context, ref, route),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
        FilledButton.icon(
          onPressed: () => _edit(context, ref),
          icon: const Icon(Icons.add),
          label: const Text('Nueva ruta'),
        ),
      ],
    );
  }
}

/// Editor de una ruta: datos generales y pasos.
class SalesRouteEditor extends ConsumerStatefulWidget {
  const SalesRouteEditor({
    super.key,
    this.initial,
    this.example = false,
    this.target,
    this.canShareWithTeam = false,
  });

  final SalesRoute? initial;
  final bool example;

  /// Destino por defecto de una ruta nueva.
  final String? target;

  /// El líder puede dejarla para todo el equipo.
  final bool canShareWithTeam;

  @override
  ConsumerState<SalesRouteEditor> createState() => _SalesRouteEditorState();
}

class _SalesRouteEditorState extends ConsumerState<SalesRouteEditor> {
  late final _name = TextEditingController(
    text: widget.example ? 'Primer contacto comercial' : widget.initial?.name,
  );
  late final _description = TextEditingController(
    text: widget.initial?.description,
  );
  late String _target =
      widget.initial?.target ?? widget.target ?? 'OPPORTUNITY';
  late bool _team =
      widget.initial?.isTeam ?? (!widget.example && widget.canShareWithTeam);
  late String? _triggerStageId = widget.initial?.triggerStageId;
  late bool _stopOnStageChange = widget.initial?.stopOnStageChange ?? true;
  late List<SalesRouteStep> _steps = [
    ...?widget.initial?.steps,
    if (widget.example)
      ..._exampleSteps
    else if ((widget.initial?.steps ?? const []).isEmpty)
      if (widget.target == 'LEAD')
        const SalesRouteStep(stepType: 'MEETING', title: 'Reunión con {nombre}')
      else
        const SalesRouteStep(stepType: 'CALL', title: 'Llamar a {nombre}'),
  ];
  late final _stepKeys = [for (final _ in _steps) UniqueKey()];
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _update(int index, SalesRouteStep step) =>
      setState(() => _steps = [..._steps]..[index] = step);

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Ponle un nombre a la ruta.');
      return;
    }
    if (_steps.any((s) => s.title.trim().isEmpty)) {
      setState(() => _error = 'Cada paso necesita un título.');
      return;
    }
    if (_steps.any((s) => s.isEmail && s.subject.trim().isEmpty)) {
      setState(() => _error = 'Cada correo necesita asunto.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(crmRepositoryProvider)
          .saveSalesRoute(
            SalesRoute.body(
              name: _name.text.trim(),
              description: _description.text.trim(),
              target: _target,
              team: widget.canShareWithTeam && _team,
              triggerStageId: _triggerStageId,
              stopOnStageChange: _stopOnStageChange,
              steps: _steps,
            ),
            id: widget.initial?.id,
          );
      if (mounted) Navigator.pop(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error is ApiError ? error.message : 'No pudimos guardar.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final stages = [
      for (final stage
          in ref.watch(opportunityStagesProvider).value ??
              const <OpportunityStageItem>[])
        if (!stage.isClosed) stage,
    ];
    return AlertDialog(
      title: Text(widget.initial == null ? 'Nueva ruta' : 'Editar ruta'),
      content: SizedBox(
        width: 680,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Nombre'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _description,
                decoration: const InputDecoration(
                  labelText: 'Descripción (opcional)',
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: [
                  for (final e in routeTargets.entries)
                    ButtonSegment(value: e.key, label: Text(e.value)),
                ],
                selected: {_target},
                onSelectionChanged: (v) => setState(() => _target = v.first),
              ),
              if (widget.canShareWithTeam)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _team,
                  onChanged: (value) => setState(() => _team = value),
                  title: const Text('Ruta del equipo'),
                  subtitle: const Text(
                    'Todos la pueden aplicar. Si no, queda solo para ti.',
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Es tu ruta personal: solo tú la ves y la aplicas.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              if (_target == 'OPPORTUNITY') ...[
                DropdownButtonFormField<String?>(
                  initialValue: stages.any((s) => s.id == _triggerStageId)
                      ? _triggerStageId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Inscribir sola al entrar a la etapa',
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Nunca: solo a mano'),
                    ),
                    for (final stage in stages)
                      DropdownMenuItem(
                        value: stage.id,
                        child: Text(stage.name),
                      ),
                  ],
                  onChanged: (value) => setState(() => _triggerStageId = value),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _stopOnStageChange,
                  onChanged: (value) =>
                      setState(() => _stopOnStageChange = value),
                  title: const Text(
                    'Detener si la oportunidad cambia de etapa',
                  ),
                  subtitle: const Text(
                    'Siempre se detiene si se gana, se pierde o se archiva.',
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'Pasos del seguimiento',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const Text(
                'El día 0 es el día en que aplicas la ruta. El día 1 es el día siguiente. Cada paso tiene su propio horario.',
                style: TextStyle(fontSize: 13),
              ),
              if (_steps.any(_automatic))
                const Text(
                  'Los correos con «Enviar solo» salen sin pedir confirmación.',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              const Text(_routePlaceholders, style: TextStyle(fontSize: 12)),
              for (final (index, step) in _steps.indexed)
                _StepEditor(
                  key: _stepKeys[index],
                  index: index,
                  step: step,
                  onChanged: (value) => _update(index, value),
                  onRemove: _steps.length == 1
                      ? null
                      : () => setState(
                          () {
                            _stepKeys.removeAt(index);
                            _steps.removeAt(index);
                          },
                        ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _steps.length >= 30
                      ? null
                      : () => setState(
                          () {
                            _stepKeys.add(UniqueKey());
                            _steps.add(
                              SalesRouteStep(
                                dayOffset: _steps.isEmpty
                                    ? 0
                                    : _steps.last.dayOffset + 2,
                              ),
                            );
                          },
                        ),
                  icon: const Icon(Icons.add),
                  label: const Text('Agregar paso'),
                ),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: const TextStyle(color: NereusTokens.danger),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Guardando…' : 'Guardar'),
        ),
      ],
    );
  }
}

class _StepEditor extends StatefulWidget {
  const _StepEditor({
    super.key,
    required this.index,
    required this.step,
    required this.onChanged,
    this.onRemove,
  });

  final int index;
  final SalesRouteStep step;
  final ValueChanged<SalesRouteStep> onChanged;
  final VoidCallback? onRemove;

  @override
  State<_StepEditor> createState() => _StepEditorState();
}

class _StepEditorState extends State<_StepEditor> {
  late final _title = TextEditingController(text: widget.step.title);
  late final _subject = TextEditingController(text: widget.step.subject);
  late final _body = TextEditingController(text: widget.step.body);
  late final _day = TextEditingController(text: '${widget.step.dayOffset}');
  late final _hour = TextEditingController(text: '${widget.step.hour}');

  @override
  void dispose() {
    for (final c in [_title, _subject, _body, _day, _hour]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final emit = widget.onChanged;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: GlassCard(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  'Paso ${widget.index + 1}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                if (widget.onRemove != null)
                  IconButton(
                    tooltip: 'Quitar paso',
                    visualDensity: VisualDensity.compact,
                    onPressed: widget.onRemove,
                    icon: const Icon(Icons.delete_outline, size: 18),
                  ),
              ],
            ),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                SizedBox(
                  width: 190,
                  child: DropdownButtonFormField<String>(
                    initialValue: step.stepType,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Tipo'),
                    items: [
                      for (final e in routeStepTypes.entries)
                        DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => emit(step.copyWith(stepType: v)),
                  ),
                ),
                SizedBox(
                  width: 80,
                  child: TextField(
                    controller: _day,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Día'),
                    onChanged: (v) => emit(
                      step.copyWith(
                        dayOffset: (int.tryParse(v) ?? 0).clamp(0, 365),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 80,
                  child: TextField(
                    controller: _hour,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Hora'),
                    onChanged: (v) => emit(
                      step.copyWith(hour: (int.tryParse(v) ?? 9).clamp(0, 23)),
                    ),
                  ),
                ),
                SizedBox(
                  width: 300,
                  child: DropdownButtonFormField<String>(
                    initialValue: step.condition,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Condición'),
                    items: [
                      for (final e in routeConditions.entries)
                        DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => emit(step.copyWith(condition: v)),
                  ),
                ),
              ],
            ),
            TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Título'),
              onChanged: (v) => emit(step.copyWith(title: v)),
            ),
            if (step.isMeeting)
              Wrap(
                spacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 130,
                    child: DropdownButtonFormField<int>(
                      initialValue:
                          const [
                            15,
                            30,
                            45,
                            60,
                            90,
                            120,
                          ].contains(step.durationMinutes)
                          ? step.durationMinutes
                          : 30,
                      decoration: const InputDecoration(labelText: 'Duración'),
                      items: [
                        for (final m in const [15, 30, 45, 60, 90, 120])
                          DropdownMenuItem(value: m, child: Text('$m min')),
                      ],
                      onChanged: (v) =>
                          emit(step.copyWith(durationMinutes: v ?? 30)),
                    ),
                  ),
                  FilterChip(
                    selected: step.withMeet,
                    onSelected: (v) => emit(step.copyWith(withMeet: v)),
                    avatar: const Icon(Icons.videocam_outlined, size: 16),
                    label: const Text('Con Google Meet'),
                  ),
                  const Text(
                    'Al confirmarla eliges fecha y hora; se crea en tu '
                    'Calendar con invitación al contacto.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            if (step.isEmail) ...[
              const SizedBox(height: 6),
              SegmentedButton<String>(
                segments: [
                  for (final e in routeEmailModes.entries)
                    ButtonSegment(value: e.key, label: Text(e.value)),
                ],
                selected: {step.emailMode},
                onSelectionChanged: (v) =>
                    emit(step.copyWith(emailMode: v.first)),
              ),
              Text(
                step.emailMode == 'AUTO'
                    ? 'Sale solo desde el Gmail del ejecutivo. Si no tiene '
                          'Google conectado o el contacto no tiene correo, '
                          'queda como tarea para revisar.'
                    : 'Se crea una tarea con el borrador; el ejecutivo lo '
                          'revisa y lo envía con un clic.',
                style: const TextStyle(fontSize: 12),
              ),
              TextField(
                controller: _subject,
                decoration: const InputDecoration(labelText: 'Asunto'),
                onChanged: (v) => emit(step.copyWith(subject: v)),
              ),
            ],
            TextField(
              controller: _body,
              minLines: 2,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: step.isEmail || step.stepType == 'WHATSAPP'
                    ? 'Mensaje'
                    : step.stepType == 'KEEP'
                    ? 'Contenido de la nota'
                    : 'Indicaciones (opcional)',
                alignLabelWithHint: true,
              ),
              onChanged: (v) => emit(step.copyWith(body: v)),
            ),
          ],
        ),
      ),
    );
  }
}
