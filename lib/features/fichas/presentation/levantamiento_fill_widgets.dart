part of 'levantamiento_fill_screen.dart';

class _SurveyCompany extends StatelessWidget {
  const _SurveyCompany({required this.survey});

  final Levantamiento survey;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: const InputDecoration(labelText: 'Empresa y planta'),
      child: Text(
        [
          survey.clientName ?? 'Empresa',
          if (survey.plantName case final plant?) plant,
        ].join(' · '),
      ),
    );
  }
}

class _ReadOnlyBanner extends StatelessWidget {
  const _ReadOnlyBanner({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(
              Icons.lock_outline,
              size: 16,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Este levantamiento está ${levantamientoEstado(status).toLowerCase()} y no se puede editar.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ícono de la sección según su título.
IconData _sectionIcon(String title) {
  final t = title.toLowerCase();
  if (t.contains('cliente') || t.contains('empresa')) {
    return LucideIcons.building2;
  }
  if (t.contains('dga') || t.contains('res ') || t.contains('derecho')) {
    return LucideIcons.fileText;
  }
  if (t.contains('captación') ||
      t.contains('captacion') ||
      t.contains('pozo')) {
    return LucideIcons.droplets;
  }
  if (t.contains('instalaci')) return LucideIcons.wrench;
  if (t.contains('tenencia') || t.contains('predio')) {
    return LucideIcons.landmark;
  }
  if (t.contains('contacto')) return LucideIcons.contact;
  if (t.contains('informaci') || t.contains('levantamiento')) {
    return LucideIcons.clipboardList;
  }
  return LucideIcons.layoutList;
}

/// Un color por sección, para reconocerlas de un vistazo.
Color _sectionColor(int index) => const [
  NereusTokens.hydroBlue,
  NereusTokens.lagoon,
  NereusTokens.amber,
  NereusTokens.emerald,
  Color(0xFF7C3AED),
  Color(0xFFDB2777),
][index % 6];

IconData _questionIcon(LevantamientoQuestionType type) => switch (type) {
  LevantamientoQuestionType.email => LucideIcons.mail,
  LevantamientoQuestionType.phone => LucideIcons.phone,
  LevantamientoQuestionType.url => LucideIcons.link,
  LevantamientoQuestionType.date => LucideIcons.calendar,
  LevantamientoQuestionType.datetime => LucideIcons.calendarClock,
  LevantamientoQuestionType.number ||
  LevantamientoQuestionType.integer ||
  LevantamientoQuestionType.decimal => LucideIcons.hash,
  LevantamientoQuestionType.file => LucideIcons.paperclip,
  LevantamientoQuestionType.image => LucideIcons.image,
  LevantamientoQuestionType.location => LucideIcons.mapPin,
  _ => LucideIcons.textCursorInput,
};

/// Cabecera del cuaderno: avance general, contacto en terreno y (si aplica)
/// la empresa.
class _SurveyHero extends StatelessWidget {
  const _SurveyHero({
    required this.filled,
    required this.total,
    required this.requiredOnly,
    required this.contact,
    required this.enabled,
    required this.onContact,
    this.company,
  });

  final int filled;
  final int total;
  final bool requiredOnly;
  final TextEditingController contact;
  final bool enabled;
  final VoidCallback onContact;
  final Widget? company;

  @override
  Widget build(BuildContext context) {
    final tone = NereusTokens.readable(context, NereusTokens.hydroBlue);
    final fraction = total == 0 ? 1.0 : (filled / total).clamp(0.0, 1.0);
    final muted = NereusTokens.text(context).withValues(alpha: 0.7);
    final pct = (fraction * 100).round();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            tone.withValues(alpha: 0.12),
            NereusTokens.lagoon.withValues(alpha: 0.06),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tone.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: fraction,
                        strokeWidth: 6,
                        strokeCap: StrokeCap.round,
                        color: fraction >= 1 ? NereusTokens.emerald : tone,
                        backgroundColor: tone.withValues(alpha: 0.14),
                      ),
                    ),
                    Text(
                      '$pct%',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: tone,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fraction >= 1
                          ? 'Listo para guardar'
                          : 'Llenando el levantamiento',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$filled de $total ${requiredOnly ? 'obligatorias' : 'preguntas'}'
                      ' · se guarda al final',
                      style: TextStyle(color: muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (company != null) ...[company!, const SizedBox(height: 12)],
          TextField(
            controller: contact,
            enabled: enabled,
            onChanged: (_) => onContact(),
            maxLength: 200,
            decoration: const InputDecoration(
              labelText: 'Contacto en terreno (opcional)',
              counterText: '',
              prefixIcon: Icon(LucideIcons.userRound, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

/// Una hoja del cuaderno: cabecera con número, ícono y avance, y sus preguntas.
class _SheetCard extends StatelessWidget {
  const _SheetCard({
    required this.index,
    required this.title,
    required this.filled,
    required this.total,
    required this.child,
  });

  final int index;
  final String title;
  final int filled;
  final int total;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final accent = _sectionColor(index);
    final tone = NereusTokens.readable(context, accent);
    final done = total > 0 && filled >= total;
    final fraction = total == 0 ? 0.0 : (filled / total).clamp(0.0, 1.0);
    return Container(
      decoration: BoxDecoration(
        color: NereusTokens.panel(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: NereusTokens.hairline(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            color: accent.withValues(alpha: 0.10),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(_sectionIcon(title), size: 18, color: tone),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: fraction,
                          minHeight: 4,
                          color: done ? NereusTokens.emerald : accent,
                          backgroundColor: accent.withValues(alpha: 0.16),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (done)
                  const Icon(
                    LucideIcons.circleCheck,
                    size: 20,
                    color: NereusTokens.emerald,
                  )
                else
                  Text(
                    '$filled/$total',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: tone,
                    ),
                  ),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.all(16), child: child),
        ],
      ),
    );
  }
}

/// Índice lateral (escritorio): secciones con su ícono, avance y la actual
/// resaltada.
class _SectionRail extends StatelessWidget {
  const _SectionRail({
    required this.titles,
    required this.counts,
    required this.current,
    required this.onTap,
  });

  final List<String> titles;
  final List<(int, int)> counts;
  final int current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final muted = NereusTokens.text(context).withValues(alpha: 0.65);
    return SizedBox(
      width: 232,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          NereusTokens.spaceMd,
          4,
          0,
          NereusTokens.spaceLg,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 8),
            child: Text(
              'SECCIONES',
              style: TextStyle(
                fontSize: 10.5,
                letterSpacing: 0.9,
                fontWeight: FontWeight.w700,
                color: muted,
              ),
            ),
          ),
          for (var i = 0; i < titles.length; i++)
            Builder(
              builder: (context) {
                final accent = _sectionColor(i);
                final tone = NereusTokens.readable(context, accent);
                final done = counts[i].$2 > 0 && counts[i].$1 >= counts[i].$2;
                final selected = i == current;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Material(
                    color: selected
                        ? accent.withValues(alpha: 0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => onTap(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                done
                                    ? LucideIcons.check
                                    : _sectionIcon(titles[i]),
                                size: 15,
                                color: done ? NereusTokens.emerald : tone,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                titles[i],
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              '${counts[i].$1}/${counts[i].$2}',
                              style: TextStyle(fontSize: 11.5, color: muted),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// Navegación por secciones en pantallas angostas: salta a una y marca las que
/// ya están listas.
class _SectionNav extends StatelessWidget {
  const _SectionNav({
    required this.titles,
    required this.done,
    required this.onTap,
  });

  final List<String> titles;
  final List<bool> done;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 8,
        children: [
          for (var i = 0; i < titles.length; i++)
            ActionChip(
              avatar: Icon(
                done[i] ? LucideIcons.circleCheck : _sectionIcon(titles[i]),
                size: 16,
                color: done[i]
                    ? NereusTokens.emerald
                    : NereusTokens.readable(context, _sectionColor(i)),
              ),
              label: Text(titles[i]),
              onPressed: () => onTap(i),
            ),
        ],
      ),
    );
  }
}

/// Barra fija abajo: avance y guardar, siempre a la vista.
class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.filled,
    required this.total,
    required this.requiredOnly,
    required this.busy,
    required this.enabled,
    required this.onSave,
  });

  final int filled;
  final int total;
  final bool requiredOnly;
  final bool busy;
  final bool enabled;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fraction = total == 0 ? 1.0 : (filled / total).clamp(0.0, 1.0);
    final missing = total - filled;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: NereusTokens.panel(context),
        border: Border(top: BorderSide(color: NereusTokens.hairline(context))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  missing <= 0
                      ? 'Todo listo'
                      : '$filled de $total ${requiredOnly ? 'obligatorias' : 'preguntas'}',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(NereusTokens.radiusPill),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 6,
                    backgroundColor: scheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      fraction >= 1 ? NereusTokens.emerald : scheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          FilledButton.icon(
            onPressed: busy || !enabled ? null : onSave,
            icon: busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(LucideIcons.save, size: 18),
            label: const Text('Guardar en la ficha'),
          ),
        ],
      ),
    );
  }
}

class _QuestionField extends StatefulWidget {
  const _QuestionField({
    super.key,
    required this.question,
    required this.onChanged,
    this.enabled = true,
    this.error,
    this.answered = false,
    this.initial,
    this.surveyId,
    this.clientId,
  });

  /// Respuesta ya guardada: se muestra para poder revisarla y corregirla.
  final Object? initial;
  final String? surveyId;
  final String? clientId;

  /// Ya tiene respuesta: se marca con un visto en el campo.
  final bool answered;
  final LevantamientoQuestion question;
  final ValueChanged<Object?> onChanged;
  final bool enabled;
  final String? error;

  @override
  State<_QuestionField> createState() => _QuestionFieldState();
}

class _QuestionFieldState extends State<_QuestionField> {
  bool _flag = false;
  String? _select;
  final _selected = <String>{};
  DateTime? _date;
  TimeOfDay? _time;
  late final TextEditingController _dateText;
  late final TextEditingController _text;
  final _dateFormat = DateFormat('dd-MM-yyyy');
  final _dateTimeFormat = DateFormat('dd-MM-yyyy HH:mm');

  LevantamientoQuestion get question => widget.question;

  String get _label =>
      question.required ? '${question.label} *' : question.label;

  @override
  void initState() {
    super.initState();
    _dateText = TextEditingController();
    _text = TextEditingController();
    final initial = widget.initial;
    if (initial == null) return;
    switch (question.type) {
      case LevantamientoQuestionType.boolean:
        _flag = initial == true;
      case LevantamientoQuestionType.select:
        _select = question.options.contains('$initial') ? '$initial' : null;
      case LevantamientoQuestionType.multiselect:
        if (initial is List) _selected.addAll(initial.map((e) => '$e'));
      case LevantamientoQuestionType.date:
      case LevantamientoQuestionType.datetime:
        _dateText.text = '$initial';
      case LevantamientoQuestionType.text:
      case LevantamientoQuestionType.number:
      case LevantamientoQuestionType.integer:
      case LevantamientoQuestionType.decimal:
      case LevantamientoQuestionType.url:
      case LevantamientoQuestionType.email:
      case LevantamientoQuestionType.phone:
      case LevantamientoQuestionType.file:
      case LevantamientoQuestionType.image:
      case LevantamientoQuestionType.location:
        break;
    }
  }

  String? get _initialText {
    final initial = widget.initial;
    return initial == null ? null : '$initial';
  }

  @override
  void dispose() {
    _dateText.dispose();
    _text.dispose();
    super.dispose();
  }

  InputDecoration _decoration({String? hint}) {
    return InputDecoration(
      labelText: _label,
      hintText: hint,
      errorText: widget.error,
      prefixIcon: Icon(_questionIcon(question.type), size: 18),
      suffixIcon: widget.answered
          ? const Icon(
              LucideIcons.circleCheck,
              size: 18,
              color: NereusTokens.emerald,
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    switch (question.type) {
      case LevantamientoQuestionType.boolean:
        return SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: NereusTokens.hairline(context)),
          ),
          secondary: Icon(
            _flag ? LucideIcons.circleCheck : LucideIcons.circle,
            size: 20,
            color: _flag ? NereusTokens.emerald : null,
          ),
          title: Text(_label),
          subtitle: Text(_flag ? 'Sí' : 'No'),
          value: _flag,
          onChanged: enabled
              ? (value) {
                  setState(() => _flag = value);
                  widget.onChanged(value);
                }
              : null,
        );
      case LevantamientoQuestionType.select:
        return SelectField<String>(
          label: _label,
          value: _select,
          items: question.options,
          onChanged: enabled
              ? (value) {
                  setState(() => _select = value);
                  widget.onChanged(value);
                }
              : null,
        );
      case LevantamientoQuestionType.multiselect:
        return _MultiSelectField(
          label: _label,
          options: question.options,
          selected: _selected,
          enabled: enabled,
          onChanged: (value) {
            setState(
              () => _selected
                ..clear()
                ..addAll(value),
            );
            widget.onChanged(value.toList());
          },
        );
      case LevantamientoQuestionType.date:
        return TextFormField(
          readOnly: true,
          enabled: enabled,
          controller: _dateText,
          decoration: _decoration(hint: 'Elige una fecha'),
          onTap: enabled ? _pickDate : null,
        );
      case LevantamientoQuestionType.datetime:
        return TextFormField(
          readOnly: true,
          enabled: enabled,
          controller: _dateText,
          decoration: _decoration(hint: 'Elige fecha y hora'),
          onTap: enabled ? _pickDateTime : null,
        );
      case LevantamientoQuestionType.number:
      case LevantamientoQuestionType.decimal:
        return TextFormField(
          initialValue: _initialText,
          decoration: _decoration(),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          enabled: enabled,
          onChanged: (value) => widget.onChanged(num.tryParse(value) ?? value),
        );
      case LevantamientoQuestionType.integer:
        return TextFormField(
          initialValue: _initialText,
          decoration: _decoration(),
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          enabled: enabled,
          onChanged: (value) => widget.onChanged(int.tryParse(value) ?? value),
        );
      case LevantamientoQuestionType.url:
        return TextFormField(
          initialValue: _initialText,
          decoration: _decoration(hint: 'https://…'),
          keyboardType: TextInputType.url,
          enabled: enabled,
          onChanged: widget.onChanged,
        );
      case LevantamientoQuestionType.email:
        return TextFormField(
          initialValue: _initialText,
          decoration: _decoration(hint: 'correo@ejemplo.cl'),
          keyboardType: TextInputType.emailAddress,
          enabled: enabled,
          onChanged: widget.onChanged,
        );
      case LevantamientoQuestionType.phone:
        return TextFormField(
          initialValue: _initialText,
          decoration: _decoration(hint: '+56 9 1234 5678'),
          keyboardType: TextInputType.phone,
          enabled: enabled,
          onChanged: widget.onChanged,
        );
      case LevantamientoQuestionType.location:
        return _LocationField(
          label: _label,
          enabled: enabled,
          error: widget.error,
          initial: _initialText ?? '',
          onChanged: widget.onChanged,
        );
      case LevantamientoQuestionType.file:
      case LevantamientoQuestionType.image:
        return _FileAnswerField(
          label: _label,
          image: question.type == LevantamientoQuestionType.image,
          enabled: enabled,
          error: widget.error,
          surveyId: widget.surveyId,
          clientId: widget.clientId,
          initial: fileAnswerUrls(widget.initial),
          onChanged: widget.onChanged,
        );
      case LevantamientoQuestionType.text:
        return TextFormField(
          initialValue: _initialText,
          decoration: _decoration(),
          enabled: enabled,
          onChanged: widget.onChanged,
        );
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime(1970),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
      helpText: 'Fecha',
      cancelText: 'Cancelar',
      confirmText: 'Listo',
      fieldLabelText: 'Fecha',
    );
    if (picked == null || !mounted) return;
    setState(() => _date = picked);
    _dateText.text = _dateFormat.format(picked);
    widget.onChanged(_dateText.text);
  }

  Future<void> _pickDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime(1970),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
      helpText: 'Fecha',
      cancelText: 'Cancelar',
      confirmText: 'Listo',
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: _time ?? TimeOfDay.now(),
      cancelText: 'Cancelar',
      confirmText: 'Listo',
    );
    if (pickedTime == null || !mounted) return;
    setState(() {
      _date = pickedDate;
      _time = pickedTime;
    });
    final combined = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    _dateText.text = _dateTimeFormat.format(combined);
    widget.onChanged(_dateText.text);
  }
}

