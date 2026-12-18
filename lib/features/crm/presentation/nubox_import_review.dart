part of 'nubox_import_dialog.dart';

class _LineFields {
  _LineFields(this.source)
    : title = TextEditingController(text: source.title),
      code = TextEditingController(text: source.code ?? ''),
      description = TextEditingController(text: source.description),
      quantity = TextEditingController(text: source.quantity),
      unit = TextEditingController(text: source.unit),
      unitPrice = TextEditingController(text: source.unitPrice),
      discountAmount = TextEditingController(text: source.discountAmount),
      discountPercent = TextEditingController(text: source.discountPercent),
      total = TextEditingController(text: source.total),
      exempt = source.isExempt;

  final NuboxLine source;
  final TextEditingController title;
  final TextEditingController code;
  final TextEditingController description;
  final TextEditingController quantity;
  final TextEditingController unit;
  final TextEditingController unitPrice;
  final TextEditingController discountAmount;
  final TextEditingController discountPercent;
  final TextEditingController total;
  bool exempt;

  List<TextEditingController> get _all => [
    title,
    code,
    description,
    quantity,
    unit,
    unitPrice,
    discountAmount,
    discountPercent,
    total,
  ];

  void dispose() {
    for (final controller in _all) {
      controller.dispose();
    }
  }

  /// Null si algún número no se puede leer.
  NuboxLine? read() {
    final qty = nuboxAmount(quantity.text);
    final price = nuboxAmount(unitPrice.text);
    final discount = nuboxAmount(
      discountAmount.text.trim().isEmpty ? '0' : discountAmount.text,
    );
    final percent = nuboxAmount(
      discountPercent.text.trim().isEmpty ? '0' : discountPercent.text,
    );
    final lineTotal = nuboxAmount(total.text);
    if ([qty, price, discount, percent].any((value) => value.isEmpty)) {
      return null;
    }
    return source.copyWith(
      title: title.text.trim(),
      code: code.text.trim(),
      description: description.text.trim(),
      quantity: qty,
      unit: unit.text.trim(),
      unitPrice: price,
      discountAmount: discount,
      discountPercent: percent,
      isExempt: exempt,
      total: lineTotal,
    );
  }
}

class NuboxImportReview extends ConsumerStatefulWidget {
  const NuboxImportReview({
    required this.file,
    required this.preview,
    this.deal,
    super.key,
  });

  final OpportunityItem? deal;
  final NuboxPdf file;
  final NuboxPreview preview;

  @override
  ConsumerState<NuboxImportReview> createState() => _NuboxImportReviewState();
}

class _NuboxImportReviewState extends ConsumerState<NuboxImportReview> {
  late final NuboxParsed _parsed = widget.preview.parsed;
  late final _number = TextEditingController(text: _parsed.nuboxNumber);
  late final _issue = TextEditingController(text: _parsed.issueDate);
  late final _until = TextEditingController(text: _parsed.validUntil);
  late final _address = TextEditingController(
    text: [
      _parsed.address,
      _parsed.commune,
    ].where((part) => part.trim().isNotEmpty).join(', '),
  );
  late final _observations = TextEditingController(text: _parsed.observations);
  late final _net = TextEditingController(text: _parsed.netAmount);
  late final _exempt = TextEditingController(text: _parsed.exemptAmount);
  late final _tax = TextEditingController(text: _parsed.taxAmount);
  late final _total = TextEditingController(text: _parsed.totalAmount);
  late final List<_LineFields> _lines = [
    for (final line in _parsed.lines) _LineFields(line),
  ];
  late String? _clientId =
      widget.preview.suggestion?.clientId ?? widget.deal?.clientId;
  late String? _opportunityId = widget.deal?.id;
  var _busy = false;
  String? _error;

  String get _duplicateMessage =>
      'El número de Nubox ${_parsed.nuboxNumber} ya está registrado para '
      'este cliente (cotización ${widget.preview.duplicateOf}). No se puede '
      'guardar de nuevo.';

  bool get _duplicate => widget.preview.duplicateOf != null;

