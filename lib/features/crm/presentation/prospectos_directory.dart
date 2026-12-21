part of 'prospectos_screen.dart';

/// Empresa (o contacto sin empresa) con sus prospectos.
class _Company {
  _Company(this.name);

  final String name;
  final leads = <LeadItem>[];
}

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

/// Agenda de contactos: se elige una empresa y se ven sus personas.
class _Directory extends StatefulWidget {
  const _Directory({required this.leads, required this.onOpen});

  final List<LeadItem> leads;
  final ValueChanged<LeadItem> onOpen;

  @override
  State<_Directory> createState() => _DirectoryState();
}

class _DirectoryState extends State<_Directory> {
  String? _picked;

  /// Vacío = todos los tipos de relación.
  String _relation = '';

  Future<void> _importFromGoogle() async {
    final created = await showGoogleContactsImport(context);
    if (!mounted || created == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          created == 0
              ? 'No se importó ningún contacto nuevo.'
              : created == 1
              ? 'Se importó 1 contacto como prospecto.'
              : 'Se importaron $created contactos como prospectos.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final entry in {
                        '': 'Todos',
                        ...leadRelationLabels,
                      }.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(entry.value),
                            selected: _relation == entry.key,
                            onSelected: (_) => setState(() {
                              _relation = entry.key;
                              _picked = null;
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _importFromGoogle,
                icon: const Icon(Icons.contacts_outlined, size: 18),
                label: const Text('Importar de Google'),
              ),
            ],
          ),
        ),
        Expanded(child: _content(context)),
      ],
    );
  }

  Widget _content(BuildContext context) {
    final leads = _relation.isEmpty
        ? widget.leads
        : [
            for (final lead in widget.leads)
              if (lead.links.relationType == _relation) lead,
          ];
    final companies = _companiesOf(leads);
    if (companies.isEmpty) {
      return const Center(child: Text('No hay empresas con este filtro.'));
    }
    final compact = context.isCompact;
    final selected =
        companies.where((c) => c.name == _picked).firstOrNull ??
        (compact ? null : companies.first);
    final list = ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 24),
      itemCount: companies.length,
      itemBuilder: (context, index) {
        final company = companies[index];
        return ListTile(
          selected: company.name == selected?.name,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
          ),
          title: Text(company.name, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            company.leads.length == 1
                ? company.leads.first.name
                : '${company.leads.length} contactos',
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () => setState(() => _picked = company.name),
        );
      },
    );
    if (compact) {
      if (selected == null) return list;
      return _CompanyCard(
        company: selected,
        onOpen: widget.onOpen,
        onBack: () => setState(() => _picked = null),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: 320, child: list),
        const VerticalDivider(width: 1),
        Expanded(
          child: _CompanyCard(company: selected!, onOpen: widget.onOpen),
        ),
      ],
    );
  }
}

class _CompanyCard extends StatelessWidget {
  const _CompanyCard({
    required this.company,
    required this.onOpen,
    this.onBack,
  });

  final _Company company;
  final ValueChanged<LeadItem> onOpen;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Row(
          children: [
            if (onBack != null)
              IconButton(
                tooltip: 'Volver a las empresas',
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            Expanded(
              child: Text(
                company.name,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final lead in company.leads)
          _ContactCard(lead: lead, onOpen: () => onOpen(lead)),
      ],
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.lead, required this.onOpen});

  final LeadItem lead;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final tone = _columnColors[leadColumnOf(lead)]!;
    final facts = [
      ('Cargo', lead.jobTitleName),
      ('Teléfono', lead.phone),
      ('Correo', lead.email),
      ('Atiende', lead.requirementAssignedToName ?? lead.assignedToName),
      ('Estado', leadColumnOf(lead).label),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _LeadCardSurface(
        onTap: onOpen,
        stageColor: tone,
        semanticLabel: lead.name,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    lead.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (lead.links.relationType != defaultRelation)
                  _RelationBadge(code: lead.links.relationType),
              ],
            ),
            if (lead.links.originType == referralOrigin &&
                lead.links.referredByLabel.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'Referido por ${lead.links.referredByLabel}',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 28,
              runSpacing: 8,
              children: [
                for (final (label, value) in facts)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: TextStyle(fontSize: 11, color: muted)),
                      Text(
                        (value ?? '').isEmpty ? 'Sin dato' : value!,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 10),
            _LogEntry(lead: lead, color: tone),
          ],
        ),
      ),
    );
  }
}

/// Tipo de relación del contacto (proveedor, cliente, socio...).
class _RelationBadge extends StatelessWidget {
  const _RelationBadge({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final color = NereusTokens.badgeInk(context, NereusTokens.navy);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: NereusTokens.navy.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        leadRelationLabels[code] ?? code,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
