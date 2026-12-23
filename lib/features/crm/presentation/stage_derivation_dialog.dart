import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

/// Qué etapas permiten derivar el caso a otra persona.
Future<void> showStageDerivationDialog(
  BuildContext context, {
  required List<OpportunityStageItem> stages,
}) => showDialog<void>(
  context: context,
  builder: (_) => _StageDerivationDialog(stages: stages),
);

class _StageDerivationDialog extends ConsumerStatefulWidget {
  const _StageDerivationDialog({required this.stages});

  final List<OpportunityStageItem> stages;

  @override
  ConsumerState<_StageDerivationDialog> createState() => _State();
}

class _State extends ConsumerState<_StageDerivationDialog> {
  late final Map<String, bool> _allows = {
    for (final s in widget.stages) s.id: s.allowsDerivation,
  };
  String? _busyId;

  Future<void> _toggle(OpportunityStageItem stage, bool value) async {
    setState(() => _busyId = stage.id);
    try {
      await ref
          .read(crmRepositoryProvider)
          .setStageDerivation(stage.id, allows: value);
      ref.invalidate(opportunityStagesProvider);
      if (mounted) setState(() => _allows[stage.id] = value);
    } on Object catch (error) {
      if (mounted) showFriendlyError(context, error);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final open = [
      for (final s in widget.stages)
        if (!s.isClosed) s,
    ];
    return AlertDialog(
      title: const Text('Etapas que permiten derivar'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'En las etapas marcadas aparece «Derivar caso» en la '
                'oportunidad.',
              ),
              for (final stage in open)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(stage.name),
                  value: _allows[stage.id] ?? false,
                  onChanged: _busyId == null
                      ? (value) => _toggle(stage, value)
                      : null,
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}
