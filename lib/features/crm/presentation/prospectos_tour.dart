part of 'prospectos_screen.dart';

/// Elementos de Prospectos que el recorrido ilumina.
class _ProspectosTourKeys {
  final newLead = GlobalKey(debugLabel: 'tour-nuevo');
  final import = GlobalKey(debugLabel: 'tour-importar');
  final routes = GlobalKey(debugLabel: 'tour-rutas');
  final tabs = GlobalKey(debugLabel: 'tour-pestanas');
  final files = GlobalKey(debugLabel: 'tour-archivos');
  final search = GlobalKey(debugLabel: 'tour-buscar');
  final filters = GlobalKey(debugLabel: 'tour-filtros');
  final dates = GlobalKey(debugLabel: 'tour-fechas');
  final export = GlobalKey(debugLabel: 'tour-exportar');
  final body = GlobalKey(debugLabel: 'tour-contenido');
  final firstCard = GlobalKey(debugLabel: 'tour-tarjeta');
  final columns = {
    for (final column in LeadColumn.values)
      column: GlobalKey(debugLabel: 'tour-columna-${column.name}'),
  };
}

const _columnTour = {
  LeadColumn.notContacted: (
    'Todavía nadie habló con esta persona. Es tu lista de llamadas '
        'pendientes: muévelo a otra columna cuando registres el primer '
        'contacto.',
    'Si aparece «Sin gestiones desde…», lleva días esperando.',
  ),
  LeadColumn.withoutRequirement: (
    'Hubo contacto, pero por ahora no hay una necesidad concreta. '
        'Conviene volver a llamar más adelante: la tarjeta muestra la fecha '
        'del último contacto y el motivo.',
    'Desde el menú ··· puedes registrar una nueva acción cuando cambie.',
  ),
  LeadColumn.converted: (
    'Ya tiene una oportunidad abierta en el Pipeline o ya es cliente. '
        'Desde aquí el trabajo sigue en Pipeline → Levantamiento → '
        'Cotización.',
    'Al aceptar la cotización, el prospecto queda como contacto de su '
        'empresa, con su cargo.',
  ),
  LeadColumn.withRequirement: (
    'La última acción confirmó una necesidad y está abierta: hay algo que '
        'hacer (visita, propuesta, llamada de vuelta) con fecha y '
        'responsable.',
    'Cuando la termines, ciérrala desde la ficha; si procede, crea la '
        'oportunidad.',
  ),
  LeadColumn.closedRequirement: (
    'Las acciones se cerraron y se espera la respuesta del cliente. Es la '
        'columna para hacer seguimiento.',
    'Si el cliente responde con interés, crea la oportunidad; si no, '
        'archívalo con un motivo.',
  ),
  LeadColumn.lost: (
    'Prospectos cerrados sin avanzar, siempre con un motivo. No se borran: '
        'quedan para reportes y para retomarlos si cambia algo.',
    'El filtro de estado «Todos» los vuelve a mostrar en la lista.',
  ),
};

