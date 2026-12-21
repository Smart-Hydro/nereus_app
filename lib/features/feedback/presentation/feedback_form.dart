part of 'feedback_center.dart';

class _ReportForm extends StatefulWidget {
  const _ReportForm({
    this.initialKind = 'BUG',
    required this.page,
    required this.screen,
    required this.repo,
    this.snapshot,
  });
  final Uint8List? snapshot;
  final String initialKind;
  final GlobalKey page;
  final String screen;
  final ProductFeedbackRepository repo;
  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  final title = TextEditingController();
  final description = TextEditingController();
  late String kind = widget.initialKind;
  Uint8List? shot;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    super.dispose();
  }

  Future<Uint8List?> capture() async =>
      widget.snapshot ?? await captureBoundary(widget.page);

  Future<void> attach({bool file = false, bool edit = false}) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      Uint8List? bytes;
      if (edit) {
        bytes = shot;
      } else if (file) {
        final files = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['png', 'jpg', 'jpeg'],
          withData: true,
        );
        if (files == null) return;
        bytes = files.files.single.bytes;
      } else {
        bytes = await capture();
      }
      if (!mounted) return;
      if (bytes == null || bytes.isEmpty || bytes.length > 15000000) {
        setState(() => error = 'Adjunta una imagen PNG o JPG de hasta 15 MB.');
        return;
      }
      final result = await editCapture(context, bytes);
      if (mounted && result != null) {
        setState(() {
          shot = result.bytes;
          shotNotes = result.notes;
        });
      }
    } on Object {
      if (mounted) {
        setState(
          () => error =
              'No pudimos obtener la captura. Prueba adjuntar una imagen.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  List<String> shotNotes = const [];

  Future<void> submit() async {
    if (title.text.trim().isEmpty || description.text.trim().isEmpty) {
      setState(() => error = 'Escribe un título y una descripción.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.repo.submit(
        title: title.text.trim(),
        description: [
          description.text.trim(),
          if (shot != null && shotNotes.isNotEmpty)
            String.fromCharCodes(
              '\nNotas sobre la captura:\n${shotNotes.join('\n')}'.runes.take(
                1400,
              ),
            ),
        ].join('\n'),
        kind: kind,
        screen: String.fromCharCodes(widget.screen.runes.take(200)),
        screenshot: shot,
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

  static const _kindHints = {
    'BUG': 'Algo no funciona',
    'IDEA': 'Una propuesta',
    'QUESTION': 'Necesito ayuda',
  };

  Widget _kindTiles(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        for (final e in feedbackKinds.entries) ...[
          Expanded(
            child: Builder(
              builder: (context) {
                final base = feedbackKindColor(e.key);
                final ink = NereusTokens.badgeInk(context, base);
                final selected = kind == e.key;
                return Material(
                  color: selected
                      ? base.withValues(alpha: 0.14)
                      : Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: selected ? ink : theme.dividerColor,
                      width: selected ? 1.6 : 1,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => kind = e.key),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 8,
                      ),
                      child: Column(
                        children: [
                          Icon(feedbackKindIcon(e.key), color: ink),
                          const SizedBox(height: 6),
                          Text(
                            e.value,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            _kindHints[e.key] ?? '',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (e.key != feedbackKinds.keys.last) const SizedBox(width: 8),
        ],
      ],
    );
  }

  Widget _captureCard(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.screenshot_monitor_outlined,
                size: 20,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'Captura opcional',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Una imagen ayuda a entender el problema. Los administradores de '
            'tu sucursal verán el reporte y la captura que apruebes: oculta '
            'los datos privados antes de enviar.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          if (shot != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                color: theme.colorScheme.surfaceContainerHighest,
                alignment: Alignment.center,
                child: Image.memory(
                  shot!,
                  height: 160,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              children: [
                TextButton.icon(
                  onPressed: () => attach(edit: true),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Editar captura'),
                ),
                TextButton(
                  onPressed: () => setState(() => shot = null),
                  child: const Text('Quitar captura'),
                ),
              ],
            ),
          ] else
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton.icon(
                  onPressed: attach,
                  icon: const Icon(Icons.screenshot_monitor_outlined, size: 18),
                  label: const Text('Capturar pantalla'),
                ),
                TextButton.icon(
                  onPressed: () => attach(file: true),
                  icon: const Icon(Icons.attach_file, size: 18),
                  label: const Text('Adjuntar imagen'),
                ),
              ],
            ),
        ],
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
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
        contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
        title: const Text('Nuevo reporte'),
        content: SizedBox(
          width: 560,
          child: AbsorbPointer(
            absorbing: busy,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.screen.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Chip(
                      avatar: const Icon(Icons.place_outlined, size: 16),
                      label: Text('Desde: ${widget.screen}'),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                const SizedBox(height: 12),
                _kindTiles(context),
                const SizedBox(height: 18),
                TextField(
                  controller: title,
                  maxLength: 160,
                  decoration: const InputDecoration(
                    labelText: 'Título',
                    hintText: 'Resume el motivo en una frase',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: description,
                  minLines: 4,
                  maxLines: 8,
                  maxLength: 3500,
                  decoration: InputDecoration(
                    labelText: 'Descripción',
                    alignLabelWithHint: true,
                    counterText: '',
                    hintText: switch (kind) {
                      'BUG' => '¿Qué hiciste, qué esperabas y qué ocurrió?',
                      'IDEA' => '¿Qué cambiarías y cómo te ayudaría?',
                      _ => '¿En qué necesitas ayuda?',
                    },
                  ),
                ),
                const SizedBox(height: 18),
                _captureCard(context),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
                if (busy) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(),
                ],
              ],
            ),
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: busy ? null : submit,
            icon: const Icon(Icons.send_outlined, size: 18),
            label: const Text('Enviar reporte'),
          ),
        ],
      ),
    );
  }
}
