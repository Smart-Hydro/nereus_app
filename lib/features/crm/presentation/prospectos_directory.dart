part of 'prospectos_screen.dart';

/// Empresa (o contacto sin empresa) con sus contactos.
class _Company {
  _Company(this.name);

  final String name;
  final leads = <LeadItem>[];

  int get prospects => leads.where(_isProspect).length;
}

bool _isProspect(LeadItem lead) => lead.links.relationType == defaultRelation;

List<_Company> _companiesOf(List<LeadItem> leads) {
  final map = <String, _Company>{};
  for (final lead in leads) {
    final company = (lead.company ?? '').trim();
    final name = company.isEmpty ? 'Sin empresa' : company;
    map.putIfAbsent(name.toLowerCase(), () => _Company(name)).leads.add(lead);
  }
  return map.values.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}

String _initials(String text) {
  final words = text
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return '?';
  if (words.length == 1) return words.first.characters.first.toUpperCase();
  return (words[0].characters.first + words[1].characters.first).toUpperCase();
}

/// Color estable por nombre, dentro de la paleta de la marca.
Color _avatarTone(String seed) {
  const tones = [
    NereusTokens.navy,
    NereusTokens.hydroBlue,
    NereusTokens.hydroOlive,
    Color(0xFF7A4E9E),
    Color(0xFF0E7C86),
    Color(0xFFB45309),
  ];
  return tones[seed.codeUnits.fold<int>(0, (a, b) => a + b) % tones.length];
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.seed, this.size = 36});

  final String seed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tone = _avatarTone(seed);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.14),
        shape: BoxShape.circle,
      ),
      child: Text(
        _initials(seed),
        style: TextStyle(
          fontSize: size * 0.36,
          fontWeight: FontWeight.w700,
          color: NereusTokens.badgeInk(context, tone),
        ),
      ),
    );
  }
}

/// Agenda: todos los contactos, sincronizados con Google. Los que son
/// prospectos se ven marcados y son los únicos que entran al embudo.
class _Directory extends ConsumerStatefulWidget {
  const _Directory({
    required this.matches,
    required this.onOpen,
    required this.canWrite,
  });

  /// Filtros de la pantalla (fechas, filtros y búsqueda).
  final bool Function(LeadItem lead) matches;
  final ValueChanged<LeadItem> onOpen;
  final bool canWrite;

  @override
  ConsumerState<_Directory> createState() => _DirectoryState();
}

class _DirectoryState extends ConsumerState<_Directory> {
  String? _picked;

  /// Vacío = todos los tipos.
  String _relation = '';
  final _selected = <String>{};
  var _busy = false;

  Future<void> _newContact() async {
    final saved = await showEntitySheet<bool>(
      context: context,
      title: 'Nuevo contacto',
      child: const LeadForm(newRelation: contactRelation),
    );
    if ((saved ?? false) && mounted) refreshCrm(ref);
  }

