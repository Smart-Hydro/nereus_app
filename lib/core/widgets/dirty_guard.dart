import 'package:flutter/material.dart';

/// Pide confirmar antes de cerrar un formulario con cambios sin guardar.
/// El [builder] recibe `setDirty` para marcar o desmarcar los cambios.
class DirtyGuard extends StatefulWidget {
  const DirtyGuard({super.key, required this.builder});

  final Widget Function(
    BuildContext context,
    ValueChanged<bool> setDirty,
  )
  builder;

  @override
  State<DirtyGuard> createState() => _DirtyGuardState();
}

class _DirtyGuardState extends State<DirtyGuard> {
  var _dirty = false;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await confirmDiscardChanges(context);
        if (discard && context.mounted) Navigator.of(context).pop();
      },
      child: widget.builder(
        context,
        (dirty) {
          if (dirty != _dirty) setState(() => _dirty = dirty);
        },
      ),
    );
  }
}

/// `true` si la persona descarta los cambios.
Future<bool> confirmDiscardChanges(BuildContext context) async {
  final discard = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Cambios sin guardar'),
      content: const Text(
        'Si cierras ahora, se pierden las respuestas que no guardaste.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Seguir editando'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Descartar'),
        ),
      ],
    ),
  );
  return discard ?? false;
}
