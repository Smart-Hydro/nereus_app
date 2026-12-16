import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_indicators.dart';

// Miércoles 16 de diciembre de 2026, hora local.
final _now = DateTime(2026, 12, 16, 12);

LeadItem _lead(String id, Map<String, Object?> extra) => LeadItem.fromJson({
  'id': id,
  'status': 'NEW',
  'priority': 'NORMAL',
  ...extra,
});

void main() {
  group('embudo y conversión', () {
    final leads = [
      _lead('a', {
        'status': 'CONVERTED',
        'requirement_outcome': 'with_requirement',
      }),
      _lead('b', {
        'last_contact_at': '2026-12-10T09:00:00',
        'requirement_outcome': 'with_requirement',
      }),
      _lead('c', {
        'last_contact_at': '2026-12-11T09:00:00',
        'requirement_outcome': 'without_requirement',
      }),
      _lead('d', {}),
    ];
    final ind = LeadIndicators(leads, now: _now);

    test('cuenta etapas sobre los prospectos cargados', () {
      final byKey = {for (final s in ind.funnel) s.key: s.count};
      expect(byKey, {
        'all': 4,
        'contacted': 3,
        'requirement': 2,
        'opportunity': 1,
        'won': 1,
      });
    });

    test('conversión = ganados / total del rango', () {
      expect(ind.conversionPct, 25);
      expect(LeadIndicators(const [], now: _now).conversionPct, isNull);
    });

    test('filtro de embudo deja solo los del grupo', () {
      final won = ind.leadsFor(
        const IndicatorFilter(
          dim: IndicatorDim.funnel,
          key: 'won',
          label: 'Ganados',
        ),
      );
      expect(won.map((l) => l.id), ['a']);
    });
  });

  group('barras por dimensión', () {
    final leads = [
      _lead('1', {
        'source': {'id': 's1', 'name': 'Web'},
        'assigned_to_name': 'Ana',
      }),
      _lead('2', {
        'source': {'id': 's1', 'name': 'Web'},
        'requirement_assigned_to_name': 'Luis',
      }),
      _lead('3', {
        'source': {'id': 's2', 'name': 'Feria'},
        'priority': 'URGENT',
      }),
      _lead('4', {'priority': 'LOW'}),
    ];
    final ind = LeadIndicators(leads, now: _now);

    test('origen se ordena por cantidad y agrupa sin origen', () {
      final bars = ind.bars(IndicatorDim.source);
      expect(bars.map((b) => b.label), ['Web', 'Feria', 'Sin origen']);
      expect(bars.first.count, 2);
      expect(bars.first.percent, 50);
    });

    test('responsable usa el del requerimiento antes que el del prospecto', () {
      final labels = {
        for (final b in ind.bars(IndicatorDim.owner)) b.label: b.count,
      };
      expect(labels, {'Ana': 1, 'Luis': 1, 'Sin responsable': 2});
    });

    test('urgencia sigue el orden Urgente, Alta, Normal, Baja', () {
      final bars = ind.bars(IndicatorDim.priority);
      expect(bars.map((b) => b.label), ['Urgente', 'Alta', 'Normal', 'Baja']);
      expect(bars.map((b) => b.count), [1, 0, 2, 1]);
      expect(bars.fold<int>(0, (s, b) => s + b.count), leads.length);
    });

    test('etapa suma el total de prospectos', () {
      final bars = ind.bars(IndicatorDim.stage);
      expect(bars.fold<int>(0, (s, b) => s + b.count), leads.length);
    });

    test('filtro por origen devuelve el grupo', () {
      final web = ind.leadsFor(
        const IndicatorFilter(
          dim: IndicatorDim.source,
          key: 'Web',
          label: 'Web',
        ),
      );
      expect(web.map((l) => l.id), ['1', '2']);
    });
  });

  group('antigüedad de requerimientos abiertos', () {
    final leads = [
      _lead('hoy', {
        'requirement_outcome': 'with_requirement',
        'last_contact_at': '2026-12-15T10:00:00',
      }),
      _lead('tres', {
        'requirement_outcome': 'with_requirement',
        'last_contact_at': '2026-12-09T10:00:00',
      }),
      _lead('diez', {
        'requirement_outcome': 'with_requirement',
        'last_contact_at': '2026-12-02T10:00:00',
      }),
      _lead('veinte', {
        'requirement_outcome': 'with_requirement',
        'created': '2026-11-26T10:00:00',
      }),
      _lead('sinfecha', {'requirement_outcome': 'with_requirement'}),
      _lead('cerrado', {
        'requirement_outcome': 'with_requirement',
        'status': 'LOST',
        'last_contact_at': '2026-12-15T10:00:00',
      }),
      _lead('sinreq', {
        'requirement_outcome': 'without_requirement',
        'last_contact_at': '2026-12-15T10:00:00',
      }),
    ];
    final ind = LeadIndicators(leads, now: _now);

    test('cuenta tramos 0-2, 3-7, 8-14, 15+ y sin fecha', () {
      final bars = {for (final b in ind.ageBars()) b.label: b.count};
      expect(bars, {
        '0-2 días': 1,
        '3-7 días': 1,
        '8-14 días': 1,
        '15+ días': 1,
        'Sin fecha': 1,
      });
    });

    test('excluye cerrados y sin requerimiento', () {
      expect(ind.openRequirements.length, 5);
    });

    test('vencidos solo cuenta requerimientos con fecha pasada', () {
      final overdue = LeadIndicators([
        _lead('v', {
          'requirement_outcome': 'with_requirement',
          'requirement_due_date': '2026-12-10',
        }),
        _lead('f', {
          'requirement_outcome': 'with_requirement',
          'requirement_due_date': '2026-12-30',
        }),
      ], now: _now);
      expect(overdue.overdueCount, 1);
    });

    test('filtro de antigüedad usa el mismo tramo del gráfico', () {
      final tramo = ind.leadsFor(
        const IndicatorFilter(
          dim: IndicatorDim.age,
          key: 'AGE_15',
          label: '15+ días',
        ),
      );
      expect(tramo.map((l) => l.id), ['veinte']);
    });
  });

  group('evolución semanal', () {
    final leads = [
      _lead('nuevo', {
        'created': '2026-12-14T08:00:00',
        'last_contact_at': '2026-12-15T08:00:00',
      }),
      _lead('semana-pasada', {'created': '2026-12-08T08:00:00'}),
      _lead('antiguo', {'created': '2026-09-01T08:00:00'}),
    ];
    final weeks = LeadIndicators(leads, now: _now).weekly(weeks: 8);

    test('devuelve 8 semanas que terminan en la actual, de lunes', () {
      expect(weeks.length, 8);
      expect(weeks.last.start, DateTime(2026, 12, 14));
      expect(weeks.last.start.weekday, DateTime.monday);
    });

    test('cuenta nuevos y contactados por semana', () {
      expect(weeks.last.created, 1);
      expect(weeks.last.contacted, 1);
      expect(weeks[6].created, 1);
      expect(weeks[6].contacted, 0);
    });

    test('ignora datos fuera de la ventana', () {
      final total = weeks.fold<int>(0, (s, w) => s + w.created);
      expect(total, 2);
    });
  });
}
