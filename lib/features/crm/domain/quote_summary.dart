import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';

/// Filtros de estado de la lista de cotizaciones.
enum QuoteFilter {
  all('Todas'),
  open('En curso'),
  accepted('Aceptadas'),
  closed('Rechazadas'),
  expired('Vencidas');

  const QuoteFilter(this.label);

  final String label;
}

/// Una cotización vigente pero fuera de plazo es "vencida" aunque nadie la
/// haya marcado; aceptadas y rechazadas ya no vencen.
bool quoteExpiredNow(KildeQuote quote, {DateTime? today}) =>
    quote.status != 'accepted' &&
    quote.status != 'rejected' &&
    quoteShowsExpired(
      status: quote.status,
      validUntil: quote.validUntil,
      today: today,
    );

QuoteFilter quoteFilterOf(KildeQuote quote, {DateTime? today}) {
  if (quote.status == 'accepted') return QuoteFilter.accepted;
  if (quote.status == 'rejected') return QuoteFilter.closed;
  if (quoteExpiredNow(quote, today: today)) return QuoteFilter.expired;
  return QuoteFilter.open;
}

bool quoteMatches(
  KildeQuote quote,
  QuoteFilter filter,
  String query, {
  DateTime? today,
}) {
  if (filter != QuoteFilter.all &&
      quoteFilterOf(quote, today: today) != filter) {
    return false;
  }
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return true;
  return [
    quote.number,
    quote.clientName,
    quote.observation,
    quote.externalNumber,
    quote.poNumber,
  ].any((field) => (field ?? '').toLowerCase().contains(needle));
}

class QuoteTotals {
  const QuoteTotals({
    required this.counts,
    required this.openAmount,
    required this.acceptedAmount,
  });

  final Map<QuoteFilter, int> counts;
  final double openAmount;
  final double acceptedAmount;
}

QuoteTotals quoteTotals(Iterable<KildeQuote> quotes, {DateTime? today}) {
  final counts = {for (final f in QuoteFilter.values) f: 0};
  var open = 0.0;
  var accepted = 0.0;
  for (final quote in quotes) {
    final kind = quoteFilterOf(quote, today: today);
    counts[kind] = counts[kind]! + 1;
    counts[QuoteFilter.all] = counts[QuoteFilter.all]! + 1;
    if (kind == QuoteFilter.open) open += quote.total;
    if (kind == QuoteFilter.accepted) accepted += quote.total;
  }
  return QuoteTotals(
    counts: counts,
    openAmount: open,
    acceptedAmount: accepted,
  );
}