/// Recorrido completo de Prospectos: qué es cada parte y cómo se usa.
List<TourStop> _prospectosTour({
  required _ProspectosTourKeys keys,
  required bool canWrite,
  required Future<void> Function(_ProspectosView view) show,
}) {
  Future<void> go(_ProspectosView view) async {
    await show(view);
    // La vista entra con una animación corta.
    await Future<void>.delayed(const Duration(milliseconds: 350));
  }

  return [
    TourStop(
      icon: Icons.waving_hand_outlined,
      title: 'Bienvenido a Prospectos',
      body:
          'Aquí vive cada contacto comercial antes de ser cliente: quién es, '
          'de qué empresa, qué se habló y qué toca hacer ahora. Este '
          'recorrido te muestra cada parte de la pantalla y cómo se usa.',
      bullets: const [
        'El orden de trabajo es: Prospecto → Acción → Oportunidad → Cotización → Aceptada → Cliente.',
        'Puedes repetir el recorrido cuando quieras con el botón «?».',
      ],
      onEnter: () => go(_ProspectosView.kanban),
    ),
    if (canWrite) ...[
      TourStop(
        target: keys.newLead,
        icon: Icons.person_add_alt_1_outlined,
        title: 'Nuevo prospecto',
        body:
            'Crea un contacto nuevo: nombre, empresa, cargo, correo, '
            'teléfono, región, origen y responsable.',
        bullets: const [
          'Si la empresa ya existe, asóciala: así no se duplican empresas.',
          'El origen (referido, web, feria…) alimenta los indicadores.',
        ],
      ),
      TourStop(
        target: keys.import,
        icon: Icons.upload_file_rounded,
        title: 'Importar desde Excel',
        body:
            'Carga muchos prospectos de una vez: descarga la plantilla, llénala '
            'con una fila por prospecto y súbela. Si alguna fila tiene '
            'problemas, se te muestra para que la revises.',
      ),
      TourStop(
        target: keys.routes,
        icon: Icons.route_outlined,
        title: 'Tus rutas de prospección',
        body:
            'Arma tu propia secuencia de acciones (reunión con Meet, WhatsApp, '
            'correo, llamada, nota en Keep) una sola vez y aplícala a cada '
            'prospecto desde su ficha.',
        bullets: [
          'Antes de aplicarla ves el plan con las fechas y lo confirmas.',
          'Cada acción aparece cuando toca, aquí y en Mis pendientes: la haces con un clic.',
          'La reunión queda en tu Google Calendar con link de Meet e invitación al contacto.',
        ],
      ),
    ],
    TourStop(
      target: keys.tabs,
      icon: Icons.view_week_outlined,
      title: 'Seis formas de ver lo mismo',
      body:
          'Kanban, Lista, Indicadores, Calendario, Mapa y Agenda muestran '
          'los mismos prospectos desde distintos ángulos. La vista queda en '
          'la dirección de la página, así que puedes compartir el enlace.',
    ),
    TourStop(
      target: keys.files,
      icon: Icons.folder_open_outlined,
      title: 'Buscar archivos',
      body:
          'Encuentra cualquier archivo subido a un prospecto (fotos, PDF, '
          'planillas) por su nombre y abre el prospecto al que pertenece.',
    ),
    TourStop(
      target: keys.search,
      icon: Icons.search,
      title: 'Buscar',
      body:
          'Filtra al instante por nombre, empresa, correo o cargo. Sirve en '
          'Kanban, Lista y Agenda.',
    ),
    TourStop(
      target: keys.filters,
      icon: Icons.filter_list,
      title: 'Filtros',
      body:
          'Acota por estado, prioridad, vencidos o sin contacto reciente. Los '
          'filtros activos aparecen como chips debajo: tócalos para '
          'quitarlos.',
      bullets: const [
        'Por defecto ves los que siguen en gestión; puedes incluir los cerrados.',
      ],
    ),
    TourStop(
      target: keys.dates,
      icon: Icons.date_range_outlined,
      title: 'Rango de fechas',
      body:
          'Filtra por la fecha de creación del prospecto: hoy, 7 días, 30 '
          'días o un rango propio. «Limpiar» vuelve a todas las fechas.',
    ),
    TourStop(
      target: keys.body,
      icon: Icons.view_kanban_outlined,
      title: 'El tablero Kanban',
      body:
          'Cada columna es una etapa del contacto, y la columna la decide el '
          'sistema según lo que se registró. En pantallas anchas puedes '
          'arrastrar una tarjeta a otra columna para registrar el cambio.',
      bullets: const [
        'En pantallas anchas, arrastra el título para mover la columna. El orden se guarda en este navegador.',
        'También puedes usar «Ordenar columnas» para moverlas o restablecer el orden.',
        'Bajo cada título verás alertas: vencidos y sin contacto reciente.',
      ],
      onEnter: () => go(_ProspectosView.kanban),
    ),
    for (final column in LeadColumn.values)
      TourStop(
        target: keys.columns[column],
        title: 'Columna «${column.label}»',
        body: _columnTour[column]!.$1,
        bullets: [_columnTour[column]!.$2],
      ),
    TourStop(
      target: keys.firstCard,
      icon: Icons.badge_outlined,
      title: 'La tarjeta del prospecto',
      body:
          'Muestra el nombre, la empresa, la fecha y el tipo de la última '
          'acción, el motivo, el responsable y cuántos días lleva sin '
          'contacto.',
      bullets: const [
        'Tócala para abrir la ficha completa.',
        'El menú ··· tiene los atajos: registrar acción, contacto sin acción, marcar contactado, convertir en cliente, editar y ver ficha.',
      ],
    ),
    const TourStop(
      icon: Icons.assignment_ind_outlined,
      title: 'La ficha del prospecto',
      body: 'Al abrir una tarjeta ves seis pestañas:',
      bullets: [
        'Detalle: prioridad, el próximo paso sugerido y la barra del ciclo de venta, con el botón del paso que toca.',
        'Acciones: cada contacto registrado, con su resultado, fecha y responsable. Ahí se cierran las acciones abiertas.',
        'Historial: todo lo que pasó, en orden.',
        'Rendimiento: el esfuerzo invertido (contactos, días, canal).',
        'Notas y Archivos: lo que el equipo debe saber, y fotos o documentos.',
      ],
    ),
    const TourStop(
      icon: Icons.bolt_outlined,
      title: 'Acciones desde la ficha',
      body: 'Los botones de la ficha mueven el prospecto por el ciclo:',
      bullets: [
        'Acción: registra una llamada, correo, visita o WhatsApp, con su resultado («con requerimiento» abre una acción con fecha).',
        'Crear oportunidad: lo pasa al Pipeline con valor y fecha estimada.',
        'Enviar correo: sale desde tu Gmail y queda anotado.',
        'Copiar resumen: el estado del prospecto en texto, listo para pegar.',
      ],
    ),
    const TourStop(
      icon: Icons.route_outlined,
      title: 'Cuándo pasa a ser cliente',
      body:
          'Un prospecto se vuelve cliente cuando acepta una cotización. En ese '
          'momento se crea o se reutiliza su empresa y la persona queda como '
          'contacto de esa empresa, con su cargo. La empresa queda validada '
          'cuando se sube la orden de compra.',
    ),
    TourStop(
      target: keys.body,
      icon: Icons.list_alt,
      title: 'Lista',
      body:
          'La misma información en tabla, cómoda para revisar muchos '
          'prospectos, ordenar y actuar fila por fila con el menú ···.',
      onEnter: () => go(_ProspectosView.list),
    ),
    TourStop(
      target: keys.export,
      icon: Icons.download_outlined,
      title: 'Exportar',
      body:
          'Descarga en PDF o Excel lo que estás viendo, con los filtros y '
          'fechas aplicados. Está en Lista, Indicadores y Agenda.',
    ),
    TourStop(
      target: keys.body,
      icon: Icons.insights_outlined,
      title: 'Indicadores',
      body:
          'El embudo y la evolución del período: cuántos se crearon, se '
          'contactaron, generaron acción, pasaron a oportunidad y se ganaron, '
          'además de la conversión y el desglose por origen y por urgencia. '
          '«Ver detalle» muestra los prospectos detrás de cada número.',
      onEnter: () => go(_ProspectosView.indicators),
    ),
    TourStop(
      target: keys.body,
      icon: Icons.calendar_month_outlined,
      title: 'Calendario',
      body:
          'Las acciones y seguimientos por mes o por semana. Sirve para '
          'planificar la semana y ver qué quedó atrasado.',
      onEnter: () => go(_ProspectosView.calendar),
    ),
    TourStop(
      target: keys.body,
      icon: Icons.map_outlined,
      title: 'Mapa',
      body:
          'Los prospectos por región y comuna. Ayuda a armar rutas de visita '
          'y a ver dónde se concentra la demanda.',
      onEnter: () => go(_ProspectosView.map),
    ),
    TourStop(
      target: keys.body,
      icon: Icons.contacts_outlined,
      title: 'Agenda',
      body:
          'El directorio de contactos: nombre, cargo, empresa, correo y '
          'teléfono a mano para llamar o escribir.',
      onEnter: () => go(_ProspectosView.directory),
    ),
    TourStop(
      icon: Icons.flag_outlined,
      title: '¡Listo!',
      body:
          'Ya conoces Prospectos. El trabajo sigue en Pipeline (oportunidades), '
          'Levantamientos (visita técnica) y Cotizaciones.',
      bullets: const [
        'Rutina sugerida: revisa cada mañana «No contactado» y «Acción activa», y registra cada contacto el mismo día.',
      ],
      onEnter: () => go(_ProspectosView.kanban),
    ),
  ];
}
