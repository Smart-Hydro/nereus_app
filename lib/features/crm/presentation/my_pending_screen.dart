import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/page_header.dart';
import 'package:nereus_app/features/crm/domain/lead_pending.dart';
import 'package:nereus_app/features/crm/domain/lead_priority.dart';
import 'package:nereus_app/features/crm/domain/sales_routes.dart';
import 'package:nereus_app/features/crm/presentation/lead_priority_chip.dart';
import 'package:nereus_app/features/crm/presentation/route_actions.dart';
import 'package:nereus_app/features/crm/presentation/sales_routes_ui.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

/// Requerimientos asignados a la persona que consulta, agrupados por prioridad.
/// Los vencidos van arriba, con fondo suave rojo.
class MyPendingScreen extends ConsumerWidget {
  const MyPendingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myPendingProvider);
    final items = async.value ?? const <LeadPendingItem>[];
    final runs = ref.watch(myRouteRunsProvider).value ?? const <MyRouteRun>[];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          const PageHeader(
            title: 'Mis pendientes',
            subtitle: 'Acciones asignadas a ti, las vencidas primero',
          ),
          Expanded(
            child: AsyncBody(
              isLoading: async.isLoading && !async.hasValue,
              hasError: async.hasError && !async.hasValue,
              isEmpty: items.isEmpty && runs.isEmpty,
              errorMessage: userFacingErrorMessage(async.error ?? 'Error'),
              isNetworkError: isNetworkFailure(async.error ?? 'Error'),
              emptyMessage: 'No tienes acciones pendientes',
              onRetry: () => ref
                ..invalidate(myPendingProvider)
                ..invalidate(myRouteRunsProvider),
              child: _PendingList(items: items, runs: runs),
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingList extends StatelessWidget {
  const _PendingList({required this.items, this.runs = const []});

  final List<LeadPendingItem> items;
  final List<MyRouteRun> runs;

  @override
  Widget build(BuildContext context) {
    final overdue = [
      for (final i in items)
        if (i.isOverdue) i,
    ];
    final open = [
      for (final i in items)
        if (!i.isOverdue) i,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        if (runs.isNotEmpty) ...[
          _GroupTitle(label: 'Acciones de tus rutas', count: runs.length),
          for (final item in runs) _RouteRunRow(item: item),
        ],
        if (overdue.isNotEmpty) ...[
          _GroupTitle(label: 'Vencidos', count: overdue.length),
          for (final item in overdue) _PendingRow(item: item),
        ],
        for (final level in LeadPriority.all)
          if (open.any((i) => i.priorityLevel == level)) ...[
            _GroupTitle(
              label: level.label,
              count: open.where((i) => i.priorityLevel == level).length,
            ),
            for (final item in open)
              if (item.priorityLevel == level) _PendingRow(item: item),
          ],
      ],
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
      child: Text(
        '$label ($count)',
        style: Theme.of(context).textTheme.titleSmall,
      ),
    );
  }
}

class _PendingRow extends StatelessWidget {
  const _PendingRow({required this.item});

  final LeadPendingItem item;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    final red = NereusTokens.readable(context, NereusTokens.danger);
    final due = item.requirementDueDate;
    final meta = [
      if (due != null)
        '${item.isOverdue ? 'Vencido' : 'Vence'} ${NereusFormat.dateOf(due)}',
      if ((item.requirementAssignedToName ?? '').isNotEmpty)
        'Atiende: ${item.requirementAssignedToName}',
      if (item.lastContactAt != null)
        'Última acción: ${NereusFormat.date(item.lastContactAt)}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        decoration: BoxDecoration(
          color: item.isOverdue
              ? NereusTokens.danger.withValues(alpha: dark ? 0.16 : 0.07)
              : null,
          borderRadius: BorderRadius.circular(NereusTokens.radiusLg),
        ),
        child: GlassCard(
          onTap: () => context.go('/prospectos?lead=${item.id}'),
          semanticLabel: item.name,
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.name,
                      style: Theme.of(context).textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  LeadPriorityChip(priority: item.priority),
                ],
              ),
              if ((item.company ?? '').isNotEmpty)
                Text(
                  item.company!,
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              if ((item.requirementText ?? '').isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  item.requirementText!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (meta.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  meta,
                  style: TextStyle(
                    fontSize: 12,
                    color: item.isOverdue ? red : muted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Acción de ruta que toca hoy (o está atrasada), con su botón.
class _RouteRunRow extends ConsumerWidget {
  const _RouteRunRow({required this.item});

  final MyRouteRun item;

  Future<void> _reload(WidgetRef ref) async {
    ref.invalidate(myRouteRunsProvider);
    if (item.leadId case final id?) ref.invalidate(leadRoutesProvider(id));
    if (item.opportunityId case final id?) {
      ref.invalidate(opportunityRoutesProvider(id));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final run = item.run;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    final due = run.dueAt;
    final late = due != null && due.isBefore(DateTime.now());
    final open = item.opportunityId != null
        ? '/pipeline/${item.opportunityId}'
        : '/prospectos?lead=${item.leadId}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        onTap: () => context.go(open),
        semanticLabel: run.title,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(routeStepIcon(run.stepType)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    run.title,
                    style: Theme.of(context).textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    [
                      item.targetName,
                      item.routeName,
                      if (due != null)
                        '${late ? 'Desde' : 'Hoy'} ${NereusFormat.date(due)}',
                    ].where((p) => p.isNotEmpty).join(' · '),
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Omitir',
              onPressed: () async {
                if (await skipRouteAction(context, ref, run)) {
                  await _reload(ref);
                }
              },
              icon: const Icon(Icons.redo, size: 18),
            ),
            FilledButton.tonal(
              onPressed: () async {
                final done = await runRouteAction(
                  context,
                  run: run,
                  routeName: item.routeName,
                  contact: item.contact,
                );
                if (done) await _reload(ref);
              },
              child: Text(routeActionLabel(run.stepType)),
            ),
          ],
        ),
      ),
    );
  }
}
