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
import 'package:nereus_app/features/crm/presentation/lead_priority_chip.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

/// Requerimientos asignados a la persona que consulta, agrupados por prioridad.
/// Los vencidos van arriba, con fondo suave rojo.
class MyPendingScreen extends ConsumerWidget {
  const MyPendingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myPendingProvider);
    final items = async.value ?? const <LeadPendingItem>[];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          const PageHeader(
            kicker: 'Kilde',
            title: 'Mis pendientes',
            subtitle: 'Requerimientos asignados a ti, los vencidos primero',
          ),
          Expanded(
            child: AsyncBody(
              isLoading: async.isLoading && !async.hasValue,
              hasError: async.hasError && !async.hasValue,
              isEmpty: items.isEmpty,
              errorMessage: userFacingErrorMessage(async.error ?? 'Error'),
              isNetworkError: isNetworkFailure(async.error ?? 'Error'),
              emptyMessage: 'No tienes requerimientos pendientes',
              onRetry: () => ref.invalidate(myPendingProvider),
              child: _PendingList(items: items),
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingList extends StatelessWidget {
  const _PendingList({required this.items});

  final List<LeadPendingItem> items;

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
        'Último requerimiento: ${NereusFormat.date(item.lastContactAt)}',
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