  @override
  void dispose() {
    for (final controller in [
      _number,
      _issue,
      _until,
      _address,
      _observations,
      _net,
      _exempt,
      _tax,
      _total,
    ]) {
      controller.dispose();
    }
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  String? _amount(TextEditingController controller, String label) {
    if (controller.text.trim().isEmpty) return '';
    final value = nuboxAmount(controller.text);
    if (value.isEmpty) {
      _error = 'Revisa el monto de $label.';
      return null;
    }
    return value;
  }

  Future<void> _save() async {
    if (_duplicate) return;
    final number = _number.text.trim();
    final issue = _issue.text.trim();
    final until = _until.text.trim();
    String? problem;
    if (number.isEmpty) {
      problem = 'Indica el número de Nubox.';
    } else if (issue.isNotEmpty && !isIsoDate(issue)) {
      problem = 'La fecha de emisión va como AAAA-MM-DD.';
    } else if (until.isNotEmpty && !isIsoDate(until)) {
      problem = 'La vigencia va como AAAA-MM-DD.';
    } else if ((_clientId ?? '').isEmpty) {
      problem = 'Elige el cliente de la cotización.';
    } else if (_lines.isEmpty) {
      problem = 'La cotización necesita al menos una línea.';
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final lines = <NuboxLine>[];
    for (final (index, fields) in _lines.indexed) {
      final line = fields.read();
      if (line == null) {
        setState(() => _error = 'Revisa los números de la línea ${index + 1}.');
        return;
      }
      if (line.title.isEmpty) {
        setState(() => _error = 'La línea ${index + 1} necesita un título.');
        return;
      }
      lines.add(line);
    }
    _error = null;
    final net = _amount(_net, 'neto');
    final exempt = _amount(_exempt, 'exento');
    final tax = _amount(_tax, 'IVA');
    final total = _amount(_total, 'total');
    if (net == null || exempt == null || tax == null || total == null) {
      setState(() {});
      return;
    }
    setState(() => _busy = true);
    try {
      final quote = await ref
          .read(crmRepositoryProvider)
          .importNubox(
            file: widget.file,
            draft: NuboxImportDraft(
              opportunityId: _opportunityId,
              clientId: _clientId,
              nuboxNumber: number,
              issueDate: issue,
              validUntil: until,
              observations: _observations.text.trim(),
              address: _address.text.trim(),
              lines: lines,
              netAmount: net,
              exemptAmount: exempt,
              taxAmount: tax,
              totalAmount: total,
            ),
          );
      if (mounted) Navigator.pop(context, quote);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = userFacingErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final preview = widget.preview;
    final suggestion = preview.suggestion;
    return FormPad(
      busy: _busy,
      error: _error,
      onSubmit: _duplicate ? null : _save,
      submitLabel: 'Guardar cotización',
      children: [
        Text(
          'Archivo: ${widget.file.name}. Revisa y corrige lo que leímos del '
          'PDF antes de guardar.',
          style: text.bodyMedium,
        ),
        if (_duplicate)
          _Notice(
            key: const Key('nubox-duplicate'),
            color: Theme.of(context).colorScheme.error,
            icon: Icons.block,
            title: 'Esta cotización ya se importó',
            lines: [_duplicateMessage],
          ),
        if (preview.warnings.isNotEmpty)
          _Notice(
            key: const Key('nubox-warnings'),
            color: NereusTokens.readable(context, NereusTokens.amber),
            icon: Icons.warning_amber_rounded,
            title: 'Revisa antes de guardar',
            lines: [for (final warning in preview.warnings) warning.message],
          ),
        const _Section(title: 'Datos de la cotización'),
        _Grid(
          children: [
            TextField(
              controller: _number,
              decoration: const InputDecoration(labelText: 'N° Nubox'),
            ),
            if (widget.deal != null)
              InputDecorator(
                decoration: const InputDecoration(labelText: 'Oportunidad'),
                child: Text(widget.deal!.title),
              ),
            TextField(
              controller: _issue,
              decoration: const InputDecoration(
                labelText: 'Fecha de emisión (AAAA-MM-DD)',
              ),
            ),
            TextField(
              controller: _until,
              decoration: const InputDecoration(
                labelText: 'Vigente hasta (AAAA-MM-DD)',
              ),
            ),
          ],
        ),
        TextField(
          controller: _address,
          decoration: const InputDecoration(labelText: 'Dirección'),
        ),
        TextField(
          controller: _observations,
          minLines: 1,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Observaciones'),
        ),
        const _Section(title: 'Cliente'),
        Text(
          [
            'En el PDF: ${_parsed.clientName.isEmpty ? 'sin nombre' : _parsed.clientName}',
            if (_parsed.clientRut.isNotEmpty) 'RUT ${_parsed.clientRut}',
          ].join(' · '),
          style: text.bodySmall,
        ),
        _ClientField(
          value: _clientId,
          suggestion: suggestion,
          deal: widget.deal,
          onChanged: (value) => setState(() {
            _clientId = value;
            if (widget.deal == null) _opportunityId = null;
          }),
        ),
        if (widget.deal == null)
          _OpportunityField(
            clientId: _clientId,
            value: _opportunityId,
            onChanged: (value) => setState(() => _opportunityId = value),
          ),
        _Section(title: 'Líneas (${_lines.length})'),
        if (_lines.isEmpty)
          const Text('El PDF no trajo líneas.')
        else
          for (final (index, line) in _lines.indexed)
            _LineCard(
              key: ObjectKey(line),
              index: index,
              fields: line,
              onExempt: (value) => setState(() => line.exempt = value),
              onRemove: () => setState(() {
                _lines.remove(line);
                line.dispose();
              }),
            ),
        const _Section(title: 'Totales'),
        _Grid(
          children: [
            _MoneyField(controller: _net, label: 'Neto'),
            _MoneyField(controller: _exempt, label: 'Exento'),
            _MoneyField(controller: _tax, label: 'IVA (${_parsed.taxRate}%)'),
            _MoneyField(controller: _total, label: 'Total'),
          ],
        ),
        Text(
          'Los montos quedan tal como vienen del PDF. Un total vacío se '
          'calcula desde las líneas.',
          style: text.bodySmall,
        ),
      ],
    );
  }
}
