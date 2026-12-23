part of 'prospectos_screen.dart';

/// Ficha breve del prospecto con todos sus contactos.
class _LeadDetail extends ConsumerStatefulWidget {
  const _LeadDetail({
    required this.lead,
    required this.actions,
    required this.canWrite,
  });

  /// Foto al abrir; la ficha muestra el detalle vivo apenas llega.
  final LeadItem lead;
  final _LeadActions actions;
  final bool canWrite;

  @override
  ConsumerState<_LeadDetail> createState() => _LeadDetailState();
}

class _LeadDetailState extends ConsumerState<_LeadDetail> {
  final _items = <LeadRequirementItem>[];
  var _page = 0;
  var _hasMore = false;
  var _loading = false;

  /// Una recarga deja obsoleta la página que venía en camino.
  var _request = 0;
  Object? _error;

  /// Elegida aquí y aún no confirmada por el detalle.
  String? _priority;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading && !reset) return;
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(crmRepositoryProvider)
          .leadRequirements(widget.lead.id, page: reset ? 1 : _page + 1);
      if (!mounted || request != _request) return;
      setState(() {
        if (reset) {
          _items.clear();
          _page = 0;
        }
        _page++;
        _items.addAll(result.items);
        _hasMore = result.hasMore;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  bool _canWrite(LeadItem lead) =>
      widget.canWrite && caseEditable(lead.canEdit);

  bool _isForeign(LeadItem lead) {
    final user = ref.read(sessionProvider).value?.user;
    return isForeignCase(
      ownerId: lead.assignedToId,
      ownerLabel: lead.ownerLabel ?? lead.assignedToName,
      myUserId: user?.id,
      myName: user?.fullName,
      canEdit: lead.canEdit,
    );
  }

  Future<void> _copySummary(LeadItem lead) async {
    await Clipboard.setData(ClipboardData(text: _requirementSummary(lead)));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Resumen copiado al portapapeles.')),
    );
  }

  Future<void> _sendEmail(LeadItem lead) async {
    final sent = await showSendEmailDialog(
      context,
      leadId: lead.id,
      leadName: lead.name,
      email: lead.email,
    );
    if (!mounted || sent != true) return;
    refreshCrm(ref);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Correo enviado y anotado en el prospecto.'),
      ),
    );
  }

  Future<void> _changePriority(LeadItem lead, String code) async {
    setState(() => _priority = code);
    final saved = await widget.actions.setPriority(lead, code);
    if (!saved && mounted) setState(() => _priority = null);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(crmRevisionProvider, (_, _) => _load(reset: true));
    final lead =
        ref.watch(leadDetailProvider(widget.lead.id)).value ?? widget.lead;
    final open = _canWrite(lead) && !lead.isClosed;
    final priority = _priority ?? lead.priority;
    return DefaultTabController(
      length: 6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Detalle'),
              Tab(text: 'Acciones'),
              Tab(text: 'Historial'),
              Tab(text: 'Rendimiento'),
              Tab(text: 'Notas'),
              Tab(text: 'Archivos'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: [
                    if (_isForeign(lead)) ...[
                      CaseOwnerBanner(
                        ownerLabel: lead.ownerLabel ?? lead.assignedToName,
                        canEdit: _canWrite(lead),
                      ),
                      const SizedBox(height: 12),
                    ],
                    _LeadHeader(lead: lead, canWrite: _canWrite(lead)),
                    const SizedBox(height: 14),
                    const Divider(height: 1),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Text(
                          'Prioridad',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: open
                              ? LeadPrioritySelector(
                                  value: priority,
                                  onChanged: (code) =>
                                      _changePriority(lead, code),
                                )
                              : Align(
                                  alignment: Alignment.centerLeft,
                                  child: LeadPriorityChip(priority: priority),
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const SizedBox(height: 6),
                    _NextStepCard(step: leadNextStep(lead)),
                    const SizedBox(height: 22),
                    _cycleBar(lead, open),
                    const SizedBox(height: 16),
                    if (_openRequirement case final item?) ...[
                      _OpenRequirementCard(
                        item: item,
                        onClose: _canWrite(lead)
                            ? (result) => _closeRequirement(lead, item, result)
                            : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                    Text(
                      'Acciones rápidas',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        // La barra del ciclo ya ofrece "Registrar requerimiento"
                        // cuando es el paso actual: no se repite el botón.
                        if (open &&
                            salesCycle(lead, history: _items).current !=
                                SalesStep.requerimiento)
                          OutlinedButton.icon(
                            onPressed: () => widget.actions.register(lead),
                            icon: const Icon(
                              KildeIcons.addNote,
                              size: 18,
                            ),
                            style: _touchButton,
                            label: const Text('Acción'),
                          ),
                        // La barra ya lo ofrece cuando es el paso actual.
                        if (open &&
                            !lead.hasOpportunity &&
                            salesCycle(lead, history: _items).current !=
                                SalesStep.oportunidad)
                          OutlinedButton.icon(
                            onPressed: () => widget.actions.createDeal(lead),
                            icon: const Icon(
                              KildeIcons.deal,
                              size: 18,
                            ),
                            style: _touchButton,
                            label: const Text('Crear oportunidad'),
                          ),
                        if (open)
                          OutlinedButton.icon(
                            onPressed: () => showScheduleMeetingDialog(
                              context,
                              leadId: lead.id,
                              title: [
                                'Reunión',
                                lead.name,
                                if ((lead.company ?? '').isNotEmpty)
                                  lead.company!,
                              ].join(' · '),
                              email: lead.email,
                            ),
                            icon: const Icon(
                              Icons.video_call_outlined,
                              size: 16,
                            ),
                            style: _touchButton,
                            label: const Text('Agendar reunión'),
                          ),
                        if (_canWrite(lead) && (lead.email ?? '').isNotEmpty)
                          OutlinedButton.icon(
                            onPressed: () => _sendEmail(lead),
                            icon: const Icon(Icons.mail_outline, size: 16),
                            style: _touchButton,
                            label: const Text('Enviar correo'),
                          ),
                        OutlinedButton.icon(
                          onPressed: () => _copySummary(lead),
                          icon: const Icon(
                            KildeIcons.copy,
                            size: 16,
                          ),
                          style: _touchButton,
                          label: const Text('Copiar resumen'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    RoutesCard(
                      leadId: lead.id,
                      canWrite: open,
                      onChanged: () async => refreshCrm(ref),
                    ),
                  ],
                ),
                _LeadRequirements(leadId: lead.id),
                _buildHistory(lead),
                _PerformanceTab(leadId: lead.id),
                LeadNotesTab(leadId: lead.id, canWrite: _canWrite(lead)),
                LeadFilesTab(leadId: lead.id, canWrite: _canWrite(lead)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Requerimiento más reciente que sigue abierto.
  LeadRequirementItem? get _openRequirement => _items
      .where((i) => i.outcome == 'with_requirement' && !i.isClosed)
      .firstOrNull;

  Widget _cycleBar(LeadItem lead, bool open) {
    void go(String path) {
      final router = GoRouter.of(widget.actions.context);
      Navigator.of(context).pop();
      router.go(path);
    }

    return SalesCycleBar(
      lead: lead,
      history: _items,
      onRegister: open ? () => widget.actions.register(lead) : null,
      onCreateDeal: open ? () => widget.actions.createDeal(lead) : null,
      onOpenOpportunity: (id) => go('/pipeline/$id'),
      onOpenClient: (id) => go('/clients/$id'),
    );
  }

  Future<void> _closeRequirement(
    LeadItem lead,
    LeadRequirementItem item, [
    String? initialResult,
  ]) async {
    final result = await showCloseRequirementDialog(
      context,
      leadId: lead.id,
      requirementId: item.id,
      initialResult: initialResult,
    );
    if (result != 'procede' || !mounted) return;
    if (lead.hasOpportunity || lead.isClosed) return;
    final create = await confirmAction(
      context,
      title: 'Acción cerrada',
      message: '¿Quieres crear la oportunidad en el Pipeline?',
      confirmLabel: 'Crear oportunidad',
    );
    if (create && mounted) await widget.actions.createDeal(lead);
  }

  Future<void> _reopenRequirement(LeadItem lead, LeadRequirementItem item) =>
      runLeadRecordAction(
        context,
        ref,
        () => ref
            .read(leadRecordsRepositoryProvider)
            .reopenRequirement(leadId: lead.id, requirementId: item.id),
      );

  Widget _buildHistory(LeadItem lead) {
    return AsyncBody(
      isLoading: _loading && _items.isEmpty,
      hasError: _error != null,
      isEmpty: _items.isEmpty,
      errorMessage: userFacingErrorMessage(_error ?? 'Error'),
      isNetworkError: isNetworkFailure(_error ?? 'Error'),
      emptyMessage: 'Todavía no hay contactos registrados.',
      onRetry: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          for (final item in _items)
            _TimelineEntry(
              key: ValueKey(item.id),
              leadId: lead.id,
              item: item,
              canWrite: _canWrite(lead),
              onClose: () => _closeRequirement(lead, item),
              onReopen: () => _reopenRequirement(lead, item),
            ),
          if (_error != null) ...[
            Text(userFacingErrorMessage(_error!)),
            TextButton(
              onPressed: _load,
              child: const Text('Reintentar'),
            ),
          ] else if (_hasMore)
            TextButton(
              onPressed: _loading ? null : _load,
              child: Text(_loading ? 'Cargando...' : 'Cargar más'),
            ),
        ],
      ),
    );
  }
}

/// Botón con área táctil de 44 px (accesibilidad en móvil).
const _touchButton = ButtonStyle(
  minimumSize: WidgetStatePropertyAll(Size(0, 44)),
);

/// Texto listo para pegar en un correo o en la cotización.
String _requirementSummary(LeadItem lead) {
  final withRequirement = lead.requirementOutcome == 'with_requirement';
  final contact = [
    if ((lead.company ?? '').isNotEmpty) lead.company!,
    if ((lead.phone ?? '').isNotEmpty) lead.phone!,
    if ((lead.email ?? '').isNotEmpty) lead.email!,
  ].join(' · ');
  final due = lead.requirementDueDate;
  final lines = [
    'Prospecto: ${lead.name}',
    if (contact.isNotEmpty) 'Contacto: $contact',
    'Estado: ${leadStatusLabel(lead.status)}',
    if (withRequirement)
      'Acción: ${lead.requirementText ?? '—'}'
    else if (lead.requirementOutcome == 'without_requirement')
      'Sin acción: ${lead.noRequirementReason ?? '—'}',
    if (due != null) 'Fecha comprometida: ${NereusFormat.dateOf(due)}',
    if ((lead.requirementAssignedToName ?? '').isNotEmpty)
      'Atiende: ${lead.requirementAssignedToName}',
  ];
  return lines.join('\n');
}

/// Tarjeta del próximo paso sugerido. Lo urgente se marca en rojo.
class _NextStepCard extends StatelessWidget {
  const _NextStepCard({required this.step});

  final LeadNextStep step;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tone = step.urgent ? NereusTokens.danger : NereusTokens.hydroBlue;
    final accent = NereusTokens.readable(context, tone);
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    return Semantics(
      label: 'Próximo paso: ${step.title}. ${step.body}',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            step.urgent ? Icons.warning_amber_rounded : Icons.flag_outlined,
            size: 18,
            color: accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  step.body,
                  style: TextStyle(fontSize: 13, color: muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Cabecera de la ficha: tarjeta de presentación del prospecto.
class _LeadHeader extends StatelessWidget {
  const _LeadHeader({required this.lead, required this.canWrite});

  final LeadItem lead;
  final bool canWrite;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LeadBusinessCard(
          lead: lead,
          columnTone:
              _columnColors[leadColumnOf(lead)] ?? NereusTokens.hydroBlue,
          planta: lead.links.plantName,
        ),
        const SizedBox(height: 4),
        LeadQuickActions(lead: lead, canWrite: canWrite),
      ],
    );
  }
}
