import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/pipeline_indicators.dart';

OpportunityItem deal({
  String? type,
  String? at,
  double value = 0,
  String? close,
  String stage = 'Cotización',
}) => OpportunityItem(
  id: 'x',
  title: 'T',
  nextActionType: type,
  nextActionAt: at,
  estimatedValue: value,
  expectedCloseDate: close,
  stageName: stage,
);

void main() {
  final now = DateTime(2026, 12, 17, 12);

  test('salud: sin acción, vencida y vigente', () {
    expect(dealHealthOf(deal(), now), DealHealth.noAction);
    expect(
      dealHealthOf(deal(type: 'call', at: '2026-12-10T10:00:00'), now),
      DealHealth.overdue,
    );
    expect(
      dealHealthOf(deal(type: 'call', at: '2026-12-20T10:00:00'), now),
      DealHealth.ok,
    );
  });

  test('cierre atrasado solo en oportunidades abiertas', () {
    expect(dealCloseLate(deal(close: '2026-12-01'), now), isTrue);
    expect(dealCloseLate(deal(close: '2026-12-17'), now), isFalse);
    expect(
      dealCloseLate(deal(close: '2026-12-01', stage: 'Ganada'), now),
      isFalse,
    );
  });

  test('indicadores de etapa suman total, ponderado y alertas', () {
    final stats = stageStatsOf(
      [
        deal(value: 1000),
        deal(value: 3000, type: 'call', at: '2026-12-01T10:00:00'),
        deal(value: 2000, type: 'call', at: '2026-12-30T10:00:00'),
      ],
      50,
      now,
    );
    expect(stats.count, 3);
    expect(stats.total, 6000);
    expect(stats.weighted, 3000);
    expect(stats.noAction, 1);
    expect(stats.overdue, 1);
    expect(stats.attention, 2);
  });

  test('etapas cerradas no cuentan alertas', () {
    final stats = stageStatsOf([deal(value: 500)], 100, now, closed: true);
    expect(stats.attention, 0);
    expect(stats.weighted, 500);
  });

  test('conversión: ganadas sobre cerradas', () {
    expect(winRate(0, 0), isNull);
    expect(winRate(3, 1), 75);
  });
}
