import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/quote_summary.dart';

KildeQuote _q(
  String status, {
  double total = 100,
  String? validUntil,
  String number = 'COT-1',
  String? client,
}) => KildeQuote(
  id: number,
  number: number,
  status: status,
  total: total,
  validUntil: validUntil,
  clientName: client,
);

void main() {
  final today = DateTime(2026, 12, 17);

  test('clasifica en curso, aceptadas, rechazadas y vencidas', () {
    expect(
      quoteFilterOf(_q('sent', validUntil: '2027-01-01'), today: today),
      QuoteFilter.open,
    );
    expect(
      quoteFilterOf(_q('sent', validUntil: '2026-11-01'), today: today),
      QuoteFilter.expired,
    );
    expect(quoteFilterOf(_q('draft'), today: today), QuoteFilter.open);
    expect(
      quoteFilterOf(_q('accepted', validUntil: '2026-01-01'), today: today),
      QuoteFilter.accepted,
    );
    expect(quoteFilterOf(_q('rejected'), today: today), QuoteFilter.closed);
  });

  test('los totales separan lo abierto de lo aceptado', () {
    final totals = quoteTotals([
      _q('sent', total: 300, validUntil: '2027-01-01'),
      _q('draft', total: 200),
      _q('accepted', total: 1000),
      _q('sent', total: 50, validUntil: '2026-01-01'),
    ], today: today);
    expect(totals.openAmount, 500);
    expect(totals.acceptedAmount, 1000);
    expect(totals.counts[QuoteFilter.all], 4);
    expect(totals.counts[QuoteFilter.expired], 1);
  });

  test('la búsqueda mira número, cliente y OC sin distinguir mayúsculas', () {
    final quote = _q('sent', number: 'B2-0007', client: 'Viña Los Aromos');
    expect(
      quoteMatches(quote, QuoteFilter.all, 'aromos', today: today),
      isTrue,
    );
    expect(
      quoteMatches(quote, QuoteFilter.all, 'b2-0007', today: today),
      isTrue,
    );
    expect(quoteMatches(quote, QuoteFilter.all, 'nada', today: today), isFalse);
    expect(
      quoteMatches(quote, QuoteFilter.accepted, '', today: today),
      isFalse,
    );
  });
}
