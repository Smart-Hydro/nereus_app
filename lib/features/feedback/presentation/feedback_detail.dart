part of 'feedback_center.dart';

class _ReportDetail extends StatefulWidget {
  const _ReportDetail({
    required this.ticket,
    required this.repo,
    required this.manage,
  });
  final FeedbackTicket ticket;
  final ProductFeedbackRepository repo;
  final bool manage;
  @override
  State<_ReportDetail> createState() => _ReportDetailState();
}

class _ReportDetailState extends State<_ReportDetail> {
  late final ticket = widget.ticket;
  late String status = ticket.status;
  late DateTime? eta = ticket.eta;
  late final reply = TextEditingController(text: ticket.response);
  bool busy = false;
  String? error;
  @override
  void dispose() {
    reply.dispose();
    super.dispose();
  }

  Future<void> save() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.repo.update(
        ticket.id,
        status: status,
        response: reply.text.trim(),
        eta: status == 'DONE' ? null : eta,
      );
      if (mounted) Navigator.pop(context, true);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = ApiError.fromAny(e).message;
        });
      }
    }
  }

  Future<void> pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final initial = eta;
    final value = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime(9999, 12, 31),
      initialDate: initial == null || initial.isBefore(today) ? today : initial,
    );
    if (mounted && value != null) setState(() => eta = value);
  }

  Future<void> preview() async {
    final image = widget.repo.image(ticket.id);
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Captura del reporte'),
            leading: const CloseButton(),
          ),
          body: Center(
            child: FutureBuilder<Uint8List>(
              future: image,
              builder: (context, snap) {
                if (snap.hasError) {
                  return const Text('No pudimos cargar la captura.');
                }
                if (!snap.hasData) return const CircularProgressIndicator();
                return InteractiveViewer(
                  maxScale: 8,
                  child: Image.memory(snap.requireData),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.all(14),
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: feedbackKindColor(ticket.kind).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                feedbackKindIcon(ticket.kind),
                size: 20,
                color: NereusTokens.badgeInk(
                  context,
                  feedbackKindColor(ticket.kind),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(ticket.title)),
          ],
        ),
        content: SizedBox(
          width: 560,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _StateTag(status),
                  Text(
                    [
                      feedbackKinds[ticket.kind] ?? ticket.kind,
                      ticket.screen,
                      ticket.author,
                      if (ticket.created != null)
                        NereusFormat.dateOf(ticket.created!),
                    ].where((p) => p.isNotEmpty).join(' · '),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.5,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(ticket.description),
              ),
              if (ticket.hasScreenshot) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: preview,
                  icon: const Icon(Icons.image_outlined),
                  label: const Text('Ver captura'),
                ),
              ],
              const Divider(height: 32),
              if (widget.manage) ...[
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Estado'),
                  items: [
                    for (final e in feedbackStates.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: busy ? null : (s) => setState(() => status = s!),
                ),
                if (status != 'DONE')
                  Wrap(
                    children: [
                      TextButton.icon(
                        onPressed: busy ? null : pickDate,
                        icon: const Icon(Icons.event_outlined),
                        label: Text(
                          eta == null
                              ? 'Asignar fecha estimada'
                              : 'Estimado para el ${NereusFormat.dateOf(eta!)}',
                        ),
                      ),
                      if (eta != null)
                        IconButton(
                          tooltip: 'Quitar fecha',
                          onPressed: busy
                              ? null
                              : () => setState(() => eta = null),
                          icon: const Icon(Icons.close),
                        ),
                    ],
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: reply,
                  enabled: !busy,
                  maxLength: 5000,
                  minLines: 3,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    labelText: 'Respuesta visible para el usuario',
                    alignLabelWithHint: true,
                  ),
                ),
              ] else ...[
                if (status != 'DONE')
                  Row(
                    children: [
                      Icon(
                        Icons.event_outlined,
                        size: 18,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          eta == null
                              ? 'Aún no hay fecha estimada.'
                              : 'Fecha estimada de resolución · ${NereusFormat.dateOf(eta!)}',
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 14),
                Text(
                  'Respuesta del equipo',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: ticket.response.isEmpty
                        ? null
                        : NereusTokens.emerald.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.dividerColor),
                  ),
                  child: SelectableText(
                    ticket.response.isEmpty
                        ? 'Aún no hay una respuesta. Te avisaremos aquí cuando el equipo responda.'
                        : ticket.response,
                  ),
                ),
              ],
              if (error != null)
                Text(error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
          if (widget.manage)
            FilledButton(
              onPressed: busy ? null : save,
              child: const Text('Guardar cambios'),
            ),
        ],
      ),
    );
  }
}