  Future<void> _importFromGoogle() async {
    final created = await showGoogleContactsImport(context);
    if (!mounted || created == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          created == 0
              ? 'No se agregó ningún contacto nuevo.'
              : created == 1
              ? 'Se agregó 1 contacto a la agenda.'
              : 'Se agregaron $created contactos a la agenda.',
        ),
      ),
    );
  }

  Future<void> _setRelation(List<String> ids, String relation) async {
    if (ids.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final updated = await ref
          .read(crmRepositoryProvider)
          .setRelation(ids, relation);
      if (!mounted) return;
      refreshCrm(ref);
      setState(() {
        _busy = false;
        _selected.removeAll(ids);
      });
      final label = (leadRelationLabels[relation] ?? relation).toLowerCase();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            updated == 1
                ? '1 contacto pasó a $label.'
                : '$updated contactos pasaron a $label.',
          ),
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(userFacingErrorMessage(error))),
      );
    }
  }

  void _toggleSelected(LeadItem lead, bool on) => setState(() {
    if (on) {
      _selected.add(lead.id);
    } else {
      _selected.remove(lead.id);
    }
  });

  @override
  Widget build(BuildContext context) {
    final agenda = ref.watch(agendaContactsProvider);
    final all = [
      for (final lead in agenda.value ?? const <LeadItem>[])
        if (widget.matches(lead)) lead,
    ];
    if (agenda.isLoading && !agenda.hasValue) {
      return SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: KildeSkeletons.rows(),
      );
    }
    if (agenda.hasError && !agenda.hasValue) {
      return AsyncBody(
        isLoading: false,
        hasError: true,
        isEmpty: true,
        errorMessage: userFacingErrorMessage(agenda.error ?? 'Error'),
        isNetworkError: isNetworkFailure(agenda.error ?? 'Error'),
        onRetry: () => ref.invalidate(agendaContactsProvider),
        child: const SizedBox.shrink(),
      );
    }
    final counts = <String, int>{};
    for (final lead in all) {
      counts.update(
        lead.links.relationType,
        (n) => n + 1,
        ifAbsent: () => 1,
      );
    }
    final scoped = _relation.isEmpty
        ? all
        : [
            for (final lead in all)
              if (lead.links.relationType == _relation) lead,
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AgendaBar(
          total: all.length,
          counts: counts,
          relation: _relation,
          onRelation: (value) => setState(() {
            _relation = value;
            _picked = null;
          }),
          onImport: _importFromGoogle,
          onCreate: widget.canWrite ? _newContact : null,
        ),
        if (_selected.isNotEmpty && widget.canWrite)
          _SelectionBar(
            count: _selected.length,
            busy: _busy,
            onProspect: () => _setRelation(_selected.toList(), defaultRelation),
            onType: (type) => _setRelation(_selected.toList(), type),
            onClear: () => setState(_selected.clear),
          ),
        Expanded(
          child: all.isEmpty
              ? _AgendaEmpty(
                  onImport: _importFromGoogle,
                  onCreate: widget.canWrite ? _newContact : null,
                )
              : _content(context, scoped),
        ),
      ],
    );
  }

  Widget _content(BuildContext context, List<LeadItem> leads) {
    final companies = _companiesOf(leads);
    if (companies.isEmpty) {
      return const Center(child: Text('No hay contactos con este filtro.'));
    }
    final compact = context.isCompact;
    final selected =
        companies.where((c) => c.name == _picked).firstOrNull ??
        (compact ? null : companies.first);
    final list = _CompanyList(
      companies: companies,
      selected: selected?.name,
      onPick: (name) => setState(() => _picked = name),
    );
    if (compact) {
      if (selected == null) return list;
      return _CompanyCard(
        company: selected,
        onOpen: widget.onOpen,
        onBack: () => setState(() => _picked = null),
        selected: _selected,
        onSelect: _toggleSelected,
        canWrite: widget.canWrite,
        onMakeProspect: widget.canWrite
            ? (lead) => _setRelation([lead.id], defaultRelation)
            : null,
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: 340, child: list),
        const VerticalDivider(width: 1),
        Expanded(
          child: _CompanyCard(
            company: selected!,
            onOpen: widget.onOpen,
            selected: _selected,
            onSelect: _toggleSelected,
            canWrite: widget.canWrite,
            onMakeProspect: widget.canWrite
                ? (lead) => _setRelation([lead.id], defaultRelation)
                : null,
          ),
        ),
      ],
    );
  }
}

/// Filtros por tipo, con cuántos hay de cada uno, y la importación de Google.
class _AgendaBar extends StatelessWidget {
  const _AgendaBar({
    required this.total,
    required this.counts,
    required this.relation,
    required this.onRelation,
    required this.onImport,
    required this.onCreate,
  });

