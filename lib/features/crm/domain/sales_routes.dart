import 'package:nereus_app/core/json_util.dart';

/// Rutas de venta: paquetes de acciones (del equipo o personales del
/// vendedor) que se programan al aplicarlas a un prospecto u oportunidad.

const routeStepTypes = {
  'CALL': 'Llamada',
  'EMAIL': 'Correo',
  'WHATSAPP': 'WhatsApp',
  'MEETING': 'Reunión con Meet',
  'TASK': 'Tarea',
  'KEEP': 'Nota en Keep',
};

const routeTargets = {
  'LEAD': 'Prospectos',
  'OPPORTUNITY': 'Oportunidades',
};

const routeEmailModes = {
  'REVIEW': 'Revisar y enviar',
  'AUTO': 'Enviar solo',
};

const routeConditions = {
  'ALWAYS': 'Siempre',
  'NO_CONTACT': 'Solo si no hubo contacto desde la inscripción',
  'NO_QUOTE': 'Solo si aún no tiene cotización enviada',
  'NO_SURVEY': 'Solo si aún no tiene levantamiento completo',
};

const routeRunStatuses = {
  'PENDING': 'Programado',
  'TASK': 'Por hacer',
  'DONE': 'Hecho',
  'SENT': 'Enviado',
  'SKIPPED': 'Omitido',
  'CANCELLED': 'Cancelado',
};

const routeEnrollmentStatuses = {
  'ACTIVE': 'En curso',
  'DONE': 'Terminada',
  'STOPPED': 'Detenida',
};

class SalesRouteStep {
  const SalesRouteStep({
    this.id,
    this.dayOffset = 0,
    this.hour = 9,
    this.stepType = 'TASK',
    this.title = '',
    this.subject = '',
    this.body = '',
    this.emailMode = 'REVIEW',
    this.condition = 'ALWAYS',
    this.durationMinutes = 30,
    this.withMeet = true,
  });

  final String? id;
  final int dayOffset;
  final int hour;
  final String stepType;
  final String title;
  final String subject;
  final String body;
  final String emailMode;
  final String condition;
  final int durationMinutes;
  final bool withMeet;

  bool get isEmail => stepType == 'EMAIL';
  bool get isMeeting => stepType == 'MEETING';

  factory SalesRouteStep.fromJson(Map<String, dynamic> json) => SalesRouteStep(
    id: asString(json['id']),
    dayOffset: asInt(json['day_offset']),
    hour: json['hour'] == null ? 9 : asInt(json['hour']),
    stepType: asString(json['step_type'], fallback: 'TASK'),
    title: asString(json['title']),
    subject: asString(json['subject']),
    body: asString(json['body']),
    emailMode: asString(json['email_mode'], fallback: 'REVIEW'),
    condition: asString(json['condition'], fallback: 'ALWAYS'),
    durationMinutes: json['duration_minutes'] == null
        ? 30
        : asInt(json['duration_minutes']),
    withMeet: json['with_meet'] != false,
  );

  Map<String, dynamic> toJson() => {
    'day_offset': dayOffset,
    'hour': hour,
    'step_type': stepType,
    'title': title,
    'subject': isEmail ? subject : '',
    'body': body,
    'email_mode': isEmail ? emailMode : 'REVIEW',
    'condition': condition,
    'duration_minutes': durationMinutes,
    'with_meet': withMeet,
  };

  SalesRouteStep copyWith({
    int? dayOffset,
    int? hour,
    String? stepType,
    String? title,
    String? subject,
    String? body,
    String? emailMode,
    String? condition,
    int? durationMinutes,
    bool? withMeet,
  }) => SalesRouteStep(
    id: id,
    dayOffset: dayOffset ?? this.dayOffset,
    hour: hour ?? this.hour,
    stepType: stepType ?? this.stepType,
    title: title ?? this.title,
    subject: subject ?? this.subject,
    body: body ?? this.body,
    emailMode: emailMode ?? this.emailMode,
    condition: condition ?? this.condition,
    durationMinutes: durationMinutes ?? this.durationMinutes,
    withMeet: withMeet ?? this.withMeet,
  );

  /// «Día 2 · 09:00 · Correo (enviar solo)».
  String get summary {
    final type = routeStepTypes[stepType] ?? stepType;
    final mode = isEmail && emailMode == 'AUTO'
        ? ' (enviar solo)'
        : isMeeting
        ? ' ($durationMinutes min${withMeet ? '' : ', sin Meet'})'
        : '';
    final when = 'Día $dayOffset · ${hour.toString().padLeft(2, '0')}:00';
    return '$when · $type$mode';
  }
}

