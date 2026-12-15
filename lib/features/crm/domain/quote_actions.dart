/// Máquina de estados de las acciones de una cotización Kilde.
///
/// El API sigue siendo quien rechaza una transición; esto decide qué mostrar:
/// una acción principal según el estado y el resto en el menú «Más».
library;

import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';

enum QuoteAction {
  send('Enviar'),
  confirmReception('Confirmar recepción'),
  accept('Aceptar'),
  object('Objetar'),
  reject('Rechazar'),
  edit('Editar'),
  newVersion('Nueva versión'),
  registerPo('Registrar OC'),
  approveDiscount('Aprobar descuento'),
  rejectDiscount('Rechazar descuento');

  const QuoteAction(this.label);

  final String label;
}

class QuoteActionItem {
  const QuoteActionItem(this.action, {this.reason});

  final QuoteAction action;

  /// Si no es nulo, la acción se ve apagada y explica por qué.
  final String? reason;

  bool get enabled => reason == null;
}

class QuoteActionPlan {
  const QuoteActionPlan({this.primary, this.more = const []});

  final QuoteActionItem? primary;
  final List<QuoteActionItem> more;

  List<QuoteAction> get all => [
    if (primary != null) primary!.action,
    for (final item in more) item.action,
  ];
}

/// Acciones válidas de [quote] para el rol [roleCode].
///
/// [canEdit] indica que la pantalla puede abrir el diálogo de edición o de
/// nueva versión; sin él no se ofrecen `edit` ni `newVersion`.
QuoteActionPlan planQuoteActions(
  KildeQuote quote, {
  required String? roleCode,
  required bool blockingRfiOpen,
  bool canEdit = true,
  DateTime? today,
}) {
  final status = quote.status;
  final pending = quote.discountStatus == 'pending';
  final items = <QuoteActionItem>[];

  if (showDiscountDecision(
    roleCode: roleCode,
    discountStatus: quote.discountStatus,
  )) {
    items
      ..add(const QuoteActionItem(QuoteAction.approveDiscount))
      ..add(const QuoteActionItem(QuoteAction.rejectDiscount));
  }

  if (quote.immutable && status != 'accepted') {
    // Versión anterior reemplazada: solo se consulta.
    return _plan(items);
  }

  final expired = quoteShowsExpired(
    status: status,
    validUntil: quote.validUntil,
    today: today,
  );
  String? sendReason() {
    if (pending) return pendingDiscountLabel;
    if (blockingRfiOpen) return 'Hay una consulta bloqueante abierta.';
    return null;
  }

  switch (status) {
    case 'accepted':
      final hasPo = (quote.poNumber ?? '').isNotEmpty;
      if (canRegisterClientPo(status) && !hasPo) {
        items.add(const QuoteActionItem(QuoteAction.registerPo));
      }
    case 'rejected':
      break;
    case 'objected':
      if (canEdit) items.add(const QuoteActionItem(QuoteAction.edit));
      items.add(QuoteActionItem(QuoteAction.send, reason: sendReason()));
    case 'sent':
      if (expired) {
        if (canEdit) items.add(const QuoteActionItem(QuoteAction.newVersion));
        break;
      }
      if (!quote.receptionConfirmed) {
        items.add(const QuoteActionItem(QuoteAction.confirmReception));
      }
      items
        ..add(
          QuoteActionItem(
            QuoteAction.accept,
            reason: pending || blockingRfiOpen ? sendReason() : null,
          ),
        )
        ..add(const QuoteActionItem(QuoteAction.object))
        ..add(const QuoteActionItem(QuoteAction.reject));
      if (canEdit) items.add(const QuoteActionItem(QuoteAction.newVersion));
    default:
      // Borrador (o estado vacío de una cotización antigua).
      items.add(QuoteActionItem(QuoteAction.send, reason: sendReason()));
      if (canEdit) items.add(const QuoteActionItem(QuoteAction.edit));
  }
  return _plan(items);
}

QuoteActionPlan _plan(List<QuoteActionItem> items) {
  if (items.isEmpty) return const QuoteActionPlan();
  return QuoteActionPlan(primary: items.first, more: items.sublist(1));
}