  final int total;
  final Map<String, int> counts;
  final String relation;
  final ValueChanged<String> onRelation;
  final VoidCallback onImport;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    // Siempre Contacto y Prospecto; los demás tipos solo si hay alguno.
    final entries = [
      for (final e in leadRelationLabels.entries)
        if (e.key == contactRelation ||
            e.key == defaultRelation ||
            (counts[e.key] ?? 0) > 0 ||
            e.key == relation)
          e,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _TypeChip(
            label: 'Todos',
            count: total,
            selected: relation.isEmpty,
            onTap: () => onRelation(''),
          ),
          for (final e in entries)
            _TypeChip(
              label: e.value,
              count: counts[e.key] ?? 0,
              selected: relation == e.key,
              onTap: () => onRelation(e.key),
            ),
          const SizedBox(width: 6),
          if (onCreate != null)
            FilledButton.tonalIcon(
              onPressed: onCreate,
              icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
              label: const Text('Nuevo contacto'),
            ),
          Tooltip(
            message:
                'Se mantiene sincronizada con tu Google Contactos, '
                'en ambos sentidos.',
            child: OutlinedButton.icon(
              onPressed: onImport,
              icon: Icon(Icons.sync_alt_rounded, size: 18, color: muted),
              label: const Text('Importar de Google'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    return ChoiceChip(
      selected: selected,
      onSelected: (_) => onTap(),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected ? null : muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Aparece al marcar contactos: pasarlos a prospecto o cambiar su tipo de una vez.
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.count,
    required this.busy,
    required this.onProspect,
    required this.onType,
    required this.onClear,
  });

  final int count;
  final bool busy;
  final VoidCallback onProspect;
  final ValueChanged<String> onType;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            count == 1 ? '1 seleccionado' : '$count seleccionados',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          FilledButton.icon(
            onPressed: busy ? null : onProspect,
            icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
            label: Text(busy ? 'Guardando...' : 'Convertir en prospecto'),
          ),
          PopupMenuButton<String>(
            enabled: !busy,
            tooltip: 'Cambiar tipo',
            onSelected: onType,
            itemBuilder: (_) => [
              for (final e in leadRelationLabels.entries)
                PopupMenuItem(value: e.key, child: Text(e.value)),
            ],
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Cambiar tipo'),
                  Icon(Icons.arrow_drop_down_rounded),
                ],
              ),
            ),
          ),
          TextButton(onPressed: onClear, child: const Text('Limpiar')),
        ],
      ),
    );
  }
}

class _AgendaEmpty extends StatelessWidget {
  const _AgendaEmpty({required this.onImport, required this.onCreate});

