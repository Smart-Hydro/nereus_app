import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/core/widgets/form_fields.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/domain/nubox_import.dart';
import 'package:nereus_app/features/crm/presentation/kilde_flow.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';
import 'package:nereus_app/features/customers/domain/client_models.dart';

typedef NuboxPdfPicker = Future<NuboxPdf?> Function();

Future<NuboxPdf?> pickNuboxPdf() async {
  final picked = await FilePicker.platform.pickFiles(
    withData: true,
    type: FileType.custom,
    allowedExtensions: const ['pdf'],
  );
  final file = picked?.files.singleOrNull;
  final bytes = file?.bytes;
  if (file == null || bytes == null) return null;
  return NuboxPdf(name: file.name.trim(), bytes: bytes);
}

/// Los tests cambian el selector de archivos por uno sin diálogo nativo.
final nuboxPdfPickerProvider = Provider<NuboxPdfPicker>((ref) => pickNuboxPdf);

/// Subir PDF → vista previa → revisión editable → guardar.
Future<void> startNuboxImport(
  BuildContext context,
  WidgetRef ref, {
  required OpportunityItem deal,
}) async {
  final NuboxPdf? file;
  try {
    file = await ref.read(nuboxPdfPickerProvider)();
  } on Object catch (error) {
    if (context.mounted) showFriendlyError(context, error);
    return;
  }
  if (file == null || !context.mounted) return;
  final problem = nuboxPdfProblem(file);
  if (problem != null) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(problem)));
    return;
  }

  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: false,
    builder: (_) => const _ReadingPdf(),
  ).ignore();
  NuboxPreview? preview;
  Object? failure;
  try {
    preview = await ref.read(crmRepositoryProvider).nuboxPreview(file);
  } on Object catch (error) {
    failure = error;
  } finally {
    navigator.pop();
  }
  if (!context.mounted) return;
  if (preview == null) {
    showFriendlyError(context, failure ?? 'Error');
    return;
  }

  final saved = await showEntitySheet<KildeQuote>(
    context: context,
    title: 'Revisar cotización de Nubox',
    maxWidth: 760,
    child: NuboxImportReview(deal: deal, file: file, preview: preview),
  );
  if (saved == null || !context.mounted) return;
  ref.invalidate(opportunityQuotesProvider(deal.id));
  ref.invalidate(opportunityDetailProvider(deal.id));
  ref.invalidate(kildeQuotesProvider);
  await showDialog<void>(
    context: context,
    builder: (context) => _SavedDialog(quote: saved),
  );
}

class _ReadingPdf extends StatelessWidget {
  const _ReadingPdf();

  @override
  Widget build(BuildContext context) {
    return const Dialog(
      child: Padding(
        padding: EdgeInsets.all(NereusTokens.spaceLg),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: NereusTokens.spaceMd),
            Text('Leyendo el PDF de Nubox…'),
          ],
        ),
      ),
    );
  }
}

class _SavedDialog extends StatelessWidget {
  const _SavedDialog({required this.quote});

