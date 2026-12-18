import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_form.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';

/// Para quién es la oportunidad nueva: un cliente existente o un prospecto.
typedef NewDealOrigin = ({bool isLead, LeadItem? lead});

/// "Nueva oportunidad" desde el Pipeline.
///
/// Lo habitual es crearla desde el cliente (cualquier etapa abierta). La del
/// prospecto también nace en Prospectos, pero se permite aquí para no navegar:
/// va ligada al prospecto y solo en Prospección, igual que allá.
Future<bool> startNewDeal(BuildContext context, WidgetRef ref) async {
  try {
    final stages = await ref.read(opportunityStagesProvider.future);
    final open = [
      for (final stage in stages)
        if (!stage.isClosed && stage.isVisible) stage,
    ]..sort((a, b) => a.order.compareTo(b.order));
    if (open.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('El pipeline todavía no tiene etapas.')),
        );
      }
      return false;
    }
    final leads = await ref.read(leadsProvider((from: null, to: null)).future);
    if (!context.mounted) return false;
    final origin = await showDialog<NewDealOrigin>(
      context: context,
      builder: (_) => _OriginDialog(
        leads: [
          for (final lead in leads)
            if (!lead.isClosed) lead,
        ],
      ),
    );
    if (origin == null || !context.mounted) return false;
    final clients = await ref.read(customerClientsProvider.future);
    if (!context.mounted) return false;

    final lead = origin.lead;
    String? clientId;
    var company = '';
    if (lead != null) {
      final links = (await ref.read(crmRepositoryProvider).lead(lead.id)).links;
      clientId = links.clientId ?? lead.convertedClientId;
      company = links.clientName ?? lead.company ?? '';
    }
    if (!context.mounted) return false;
    final created = await showEntitySheet<bool>(
      context: context,
      title: lead == null
          ? 'Nueva oportunidad de cliente'
          : 'Nueva oportunidad',
      child: OpportunityForm(
        stages: lead == null ? open : [open.first],
        lockStage: lead != null,
        clients: clients,
        initialClientId: clientId,
        initialClientName: company,
        initialLeadId: lead?.id,
        initialTitle: lead == null
            ? null
            : (company.isNotEmpty ? company : lead.firstName),
      ),
    );
    if ((created ?? false) && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Oportunidad creada.')),
      );
    }
    return created ?? false;
  } on Object catch (error) {
    if (context.mounted) showFriendlyError(context, error);
    return false;
  }
}

class _OriginDialog extends StatefulWidget {
  const _OriginDialog({required this.leads});

  final List<LeadItem> leads;

  @override
  State<_OriginDialog> createState() => _OriginDialogState();
}

class _OriginDialogState extends State<_OriginDialog> {
  var _isLead = false;
  LeadItem? _lead;
  var _missing = false;

  void _next() {
    if (_isLead && _lead == null) {
      setState(() => _missing = true);
      return;
    }
    Navigator.pop<NewDealOrigin>(context, (
      isLead: _isLead,
      lead: _isLead ? _lead : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nueva oportunidad'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('¿Para quién es?'),
            const SizedBox(height: 10),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.business_outlined, size: 16),
                  label: Text('Cliente'),
                ),
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.person_search_outlined, size: 16),
                  label: Text('Prospecto'),
                ),
              ],
              selected: {_isLead},
              onSelectionChanged: (value) =>
                  setState(() => _isLead = value.first),
            ),
            const SizedBox(height: 12),
            if (_isLead) ...[
              DropdownButtonFormField<LeadItem>(
                initialValue: _lead,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Prospecto *',
                  errorText: _missing ? 'Elige el prospecto.' : null,
                ),
                items: [
                  for (final lead in widget.leads)
                    DropdownMenuItem(
                      value: lead,
                      child: Text(
                        (lead.company ?? '').isEmpty
                            ? lead.name
                            : '${lead.company} · ${lead.name}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => setState(() {
                  _lead = value;
                  _missing = false;
                }),
              ),
              const SizedBox(height: 8),
              Text(
                'También puedes crearla desde Prospectos. Nace en '
                'Prospección y queda ligada al prospecto.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ] else
              Text(
                'Elige el cliente y la etapa en el siguiente paso.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _next, child: const Text('Continuar')),
      ],
    );
  }
}