class _MultiSelectField extends StatelessWidget {
  const _MultiSelectField({
    required this.label,
    required this.options,
    required this.selected,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final List<String> options;
  final Set<String> selected;
  final bool enabled;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final option in options)
            FilterPill(
              label: option,
              selected: selected.contains(option),
              onTap: () {
                if (!enabled) return;
                final next = Set<String>.from(selected);
                if (next.contains(option)) {
                  next.remove(option);
                } else {
                  next.add(option);
                }
                onChanged(next);
              },
            ),
        ],
      ),
    );
  }
}

/// Evidencias de una pregunta de imagen o archivo: se suben al guardar cada
/// archivo, se ven en miniatura con su nombre y la respuesta guarda las URL.
class _FileAnswerField extends ConsumerStatefulWidget {
  const _FileAnswerField({
    required this.label,
    required this.image,
    required this.enabled,
    required this.onChanged,
    required this.initial,
    this.error,
    this.surveyId,
    this.clientId,
  });

  final String label;
  final bool image;
  final bool enabled;
  final String? error;
  final String? surveyId;
  final String? clientId;
  final List<String> initial;
  final ValueChanged<Object?> onChanged;

  @override
  ConsumerState<_FileAnswerField> createState() => _FileAnswerFieldState();
}

class _FileAnswerFieldState extends ConsumerState<_FileAnswerField> {
  /// URL → nombre original y bytes (para la miniatura sin volver a bajarla).
  final _files = <({String url, String name, Uint8List? bytes})>[];
  var _busy = false;

