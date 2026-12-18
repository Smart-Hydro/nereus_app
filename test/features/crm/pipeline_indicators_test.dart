import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_date_range.dart';
import 'package:nereus_app/features/crm/domain/pipeline_report.dart';
import 'package:nereus_app/features/crm/domain/report_xlsx.dart';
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

  group('colores de etapa', () {
    test('repetidos usan la paleta; ganada verde y perdida roja', () {
      const same = '#0284C7';
      final colors = stageColors(const [
        OpportunityStageItem(id: 'a', name: 'A', order: 1, color: same),
        OpportunityStageItem(id: 'b', name: 'B', order: 2, color: same),
        OpportunityStageItem(id: 'c', name: 'C', order: 3),
        OpportunityStageItem(
          id: 'w',
          name: 'Ganada',
          order: 4,
          isClosed: true,
          isWon: true,
        ),
        OpportunityStageItem(
          id: 'l',
          name: 'Perdida',
          order: 5,
          isClosed: true,
        ),
      ]);
      expect(colors['a']!.toARGB32(), isNot(colors['b']!.toARGB32()));
      expect(colors['b']!.toARGB32(), isNot(colors['c']!.toARGB32()));
      expect(colors['w'], NereusTokens.emerald);
      expect(colors['l'], NereusTokens.danger);
    });
  });

  group('PipelineIndicators', () {
    const stages = [
      OpportunityStageItem(
        id: 's1',
        name: 'Prospección',
        order: 1,
        probability: 10,
      ),
      OpportunityStageItem(
        id: 's2',
        name: 'Cotización',
        order: 2,
        probability: 50,
      ),
      OpportunityStageItem(
        id: 'sw',
        name: 'Ganada',
        order: 3,
        isClosed: true,
        isWon: true,
        probability: 100,
      ),
      OpportunityStageItem(id: 'sl', name: 'Perdida', order: 4, isClosed: true),
    ];
    OpportunityItem d(
      String stage,
      double value, {
      String? owner,
      String? close,
      DateTime? created,
      String? lost,
    }) => OpportunityItem(
      id: '$stage$value',
      title: 'T',
      stageId: stage,
      estimatedValue: value,
      assignedToName: owner,
      expectedCloseDate: close,
      createdAt: created,
      lostReasonName: lost,
    );
    final now = DateTime(2026, 12, 17);
    final ind = PipelineIndicators(
      [
        d('s1', 1000, owner: 'Ana', created: DateTime(2026, 12, 15)),
        d(
          's2',
          2000,
          owner: 'Ana',
          close: '2026-12-30',
          created: DateTime(2026, 9, 1),
        ),
        d('s2', 3000, close: '2027-01-10'),
        d('sw', 5000),
        d('sl', 700, lost: 'Precio'),
        d('sl', 300),
      ],
      stages,
      now: now,
    );

    test('totales y conversión', () {
      expect(ind.open.length, 3);
      expect(ind.openValue, 6000);
      expect(ind.weighted, 1000 * 0.1 + 5000 * 0.5);
      expect(ind.wonValue, 5000);
      expect(ind.lostValue, 1000);
      expect(ind.conversion, closeTo(33.3, 0.1));
      expect(ind.averageTicket, 2000);
    });

    test('embudo, responsables y motivos', () {
      expect(ind.funnel.map((f) => f.count), [1, 2, 1, 2]);
      expect(ind.funnel[1].weighted, 2500);
      expect(ind.byOwner().first.label, 'Ana');
      expect(ind.byOwner().last.label, 'Sin responsable');
      expect(
        ind.lostReasons().map((b) => b.label),
        containsAll(['Precio', 'Sin motivo']),
      );
    });

    test('antigüedad y cierres por mes', () {
      final age = ind.ageBars();
      expect(age[0].count, 1);
      expect(age[3].count, 1);
      final months = ind.closingByMonth();
      expect(months.first.count, 1);
      expect(months[1].count, 1);
    });

    test('rango por creación mantiene las sin fecha', () {
      final range = LeadDateRange(
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
      );
      expect(dealsCreatedIn(ind.items, range).length, 5);
    });
  });

  test('eventos de calendario: acción y cierre de las abiertas', () {
    final events = dealCalendarEvents(
      [
        deal(type: 'CALL', at: '2026-12-10T10:00:00', close: '2026-12-30'),
        deal(close: '2026-12-01', stage: 'Ganada'),
        deal(type: 'CALL', at: '2026-12-30T10:00:00', stage: 'Perdida'),
      ],
      now: now,
    );
    expect(events.map((e) => e.type), ['activity', 'close']);
    expect(events.first.isOverdue, isTrue);
    expect(events.last.isOverdue, isFalse);
    expect(events.first.leadId, 'x');
  });

  test('informe del pipeline: hojas, números y Excel', () {
    final ind = PipelineIndicators(
      [
        deal(value: 1000, type: 'CALL', at: '2026-12-30T10:00:00'),
        deal(value: 500, stage: 'Ganada'),
      ],
      const [
        OpportunityStageItem(
          id: 's1',
          name: 'Cotización',
          order: 1,
          probability: 50,
        ),
      ],
      now: now,
    );
    final report = pipelineReport(
      ind,
      rangeLabel: 'Todas las fechas',
      now: now,
    );
    expect(report.filename, 'indicadores-pipeline-2026-12-17');
    expect(
      report.sheets.map((s) => s.name),
      containsAll(['Resumen', 'Embudo', 'Oportunidades']),
    );
    final summary = report.sheets.first.rows.firstWhere(
      (r) => r.first == 'En juego (CLP)',
    );
    expect(summary.last, isA<int>());
    expect(reportToXlsx(report), isNotEmpty);
  });
}