class SalesRoute {
  const SalesRoute({
    required this.id,
    required this.name,
    this.description = '',
    this.target = 'OPPORTUNITY',
    this.ownerId,
    this.ownerName,
    this.canEdit = true,
    this.triggerStageId,
    this.triggerStageName,
    this.stopOnStageChange = true,
    this.steps = const [],
    this.activeEnrollments = 0,
  });

  final String id;
  final String name;
  final String description;
  final String target;

  /// Nulo: ruta del equipo. Si no, ruta personal de ese vendedor.
  final int? ownerId;
  final String? ownerName;
  final bool canEdit;
  final String? triggerStageId;
  final String? triggerStageName;
  final bool stopOnStageChange;
  final List<SalesRouteStep> steps;
  final int activeEnrollments;

  bool get isTeam => ownerId == null;
  bool get forLeads => target == 'LEAD';

  factory SalesRoute.fromJson(Map<String, dynamic> json) {
    final steps = json['steps'];
    final stage = asString(json['trigger_stage_id']);
    return SalesRoute(
      id: asString(json['id']),
      name: asString(json['name']),
      description: asString(json['description']),
      target: asString(json['target'], fallback: 'OPPORTUNITY'),
      ownerId: json['owner_id'] == null ? null : asInt(json['owner_id']),
      ownerName: json['owner_name'] == null
          ? null
          : asString(json['owner_name']),
      canEdit: json['can_edit'] != false,
      triggerStageId: stage.isEmpty ? null : stage,
      triggerStageName: json['trigger_stage_name'] == null
          ? null
          : asString(json['trigger_stage_name']),
      stopOnStageChange: json['stop_on_stage_change'] != false,
      activeEnrollments: asInt(json['active_enrollments']),
      steps: [
        if (steps is List)
          for (final row in steps)
            if (row is Map)
              SalesRouteStep.fromJson(Map<String, dynamic>.from(row)),
      ],
    );
  }

  static Map<String, dynamic> body({
    required String name,
    String description = '',
    String target = 'OPPORTUNITY',
    bool team = false,
    String? triggerStageId,
    bool stopOnStageChange = true,
    required List<SalesRouteStep> steps,
  }) => {
    'name': name,
    'description': description,
    'target': target,
    'team': team,
    'trigger_stage_id': target == 'LEAD' ? null : triggerStageId,
    'stop_on_stage_change': stopOnStageChange,
    'steps': [for (final step in steps) step.toJson()],
  };
}

class SalesRouteRun {
  const SalesRouteRun({
    required this.id,
    required this.stepType,
    required this.title,
    required this.status,
    this.dayOffset = 0,
    this.emailMode = 'REVIEW',
    this.dueAt,
    this.subject = '',
    this.body = '',
    this.recipient = '',
    this.note = '',
    this.durationMinutes = 30,
    this.withMeet = true,
    this.result = '',
    this.meetUrl = '',
    this.eventUrl = '',
    this.externalUrl = '',
    this.completedAt,
  });

  final String id;
  final String stepType;
  final String title;
  final String status;
  final int dayOffset;
  final String emailMode;
  final DateTime? dueAt;
  final String subject;
  final String body;
  final String recipient;
  final String note;
  final int durationMinutes;
  final bool withMeet;
  final String result;
  final String meetUrl;
  final String eventUrl;
  final String externalUrl;
  final DateTime? completedAt;

  /// Correo listo para que el ejecutivo lo revise y lo envíe.
  bool get awaitingReview => stepType == 'EMAIL' && status == 'TASK';

  /// Le toca: el vendedor la hace (o la omite) con un clic.
  bool get isOpen => status == 'TASK';

  factory SalesRouteRun.fromJson(Map<String, dynamic> json) => SalesRouteRun(
    id: asString(json['id']),
    stepType: asString(json['step_type']),
    title: asString(json['title']),
    status: asString(json['status']),
    dayOffset: asInt(json['day_offset']),
    emailMode: asString(json['email_mode'], fallback: 'REVIEW'),
    dueAt: DateTime.tryParse(asString(json['due_at']))?.toLocal(),
    subject: asString(json['subject']),
    body: asString(json['body']),
    recipient: asString(json['recipient']),
    note: asString(json['note']),
    durationMinutes: json['duration_minutes'] == null
        ? 30
        : asInt(json['duration_minutes']),
    withMeet: json['with_meet'] != false,
    result: asString(json['result']),
    meetUrl: asString(json['meet_url']),
    eventUrl: asString(json['event_url']),
    externalUrl: asString(json['external_url']),
    completedAt: DateTime.tryParse(asString(json['completed_at']))?.toLocal(),
  );
}