  @override
  void initState() {
    super.initState();
    for (final url in widget.initial) {
      _files.add((url: url, name: fileNameOfUrl(url), bytes: null));
    }
  }

  void _emit() =>
      widget.onChanged(_files.isEmpty ? null : [for (final f in _files) f.url]);

  /// En el teléfono las fotos se toman con la cámara o se eligen de la
  /// galería, ya reducidas: así pesan poco y se envían rápido con mala señal.
  bool get _native =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<List<({String name, Uint8List bytes})>> _pickImages(
    ImageSource source,
  ) async {
    final picker = ImagePicker();
    final shots = source == ImageSource.camera
        ? [
            ?await picker.pickImage(
              source: source,
              imageQuality: 80,
              maxWidth: 1920,
            ),
          ]
        : await picker.pickMultiImage(imageQuality: 80, maxWidth: 1920);
    return [
      for (final shot in shots)
        (name: shot.name, bytes: await shot.readAsBytes()),
    ];
  }

  Future<void> _choose() async {
    if (!(_native && widget.image)) return _pick();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(LucideIcons.camera),
              title: const Text('Tomar foto'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(LucideIcons.images),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    final shots = await _pickImages(source);
    if (shots.isEmpty || !mounted) return;
    await _upload(shots);
  }

  Future<void> _pick() async {
    if (widget.surveyId == null) return;
    final picked = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: true,
      type: widget.image ? FileType.image : FileType.any,
    );
    if (picked == null || !mounted) return;
    await _upload([
      for (final file in picked.files)
        if (file.bytes != null) (name: file.name, bytes: file.bytes!),
    ]);
  }

