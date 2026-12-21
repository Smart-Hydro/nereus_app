import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/json_util.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/quote_share.dart';
import 'package:nereus_app/features/crm/presentation/kilde_flow.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

final kildeClient360Provider =
    FutureProvider.family<Map<String, dynamic>, String>(
      (ref, clientId) => ref.watch(crmRepositoryProvider).client360(clientId),
    );

class KildeClientCard extends ConsumerWidget {
  const KildeClientCard({super.key, required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(kildeClient360Provider(clientId));
    final data = snap.value;
    if (snap.isLoading && data == null) {
      return const Padding(
        padding: EdgeInsets.only(top: 16),
        child: LinearProgressIndicator(),
      );
    }
    if (snap.hasError || data == null) return const SizedBox.shrink();
    final nps = data['nps'];
    final demo = ref.watch(dataModeProvider) == NereusDataMode.fixture;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Comercial', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Derivación: ${derivationLabels[asString(data['derivation'] is Map ? (data['derivation'] as Map)['status'] : '')] ?? 'Por derivar'}',
            ),
            if (nps is Map)
              Text('NPS ${nps['latest_score']} (${nps['count']} respuestas)'),
            _validation(context, data['client']),
            _contacts(context, data['contacts']),
            _block(context, 'Oportunidades', data['opportunities'], 'title'),
            _block(
              context,
              'Cotizaciones',
              data['quotations'],
              'status',
              onRow: (row) {
                final id = asString(row['id']);
                if (id.isEmpty) {
                  context.go('/kilde/cotizaciones');
                  return;
                }
                context.go(quoteSharePath(id, demo: demo));
              },
            ),
            _block(
              context,
              'Órdenes de compra',
              data['purchase_orders'],
              'client_po_number',
            ),
            _block(context, 'Levantamientos', data['surveys'], 'title'),
            _block(context, 'Consultas', data['rfis'], 'question'),
            _milestones(context, data['milestones']),
            _block(context, 'Seguimiento', data['follow_up'], 'description'),
            _block(context, 'Contratos', data['contracts'], 'title'),
            TextButton(
              onPressed: () => context.go('/pipeline?client=$clientId'),
              child: const Text('Ver en el embudo'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _validation(BuildContext context, Object? raw) {
    if (raw is! Map) return const SizedBox.shrink();
    final validatedAt = asString(raw['po_validated_at']);
    final client = asString(raw['commercial_status']) != 'PROSPECT';
    final scheme = Theme.of(context).colorScheme;
    final (icon, label, color) = validatedAt.isNotEmpty
        ? (
            Icons.verified_outlined,
            'Cliente validado por OC · ${formatKildeStamp(validatedAt)}',
            scheme.primary,
          )
        : client
        ? (
            Icons.hourglass_top_outlined,
            'Cliente por validar: falta subir la orden de compra',
            scheme.onSurfaceVariant,
          )
        : (
            Icons.person_search_outlined,
            'Prospecto: pasa a cliente al aceptar una cotización',
            scheme.onSurfaceVariant,
          );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(label, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }

  Widget _contacts(BuildContext context, Object? raw) {
    if (raw is! List || raw.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Personas de la empresa',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          for (final row in raw)
            if (row is Map) Text(clientContactLine(row)),
        ],
      ),
    );
  }

  Widget _milestones(BuildContext context, Object? raw) {
    if (raw is! List || raw.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Hitos de Strøm', style: Theme.of(context).textTheme.titleSmall),
          for (final row in raw)
            if (row is Map) Text(stromMilestoneLine(row)),
        ],
      ),
    );
  }

  String _labeled(String field, Map row) {
    final raw = asString(row[field]);
    if (field == 'status') return quoteStatusLabel(raw);
    if (field.endsWith('_at') || field.endsWith('_on')) {
      return formatKildeStamp(raw);
    }
    return raw;
  }

  Widget _block(
    BuildContext context,
    String title,
    Object? raw,
    String field, {
    void Function(Map row)? onRow,
  }) {
    if (raw is! List || raw.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          for (final row in raw.take(6))
            if (row is Map)
              InkWell(
                onTap: onRow == null ? null : () => onRow(row),
                child: Text(
                  [
                        activityTypeLabel(asString(row['channel'])),
                        _labeled(field, row),
                        formatKildeStamp(asString(row['at'])),
                        visiblePersonName(
                              row['assigned_to_name'] ?? row['created_by_name'],
                            ) ??
                            '',
                      ]
                      .where((part) => part.isNotEmpty && part != field)
                      .join(' · '),
                ),
              ),
        ],
      ),
    );
  }
}

const clientContactTypeLabels = {
  'PRIMARY': 'Contacto principal',
  'SECONDARY': 'Contacto',
  'BILLING': 'Facturación',
  'TECHNICAL': 'Técnico',
  'ADMINISTRATIVE': 'Administrativo',
  'DECISION_MAKER': 'Decide la compra',
};

/// «Ana Soto · Jefa de riego · Contacto principal · ana@empresa.cl».
String clientContactLine(Map row) {
  final name = [
    asString(row['first_name']),
    asString(row['last_name']),
  ].where((part) => part.isNotEmpty).join(' ');
  final type = asString(row['contact_type']);
  return [
    name,
    asString(row['job_title_name']),
    clientContactTypeLabels[type] ?? '',
    if (row['decision_maker'] == true && type != 'DECISION_MAKER')
      'Decide la compra',
    asString(row['email']),
  ].where((part) => part.isNotEmpty).join(' · ');
}