  final KildeQuote quote;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cotización guardada'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              quote.number,
              if ((quote.externalNumber ?? '').isNotEmpty)
                'Nubox N° ${quote.externalNumber}',
            ].join(' · '),
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (quote.status.isNotEmpty) quoteStatusLabel(quote.status),
              NereusFormat.clp(quote.total),
            ].join(' · '),
          ),
          if (quote.discountStatus == 'pending') ...[
            const SizedBox(height: 8),
            const Text(
              'Trae descuento: el Líder tiene que aprobarlo antes de aceptar.',
            ),
          ],
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Listo'),
        ),
      ],
    );
  }
}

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
    required this.deal,
    required this.file,
    required this.preview,
    super.key,
  });

  final OpportunityItem deal;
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
      widget.preview.suggestion?.clientId ?? widget.deal.clientId;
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
              opportunityId: widget.deal.id,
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
            InputDecorator(
              decoration: const InputDecoration(labelText: 'Oportunidad'),
              child: Text(widget.deal.title),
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
          onChanged: (value) => setState(() => _clientId = value),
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

class _Section extends StatelessWidget {
  const _Section({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: NereusTokens.spaceSm),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

/// Dos columnas cuando hay espacio, una en el teléfono.
class _Grid extends StatelessWidget {
  const _Grid({required this.children, this.minWidth = 220});

  final List<Widget> children;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final columns = constraints.maxWidth >= minWidth * 2 + gap ? 2 : 1;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

class _MoneyField extends StatefulWidget {
  const _MoneyField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  State<_MoneyField> createState() => _MoneyFieldState();
}

class _MoneyFieldState extends State<_MoneyField> {
  @override
  Widget build(BuildContext context) {
    final value = double.tryParse(nuboxAmount(widget.controller.text));
    return TextField(
      controller: widget.controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: widget.label,
        helperText: value == null ? ' ' : NereusFormat.clp(value),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.color,
    required this.icon,
    required this.title,
    required this.lines,
    super.key,
  });

  final Color color;
  final IconData icon;
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(NereusTokens.radiusSm),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(line),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ClientField extends ConsumerWidget {
  const _ClientField({
    required this.value,
    required this.suggestion,
    required this.deal,
    required this.onChanged,
  });

  final String? value;
  final NuboxClientSuggestion? suggestion;
  final OpportunityItem deal;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clients =
        ref.watch(customerClientsProvider).value ?? const <ClientItem>[];
    final options = <String, String>{
      for (final client in clients) client.id: client.name,
    };
    final hint = suggestion;
    if (hint != null) {
      options.putIfAbsent(
        hint.clientId,
        () => hint.name.isEmpty ? 'Cliente sugerido' : hint.name,
      );
    }
    final dealClient = deal.clientId;
    if (dealClient != null && dealClient.isNotEmpty) {
      options.putIfAbsent(dealClient, () => deal.clientName ?? 'Cliente');
    }
    final selected = options.containsKey(value) ? value : null;
    final helper = hint == null
        ? 'No encontramos el RUT del PDF. Se usa el cliente de la oportunidad.'
        : 'Sugerido por RUT: ${hint.name}'
              '${hint.isProspect ? ' (prospecto)' : ''}.';
    return DropdownButtonFormField<String>(
      key: const Key('nubox-client'),
      isExpanded: true,
      // This Flutter SDK still reads `value` on DropdownButtonFormField.
      // ignore: deprecated_member_use
      value: selected,
      decoration: InputDecoration(labelText: 'Cliente', helperText: helper),
      items: [
        for (final entry in options.entries)
          DropdownMenuItem(value: entry.key, child: Text(entry.value)),
      ],
      onChanged: onChanged,
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({
    required this.index,
    required this.fields,
    required this.onExempt,
    required this.onRemove,
    super.key,
  });

  final int index;
  final _LineFields fields;
  final ValueChanged<bool> onExempt;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    const numbers = TextInputType.numberWithOptions(decimal: true);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
        border: Border.all(color: NereusTokens.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Línea ${index + 1}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              IconButton(
                tooltip: 'Quitar línea',
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: onRemove,
              ),
            ],
          ),
          _Grid(
            minWidth: 150,
            children: [
              TextField(
                controller: fields.title,
                decoration: const InputDecoration(labelText: 'Título'),
              ),
              TextField(
                controller: fields.code,
                decoration: const InputDecoration(labelText: 'Código'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: fields.description,
            minLines: 1,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Descripción'),
          ),
          const SizedBox(height: 12),
          _Grid(
            minWidth: 150,
            children: [
              TextField(
                controller: fields.quantity,
                keyboardType: numbers,
                decoration: const InputDecoration(labelText: 'Cantidad'),
              ),
              TextField(
                controller: fields.unit,
                decoration: const InputDecoration(labelText: 'Unidad'),
              ),
              TextField(
                controller: fields.unitPrice,
                keyboardType: numbers,
                decoration: const InputDecoration(labelText: 'Precio unitario'),
              ),
              TextField(
                controller: fields.total,
                keyboardType: numbers,
                decoration: const InputDecoration(labelText: 'Total línea'),
              ),
              TextField(
                controller: fields.discountAmount,
                keyboardType: numbers,
                decoration: const InputDecoration(labelText: r'Descuento $'),
              ),
              TextField(
                controller: fields.discountPercent,
                keyboardType: numbers,
                decoration: const InputDecoration(labelText: 'Descuento %'),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Exenta de IVA'),
            value: fields.exempt,
            onChanged: onExempt,
          ),
        ],
      ),
    );
  }
}