/// Con quién se habla en la ruta.
class RouteContact {
  const RouteContact({this.name = '', this.email = '', this.phone = ''});

  final String name;
  final String email;
  final String phone;

  factory RouteContact.fromJson(Object? raw) {
    if (raw is! Map) return const RouteContact();
    return RouteContact(
      name: asString(raw['name']),
      email: asString(raw['email']),
      phone: asString(raw['phone']),
    );
  }
}

/// Acción de ruta por hacer, con a quién va dirigida (Mis pendientes).
class MyRouteRun {
  const MyRouteRun({
    required this.run,
    required this.routeName,
    required this.targetName,
    this.leadId,
    this.opportunityId,
    this.contact = const RouteContact(),
  });

  final SalesRouteRun run;
  final String routeName;
  final String targetName;
  final String? leadId;
  final String? opportunityId;
  final RouteContact contact;

  factory MyRouteRun.fromJson(Map<String, dynamic> json) {
    final lead = asString(json['lead_id']);
    final opportunity = asString(json['opportunity_id']);
    return MyRouteRun(
      run: SalesRouteRun.fromJson(json),
      routeName: asString(json['route_name']),
      targetName: asString(json['target_name']),
      leadId: lead.isEmpty ? null : lead,
      opportunityId: opportunity.isEmpty ? null : opportunity,
      contact: RouteContact.fromJson(json['contact']),
    );
  }
}

/// Reunión creada en Google Calendar.
class MeetingResult {
  const MeetingResult({this.meetUrl = '', this.eventUrl = '', this.start});

  final String meetUrl;
  final String eventUrl;
  final DateTime? start;

  factory MeetingResult.fromJson(Map<String, dynamic> json) => MeetingResult(
    meetUrl: asString(json['meet_url']),
    eventUrl: asString(
      json['html_link'],
      fallback: asString(json['event_url']),
    ),
    start: DateTime.tryParse(
      asString(json['start'], fallback: asString(json['completed_at'])),
    )?.toLocal(),
  );
}

/// Plan de la ruta antes de confirmarla: cuándo toca cada acción.
List<(DateTime, SalesRouteStep)> routePlan(SalesRoute route, DateTime start) {
  return [
    for (final step in route.steps) (_planDate(start, step), step),
  ];
}

DateTime _planDate(DateTime start, SalesRouteStep step) {
  final due = DateTime(
    start.year,
    start.month,
    start.day + step.dayOffset,
    step.hour,
  );
  return due.isBefore(start) ? start : due;
}

class SalesRouteEnrollment {
  const SalesRouteEnrollment({
    required this.id,
    required this.routeName,
    required this.status,
    this.stopReason = '',
    this.startedAt,
    this.runs = const [],
    this.contact = const RouteContact(),
  });

  final String id;
  final String routeName;
  final String status;
  final String stopReason;
  final DateTime? startedAt;
  final List<SalesRouteRun> runs;
  final RouteContact contact;

  bool get isActive => status == 'ACTIVE';

  factory SalesRouteEnrollment.fromJson(Map<String, dynamic> json) {
    final runs = json['runs'];
    return SalesRouteEnrollment(
      id: asString(json['id']),
      routeName: asString(json['route_name']),
      status: asString(json['status']),
      stopReason: asString(json['stop_reason']),
      startedAt: DateTime.tryParse(asString(json['started_at']))?.toLocal(),
      contact: RouteContact.fromJson(json['contact']),
      runs: [
        if (runs is List)
          for (final row in runs)
            if (row is Map)
              SalesRouteRun.fromJson(Map<String, dynamic>.from(row)),
      ],
    );
  }
}

/// Correo de ruta asociado a una tarea (campo `route_email` de la actividad).
class RouteEmailDraft {
  const RouteEmailDraft({
    required this.runId,
    required this.routeName,
    required this.status,
    this.recipient = '',
    this.subject = '',
    this.body = '',
  });

  final String runId;
  final String routeName;
  final String status;
  final String recipient;
  final String subject;
  final String body;

  bool get awaitingReview => status == 'TASK';

  static RouteEmailDraft? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final runId = asString(raw['run_id']);
    if (runId.isEmpty) return null;
    return RouteEmailDraft(
      runId: runId,
      routeName: asString(raw['route_name']),
      status: asString(raw['status']),
      recipient: asString(raw['recipient']),
      subject: asString(raw['subject']),
      body: asString(raw['body']),
    );
  }
}
