import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/crm/domain/lead_funnel.dart';

void main() {
  group('embudo', () {
    test('parsea los conteos acumulados del API', () {
      final f = LeadFunnel.fromJson(const {
        'prospects_count': 20,
        'contacted_count': 13,
        'with_requirement_count': 12,
        'with_opportunity_count': 7,
        'with_survey_count': 1,
        'quoted_count': 4,
        'won_count': 2,
        'lost_count': 0,
      });
      expect(f.prospects, 20);
      expect(f.contacted, 13);
      expect(f.withSurvey, 1);
      expect(f.won, 2);
      expect(f.lost, 0);
    });

    test('etapas en orden de venta; cotizados no filtra', () {
      final stages = funnelStages(const LeadFunnel(prospects: 3, quoted: 1));
      expect(stages.map((s) => s.label).toList(), [
        'Prospectos',
        'Contactados',
        'Con requerimiento',
        'Con oportunidad',
        'Cotizados',
        'Ganados',
      ]);
      expect(stages[4].filterKey, isNull);
      expect(stages[5].filterKey, 'CONVERTED');
      expect(stages[0].filterKey, 'ALL');
    });

    test('campos faltantes quedan nulos', () {
      final f = LeadFunnel.fromJson(const {});
      expect(f.prospects, isNull);
      expect(funnelStages(f).first.count, isNull);
    });
  });

  group('calendario', () {
    test('parsea un evento del API', () {
      final e = LeadCalendarEvent.fromJson(const {
        'id': 'activity-1',
        'type': 'activity',
        'date': '2026-12-10',
        'datetime': '2026-12-10T10:00:00-03:00',
        'title': 'Enviar ficha técnica',
        'lead_id': 'l-9',
        'lead_name': 'Jorge Fuentes',
        'assigned_to_name': 'Valentina Pérez',
        'done': false,
        'priority': 'HIGH',
        'is_overdue': true,
      });
      expect(e.type, 'activity');
      expect(e.date, DateTime(2026, 12, 10));
      expect(e.datetime, isNotNull);
      expect(e.leadId, 'l-9');
      expect(e.priority, 'HIGH');
      expect(e.isOverdue, isTrue);
    });

    test('tipo y prioridad ausentes usan valores seguros', () {
      final e = LeadCalendarEvent.fromJson(const {'id': 'x'});
      expect(e.type, 'activity');
      expect(e.title, 'Evento');
      expect(e.done, isFalse);
      expect(e.priority, 'NORMAL');
    });
  });

  group('levantamiento en el prospecto', () {
    test('LeadItem toma has_survey, survey_id y survey_status', () {
      final lead = LeadItem.fromJson(const {
        'id': 1,
        'first_name': 'Ana',
        'has_survey': true,
        'survey_id': 42,
        'survey_status': 'ACTIVE',
      });
      expect(lead.hasSurvey, isTrue);
      expect(lead.surveyId, '42');
      expect(lead.surveyStatus, 'ACTIVE');
    });

    test('sin levantamiento los campos quedan vacíos', () {
      final lead = LeadItem.fromJson(const {'id': 1, 'has_survey': false});
      expect(lead.hasSurvey, isFalse);
      expect(lead.surveyId, isNull);
      expect(lead.surveyStatus, isNull);
    });
  });
}
