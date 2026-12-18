import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/presentation/levantamiento_create_dialog.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';

/// Plantillas: se arman una vez y se usan en cada visita.
class LevantamientoTemplatesView extends ConsumerWidget {
  const LevantamientoTemplatesView({required this.templates, super.key});

  final List<LevantamientoTemplate> templates;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ink = NereusTokens.text(context);
    final muted = ink.withValues(alpha: 0.72);
    final wide = MediaQuery.sizeOf(context).width >= 1100;
    Widget card(LevantamientoTemplate template) => Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(
        color: NereusTokens.panel(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: NereusTokens.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.fact_check_outlined, size: 20, color: ink),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  template.name,
                  style: TextStyle(
                    color: ink,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Más acciones',
                icon: const Icon(Icons.more_horiz, size: 20),
                onSelected: (value) {
                  if (value == 'edit') {
                    context.go(
                      '/levantamientos/plantilla/${template.id}/editar',
                    );
                  } else {
                    _delete(context, ref, template);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('Editar')),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'Eliminar',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 30, top: 2),
            child: Text(
              '${template.questions.length} pregunta'
              '${template.questions.length == 1 ? '' : 's'}',
              style: TextStyle(color: muted, fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(left: 30),
            child: FilledButton(
              onPressed: () => startLevantamiento(
                context,
                title: template.name,
                questions: template.questions,
              ),
              child: const Text('Usar en terreno'),
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Ármalas una vez y úsalas en cada visita.',
                style: TextStyle(color: muted),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => context.go('/levantamientos/plantilla/nueva'),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Nueva plantilla'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (templates.isEmpty)
          Text('No hay plantillas todavía.', style: TextStyle(color: muted))
        else if (wide)
          LayoutBuilder(
            builder: (context, box) {
              final width = (box.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final t in templates)
                    SizedBox(width: width, child: card(t)),
                ],
              );
            },
          )
        else
          for (final t in templates)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: card(t)),
      ],
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    LevantamientoTemplate template,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Eliminar plantilla',
      message:
          'Se eliminará la plantilla "${template.name}". '
          'Esta acción no se puede deshacer.',
      confirmLabel: 'Eliminar',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await ref
          .read(levantamientoRepositoryProvider)
          .deleteTemplate(template.id);
      ref.invalidate(levantamientoTemplatesProvider);
      if (context.mounted) showFriendlyOk(context, 'Plantilla eliminada.');
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }
}