  final VoidCallback onImport;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.contacts_outlined, size: 44, color: muted),
            const SizedBox(height: 12),
            Text(
              'Tu agenda está vacía',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Crea contactos o trae los de Google: eliges cuáles agregar y cuáles '
              'son prospectos, y se mantienen actualizados en ambos sentidos.',
              textAlign: TextAlign.center,
              style: TextStyle(color: muted),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (onCreate != null)
                  FilledButton.icon(
                    onPressed: onCreate,
                    icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                    label: const Text('Nuevo contacto'),
                  ),
                OutlinedButton.icon(
                  onPressed: onImport,
                  icon: const Icon(Icons.sync_alt_rounded, size: 18),
                  label: const Text('Importar de Google'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Empresas por orden alfabético, con una letra que separa cada grupo.
class _CompanyList extends StatelessWidget {
  const _CompanyList({
    required this.companies,
    required this.selected,
    required this.onPick,
  });

  final List<_Company> companies;
  final String? selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final scheme = Theme.of(context).colorScheme;
    final rows = <Object>[];
    String? letter;
    for (final company in companies) {
      final first = company.name.characters.first.toUpperCase();
      final mark = RegExp('[A-ZÁÉÍÓÚÑ]').hasMatch(first) ? first : '#';
      if (mark != letter) {
        letter = mark;
        rows.add(mark);
      }
      rows.add(company);
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 24),
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final row = rows[index];
        if (row is String) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
            child: Text(
              row,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
                color: muted,
              ),
            ),
          );
        }
        final company = row as _Company;
        final on = company.name == selected;
        final prospects = company.prospects;
        return Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Material(
            color: on
                ? scheme.primary.withValues(alpha: 0.10)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
            child: InkWell(
              borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
              onTap: () => onPick(company.name),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    _Avatar(seed: company.name),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            company.name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: on ? FontWeight.w700 : null,
                            ),
                          ),
                          Text(
                            company.leads.length == 1
                                ? company.leads.first.name
                                : '${company.leads.length} contactos',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                        ],
                      ),
                    ),
                    if (prospects > 0)
                      Tooltip(
                        message: prospects == 1
                            ? '1 prospecto'
                            : '$prospects prospectos',
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: NereusTokens.navy.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$prospects',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: NereusTokens.badgeInk(
                                context,
                                NereusTokens.navy,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CompanyCard extends StatelessWidget {
  const _CompanyCard({
    required this.company,
    required this.onOpen,
    required this.selected,
    required this.onSelect,
    required this.canWrite,
    this.onMakeProspect,
    this.onBack,
  });

  final _Company company;
  final bool canWrite;
  final ValueChanged<LeadItem> onOpen;
  final Set<String> selected;
  final void Function(LeadItem lead, bool on) onSelect;
  final ValueChanged<LeadItem>? onMakeProspect;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final prospects = company.prospects;
    final contacts = company.leads.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Row(
          children: [
            if (onBack != null)
              IconButton(
                tooltip: 'Volver a las empresas',
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            _Avatar(seed: company.name, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    company.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    [
                      if (contacts == 1)
                        '1 contacto'
                      else
                        '$contacts contactos',
                      if (prospects == 1) '1 prospecto',
                      if (prospects > 1) '$prospects prospectos',
                    ].join(' · '),
                    style: TextStyle(fontSize: 13, color: muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final lead in company.leads)
          _ContactCard(
            lead: lead,
            selected: selected.contains(lead.id),
            onSelect: (on) => onSelect(lead, on),
            onOpen: () => onOpen(lead),
            canWrite: canWrite,
            onMakeProspect: onMakeProspect == null || _isProspect(lead)
                ? null
                : () => onMakeProspect!(lead),
          ),
      ],
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({
    required this.lead,
    required this.selected,
    required this.onSelect,
    required this.onOpen,
    required this.canWrite,
    this.onMakeProspect,
  });

  final LeadItem lead;
  final bool canWrite;
  final bool selected;
  final ValueChanged<bool> onSelect;
  final VoidCallback onOpen;
  final VoidCallback? onMakeProspect;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final prospect = _isProspect(lead);
    final tone = prospect
        ? _columnColors[leadColumnOf(lead)]!
        : NereusTokens.inkFaint;
    final phone = (lead.phone ?? '').trim();
    final email = (lead.email ?? '').trim();
    final synced = lead.links.googleContactId.isNotEmpty;
    final owner = lead.requirementAssignedToName ?? lead.assignedToName ?? '';
    final subtitle = [
      if ((lead.jobTitleName ?? '').isNotEmpty) lead.jobTitleName!,
      if (lead.links.originType == referralOrigin &&
          lead.links.referredByLabel.isNotEmpty)
        'Referido por ${lead.links.referredByLabel}',
      if (owner.isNotEmpty) 'Atiende $owner',
    ].join(' · ');
    Widget fact(IconData icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: muted),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13),
          ),
        ),
      ],
    );
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _LeadCardSurface(
            onTap: onOpen,
            stageColor: tone,
            semanticLabel: lead.name,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: Checkbox(
                        value: selected,
                        visualDensity: VisualDensity.compact,
                        onChanged: (v) => onSelect(v ?? false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _Avatar(seed: lead.name),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            lead.name,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (subtitle.isNotEmpty)
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                        ],
                      ),
                    ),
                    if (synced)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Tooltip(
                          message: 'Sincronizado con Google Contactos',
                          child: Icon(
                            Icons.sync_rounded,
                            size: 18,
                            color: muted,
                          ),
                        ),
                      ),
                    _RelationBadge(code: lead.links.relationType),
                  ],
                ),
                if (phone.isNotEmpty || email.isNotEmpty || prospect)
                  Padding(
                    padding: const EdgeInsets.only(top: 8, left: 4),
                    child: Wrap(
                      spacing: 18,
                      runSpacing: 4,
                      children: [
                        if (phone.isNotEmpty) fact(Icons.call_outlined, phone),
                        if (email.isNotEmpty)
                          fact(Icons.mail_outline_rounded, email),
                        if (prospect)
                          fact(Icons.flag_outlined, leadColumnOf(lead).label),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    LeadQuickActions(lead: lead, canWrite: canWrite),
                    Expanded(
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        children: [
                          if (onMakeProspect != null)
                            TextButton.icon(
                              onPressed: onMakeProspect,
                              icon: const Icon(
                                Icons.person_add_alt_1_outlined,
                                size: 16,
                              ),
                              label: const Text('Hacer prospecto'),
                            ),
                          TextButton.icon(
                            onPressed: onOpen,
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 16,
                            ),
                            label: const Text('Abrir ficha'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (prospect) ...[
                  const SizedBox(height: 4),
                  _LogEntry(lead: lead, color: tone),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tipo del contacto (prospecto, contacto, cliente, proveedor...).
class _RelationBadge extends StatelessWidget {
  const _RelationBadge({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final prospect = code == defaultRelation;
    final tone = prospect ? NereusTokens.navy : NereusTokens.inkMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: prospect ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        leadRelationLabels[code] ?? code,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: NereusTokens.badgeInk(context, tone),
        ),
      ),
    );
  }
}