  Future<void> _upload(List<({String name, Uint8List bytes})> withData) async {
    final surveyId = widget.surveyId;
    if (surveyId == null || withData.isEmpty) return;
    // Cada archivo se identifica con un nombre que se escribe al subirlo.
    final names = await _askNames([for (final f in withData) f.name]);
    if (names == null || !mounted) return;
    setState(() => _busy = true);
    try {
      for (var i = 0; i < withData.length; i++) {
        final file = withData[i];
        final bytes = file.bytes;
        final saved = await ref
            .read(levantamientoRepositoryProvider)
            .uploadAttachment(
              surveyId: surveyId,
              name: evidenceUploadName(names[i], file.name),
              bytes: bytes,
              clientId: widget.clientId,
            );
        _files.add((url: saved.url, name: saved.name, bytes: bytes));
      }
      _emit();
    } on Object catch (error) {
      if (mounted) showFriendlyError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<List<String>?> _askNames(List<String> originals) =>
      showDialog<List<String>>(
        context: context,
        builder: (context) => _EvidenceNamesDialog(originals: originals),
      );

  @override
  Widget build(BuildContext context) {
    final muted = NereusTokens.text(context).withValues(alpha: 0.7);
    return InputDecorator(
      decoration: InputDecoration(
        labelText: widget.label,
        errorText: widget.error,
        border: const OutlineInputBorder(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_files.isNotEmpty)
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final f in _files)
                  _FileChip(
                    name: f.name,
                    url: f.url,
                    bytes: f.bytes,
                    onRemove: widget.enabled
                        ? () {
                            setState(() => _files.remove(f));
                            _emit();
                          }
                        : null,
                  ),
              ],
            )
          else
            Text(
              widget.image
                  ? 'Aún no hay imágenes. Sube fotos como evidencia.'
                  : 'Aún no hay archivos adjuntos.',
              style: TextStyle(color: muted, fontSize: 13),
            ),
          if (widget.enabled) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _busy ? null : _choose,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      widget.image
                          ? LucideIcons.imagePlus
                          : LucideIcons.paperclip,
                      size: 16,
                    ),
              label: Text(
                widget.image
                    ? (_native ? 'Tomar o elegir fotos' : 'Subir imágenes')
                    : 'Adjuntar archivos',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FileChip extends ConsumerWidget {
  const _FileChip({
    required this.name,
    required this.url,
    required this.bytes,
    this.onRemove,
  });

  final String name;
  final String url;
  final Uint8List? bytes;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isImage = isImageName(name);
    final base = ref.watch(appConfigProvider).apiBase;
    final origin = Uri.parse(base).replace(path: '');
    final src = Uri.parse(url).hasScheme ? url : origin.resolve(url).toString();
    return Container(
      width: 120,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: NereusTokens.hairline(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 80,
            child: isImage
                ? (bytes != null
                      ? Image.memory(bytes!, fit: BoxFit.cover)
                      : isPendingFileUrl(url)
                      ? const Center(child: Icon(LucideIcons.cloudUpload))
                      : Image.network(
                          src,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              const Center(child: Icon(LucideIcons.image)),
                        ))
                : Center(
                    child: Icon(
                      isPendingFileUrl(url)
                          ? LucideIcons.cloudUpload
                          : LucideIcons.fileText,
                      size: 28,
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 2, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ),
                if (onRemove != null)
                  InkWell(
                    onTap: onRemove,
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(LucideIcons.x, size: 14),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Coordenadas «lat, lng»: se escriben o se toman del GPS con un botón, para
/// registrar el punto exacto cuando se está físicamente en terreno.
class _LocationField extends ConsumerStatefulWidget {
  const _LocationField({
    required this.label,
    required this.enabled,
    required this.error,
    required this.initial,
    required this.onChanged,
  });

  final String label;
  final bool enabled;
  final String? error;
  final String initial;
  final ValueChanged<String> onChanged;

  @override
  ConsumerState<_LocationField> createState() => _LocationFieldState();
}

class _LocationFieldState extends ConsumerState<_LocationField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );
  var _busy = false;
  String? _problem;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _useMine() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final here = await ref.read(deviceLocationProvider)();
      final text = formatCoordinates(here.lat, here.lng);
      _controller.text = text;
      widget.onChanged(text);
    } on LocationFailure catch (error) {
      _problem = error.message;
    } on Object {
      _problem = 'No pudimos obtener tu ubicación.';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _openMap(({double lat, double lng}) point) => launchUrl(
    Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${point.lat},${point.lng}',
    ),
    mode: LaunchMode.externalApplication,
  );

  @override
  Widget build(BuildContext context) {
    final point = parseCoordinates(_controller.text);
    final typed = _controller.text.trim().isNotEmpty;
    final invalid = typed && point == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: _controller,
          enabled: widget.enabled,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: 'Latitud, longitud',
            errorText:
                widget.error ??
                (invalid ? 'Usa el formato latitud, longitud' : null),
            prefixIcon: const Icon(LucideIcons.mapPin, size: 18),
          ),
          onChanged: (value) {
            widget.onChanged(value);
            setState(() {});
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (widget.enabled)
              FilledButton.tonalIcon(
                onPressed: _busy ? null : _useMine,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.locateFixed, size: 16),
                label: const Text('Usar mi ubicación'),
              ),
            if (point != null)
              OutlinedButton.icon(
                onPressed: () => _openMap(point),
                icon: const Icon(LucideIcons.map, size: 16),
                label: const Text('Ver en el mapa'),
              ),
          ],
        ),
        if (_problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _problem!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}

/// Pide un nombre para cada archivo elegido, para identificarlo después en la
/// ficha, el PDF y el Excel («Bomba del pozo 1», «Tablero eléctrico»…).
class _EvidenceNamesDialog extends StatefulWidget {
  const _EvidenceNamesDialog({required this.originals});

  final List<String> originals;

  @override
  State<_EvidenceNamesDialog> createState() => _EvidenceNamesDialogState();
}

class _EvidenceNamesDialogState extends State<_EvidenceNamesDialog> {
  late final List<TextEditingController> _controllers = [
    for (final name in widget.originals)
      TextEditingController(text: evidenceSuggestedName(name)),
  ];

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nombra los archivos'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'El nombre sirve para identificar cada evidencia. Por '
                'ejemplo: «Bomba del pozo 1» o «Tablero eléctrico».',
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < _controllers.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: _controllers[i],
                    autofocus: i == 0,
                    decoration: InputDecoration(
                      labelText: 'Nombre',
                      helperText: widget.originals[i],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, [
            for (final controller in _controllers) controller.text,
          ]),
          child: Text(
            _controllers.length == 1 ? 'Subir' : 'Subir ${_controllers.length}',
          ),
        ),
      ],
    );
  }
}
