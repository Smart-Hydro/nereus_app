import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/presentation/client_po_dialog.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';

/// Etapa «Reunión técnico-comercial» de la oportunidad. Null si no existe.
OpportunityStageItem? techMeetingStage(List<OpportunityStageItem> stages) =>
    stages.where((s) {
      final name = s.name.toLowerCase();
      return name.contains('técnico') || name.contains('tecnico');
    }).firstOrNull;

/// El destino es la reunión técnico-comercial y la oportunidad no está ahí.
OpportunityStageItem? techMeetingTarget(
  List<OpportunityStageItem> stages,
  OpportunityItem deal,
  String stageId,
) {
  final target = techMeetingStage(stages);
  if (target == null || target.id != stageId || deal.stageId == stageId) {
    return null;
  }
  return target;
}

/// Pide la OC (si falta) y, opcionalmente, la fecha de la reunión; luego mueve
/// la oportunidad. Devuelve true si la oportunidad cambió de etapa.
Future<bool> showPassToTechMeeting(
  BuildContext context,
  WidgetRef ref, {
  required OpportunityItem deal,
  required OpportunityStageItem target,
}) async {
  final repo = ref.read(crmRepositoryProvider);
  var quotes = await repo.quotations(opportunityId: deal.id);
  if (!context.mounted) return false;
  var withPo = quotes.where((q) => q.poNumber != null).firstOrNull;
  if (withPo == null) {
    final accepted = quotes.where((q) => canRegisterClientPo(q.status));
    if (accepted.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Falta la orden de compra'),
          content: const Text(
            'Para pasar a la reunión técnico-comercial la cotización '
            'tiene que estar aprobada y con la OC del cliente adjunta. '
            'Marca como aprobada la cotización y adjunta la OC desde el '
            'cuadro de cotizaciones.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
      return false;
    }
    final attach = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Falta la orden de compra'),
        content: const Text(
          'La cotización está aprobada, pero falta adjuntar la OC del '
          'cliente para pasar a la reunión técnico-comercial.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Adjuntar OC'),
          ),
        ],
      ),
    );
    if (attach != true || !context.mounted) return false;
    final input = await askClientPo(context);
    if (input == null || !context.mounted) return false;
    try {
      await repo.registerClientPo(
        quotationId: accepted.first.id,
        number: input.number,
        receivedOn: input.receivedOn,
        netAmount: input.netAmount,
        fileBytes: input.file?.bytes,
        filename: input.file?.name,
      );
      quotes = await repo.quotations(opportunityId: deal.id);
      withPo = quotes.where((q) => q.poNumber != null).firstOrNull;
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
      return false;
    }
    if (withPo == null || !context.mounted) return false;
  }
  final plan = await showDialog<_MeetingPlan>(
    context: context,
    builder: (context) =>
        _MeetingDialog(po: withPo!.poNumber ?? '', target: target),
  );
  if (plan == null) return false;
  try {
    await repo.move(id: deal.id, stageId: target.id);
    final when = plan.date;
    if (when != null) {
      await repo.createActivity(
        opportunityId: deal.id,
        activityType: 'MEETING',
        description: 'Reunión técnico-comercial',
        scheduledAt: DateTime(when.year, when.month, when.day, 10),
      );
    }
    ref.invalidate(opportunityQuotesProvider);
    refreshCrm(ref);
    return true;
  } on Object catch (error) {
    if (context.mounted) showFriendlyError(context, error);
    return false;
  }
}

class _MeetingPlan {
  const _MeetingPlan(this.date);

  final DateTime? date;
}

class _MeetingDialog extends StatefulWidget {
  const _MeetingDialog({required this.po, required this.target});

  final String po;
  final OpportunityStageItem target;

  @override
  State<_MeetingDialog> createState() => _MeetingDialogState();
}

class _MeetingDialogState extends State<_MeetingDialog> {
  DateTime? _date;

  Future<void> _pick() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _date ?? now.add(const Duration(days: 3)),
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (day != null && mounted) setState(() => _date = day);
  }

  @override
  Widget build(BuildContext context) {
    final date = _date;
    return AlertDialog(
      title: Text('Pasar a ${widget.target.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('OC ${widget.po} registrada.'),
          const SizedBox(height: 12),
          const Text('Fecha de la reunión (opcional)'),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: _pick,
            icon: const Icon(Icons.event_outlined, size: 18),
            label: Text(
              date == null ? 'Elegir fecha' : NereusFormat.date(date),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _MeetingPlan(date)),
          child: const Text('Pasar de etapa'),
        ),
      ],
    );
  }
}
