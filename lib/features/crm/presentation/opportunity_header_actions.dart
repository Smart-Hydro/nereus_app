part of 'opportunity_screen.dart';

const _deriveBlockedHint =
    'Se habilita con la ficha de levantamiento y una cotización aceptada con orden de compra.';

enum _HeaderMenu { ficha360, consulta, ficha, derivar, derivarCaso, eliminar }

/// Acciones del encabezado de la oportunidad.
///
/// En escritorio quedan visibles las de uso frecuente y el resto en «Más»; en
/// móvil solo Editar y «Más», para que el título conserve su ancho.
List<Widget> _opportunityHeaderActions({
  required bool compact,
  required bool canWrite,
  required bool showDerive,
  required bool showDeriveCase,
  required VoidCallback onDeriveCase,
  required bool canDerive,
  required OpportunityItem? deal,
  required VoidCallback onFicha360,
  required VoidCallback onConsulta,
  required VoidCallback onFicha,
  required VoidCallback onDerive,
  required VoidCallback onEdit,
  required VoidCallback onDelete,
}) {
  if (deal == null) return const [];
  final hasClient = deal.clientId != null;
  final fichaLabel = deal.surveyId == null ? 'Crear ficha' : 'Abrir ficha';

  final inline = <Widget>[
    if (!compact && hasClient)
      OutlinedButton.icon(
        onPressed: onFicha360,
        icon: const Icon(Icons.assignment_ind_outlined, size: 16),
        label: const Text('Ficha 360'),
      ),
    if (!compact && canWrite)
      OutlinedButton.icon(
        onPressed: onFicha,
        icon: const Icon(Icons.fact_check_outlined, size: 16),
        label: Text(fichaLabel),
      ),
    if (!compact && showDerive)
      Tooltip(
        message: canDerive ? 'Derivar a Strøm' : _deriveBlockedHint,
        child: OutlinedButton.icon(
          onPressed: canDerive ? onDerive : null,
          icon: const Icon(Icons.alt_route, size: 16),
          label: const Text('Derivar a Strøm'),
        ),
      ),
    if (!compact && showDeriveCase)
      OutlinedButton.icon(
        onPressed: onDeriveCase,
        icon: const Icon(Icons.swap_horiz, size: 16),
        label: const Text('Derivar caso'),
      ),
    if (canWrite)
      FilledButton.icon(
        onPressed: onEdit,
        icon: const Icon(Icons.edit_outlined, size: 16),
        label: const Text('Editar'),
      ),
  ];

  final menu = <PopupMenuEntry<_HeaderMenu>>[
    if (compact && hasClient)
      const PopupMenuItem(
        value: _HeaderMenu.ficha360,
        child: Text('Ficha 360 del cliente'),
      ),
    if (canWrite)
      const PopupMenuItem(
        value: _HeaderMenu.consulta,
        child: Text('Nueva consulta técnica'),
      ),
    if (compact && canWrite)
      PopupMenuItem(value: _HeaderMenu.ficha, child: Text(fichaLabel)),
    if (compact && showDerive)
      PopupMenuItem(
        value: _HeaderMenu.derivar,
        enabled: canDerive,
        child: Text(
          canDerive ? 'Derivar a Strøm' : 'Derivar a Strøm (no disponible)',
        ),
      ),
    if (compact && showDeriveCase)
      const PopupMenuItem(
        value: _HeaderMenu.derivarCaso,
        child: Text('Derivar caso'),
      ),
    if (canWrite) const PopupMenuDivider(),
    if (canWrite)
      const PopupMenuItem(
        value: _HeaderMenu.eliminar,
        child: Text('Eliminar oportunidad'),
      ),
  ];

  return [
    ...inline,
    if (menu.isNotEmpty)
      PopupMenuButton<_HeaderMenu>(
        tooltip: 'Más acciones',
        icon: const Icon(Icons.more_horiz),
        onSelected: (choice) => switch (choice) {
          _HeaderMenu.ficha360 => onFicha360(),
          _HeaderMenu.consulta => onConsulta(),
          _HeaderMenu.ficha => onFicha(),
          _HeaderMenu.derivar => onDerive(),
          _HeaderMenu.derivarCaso => onDeriveCase(),
          _HeaderMenu.eliminar => onDelete(),
        },
        itemBuilder: (_) => menu,
      ),
  ];
}
