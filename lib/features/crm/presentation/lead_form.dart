import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/breakpoints.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/core/widgets/form_fields.dart';
import 'package:nereus_app/features/crm/domain/commune_options.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_links.dart';
import 'package:nereus_app/features/crm/presentation/job_title_field.dart';
import 'package:nereus_app/features/crm/presentation/lead_company_field.dart';
import 'package:nereus_app/features/crm/presentation/lead_plant_field.dart';
import 'package:nereus_app/features/crm/presentation/lead_region_fields.dart';
import 'package:nereus_app/features/crm/presentation/lead_source_field.dart';
import 'package:nereus_app/features/crm/data/crm_repository.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

/// Alta y edición de prospecto. `initial` debe venir del detalle, no del listado.
class LeadForm extends ConsumerStatefulWidget {
  const LeadForm({
    super.key,
    this.initial,
    this.newRelation = defaultRelation,
  });

  final LeadItem? initial;

  /// Tipo con el que nace un registro nuevo (la agenda crea «Contacto»).
  final String newRelation;

  @override
  ConsumerState<LeadForm> createState() => _LeadFormState();
}

class _LeadFormState extends ConsumerState<LeadForm> {
  late final _links = widget.initial?.links ?? const LeadLinks();
  late final _first = TextEditingController(text: widget.initial?.firstName);
  late final _last = TextEditingController(text: widget.initial?.lastName);
  late final _phone = TextEditingController(text: widget.initial?.phone);
  late final _email = TextEditingController(text: widget.initial?.email);
  late final _notes = TextEditingController(text: widget.initial?.notes);
  late final _commune = TextEditingController(text: widget.initial?.commune);
  late var _region = widget.initial?.region ?? '';
  late final _referredName = TextEditingController(
    text: _links.referredByName,
  );

  late var _company = widget.initial?.company ?? '';
  late var _jobTitleId = widget.initial?.jobTitleId ?? '';
  late String? _clientId = _links.clientId;
  late String? _clientName = _links.clientName;
  late String? _plantId = _links.plantId;
  late var _origin = _links.originType;
  late var _relation = widget.initial == null
      ? widget.newRelation
      : _links.relationType;
  late var _referredRelation = _links.referredByRelation;
  late String _sourceId = widget.initial?.sourceId ?? '';
  late String? _referredId = _links.referredById;
  late String? _referredClientName = _links.referredByClientName;

  var _busy = false;
  var _pushGoogle = false;

  /// Solo líder (o sin rol conocido) crea orígenes desde el formulario.
  bool get _canCreateSource {
    final role = ref.watch(sessionProvider).value?.currentBranch?.roleCode;
    return role == null || kildeSeesTeam(role);
  }

  String? _error;
  Map<String, List<String>> _fieldErrors = const {};

  static const _shownFields = {
    'first_name',
    'email',
    'phone',
    'client',
    'plant',
    'referred_by_client',
    'referred_by_name',
    'job_title',
    'region',
    'commune',
  };

  String? _fieldError(String field) => _fieldErrors[field]?.join(' ');

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _phone.dispose();
    _email.dispose();
    _notes.dispose();
    _referredName.dispose();
    _commune.dispose();
    super.dispose();
  }

  void _setCompany(CompanyOption? company) {
    setState(() {
      if (company?.id != _clientId) _plantId = null;
      _clientId = company?.id;
      _clientName = company?.name;
      _company = company?.name ?? '';
    });
  }

  Future<void> _save() async {
    final first = _first.text.trim();
    if (first.isEmpty) {
      setState(() => _error = 'El nombre es obligatorio.');
      return;
    }
    final referredName = _referredName.text.trim();
    if (_origin == referralOrigin &&
        _referredId == null &&
        referredName.isEmpty) {
      setState(() => _error = 'Indica quién refirió el contacto.');
      return;
    }
    final commune = checkedCommune(
      communesOfLeadRegion(_region),
      _commune.text,
      saved: widget.initial?.commune ?? '',
    );
    if (commune == null) {
      setState(() => _error = 'Elige una comuna de la región seleccionada.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = const {};
    });
    final links = LeadLinks(
      clientId: _clientId,
      clientName: _clientName,
      plantId: _plantId,
      originType: _origin,
      referredById: _referredId,
      referredByClientName: _referredClientName,
      referredByName: referredName,
      relationType: _relation,
      referredByRelation: _referredRelation,
    );
    try {
      final repo = ref.read(crmRepositoryProvider);
      if (widget.initial == null) {
        final created = await repo.createLead(
          firstName: first,
          lastName: _last.text.trim(),
          company: _company,
          jobTitleId: _jobTitleId,
          phone: _phone.text.trim(),
          email: _email.text.trim(),
          notes: _notes.text.trim(),
          sourceId: _sourceId,
          links: links,
          region: _region,
          commune: commune,
        );
        if (_pushGoogle) await _copyToGoogle(repo, created.id);
      } else {
        await repo.updateLead(
          id: widget.initial!.id,
          firstName: first,
          lastName: _last.text.trim(),
          company: _company,
          jobTitleId: _jobTitleId,
          phone: _phone.text.trim(),
          email: _email.text.trim(),
          notes: _notes.text.trim(),
          sourceId: _sourceId,
          links: links,
          region: _region,
          commune: commune,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      final fields = error is ApiError
          ? error.fields
          : const <String, List<String>>{};
      setState(() {
        _busy = false;
        _fieldErrors = fields;
        _error = fields.keys.any(_shownFields.contains)
            ? null
            : userFacingErrorMessage(error);
      });
    }
  }

  /// El contacto ya quedó en Nereus: si Google falla solo se avisa.
  Future<void> _copyToGoogle(CrmRepository repo, String leadId) async {
    try {
      await repo.pushLeadToGoogle(leadId);
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Contacto guardado en Nereus. Google Contactos: '
            '${userFacingErrorMessage(error)}',
          ),
        ),
      );
    }
  }

  Widget _phoneAndEmail(BuildContext context) => _pair(
    context,
    TextField(
      controller: _phone,
      decoration: InputDecoration(
        labelText: 'Teléfono',
        errorText: _fieldError('phone'),
      ),
      keyboardType: TextInputType.phone,
    ),
    TextField(
      controller: _email,
      decoration: InputDecoration(
        labelText: 'Correo',
        errorText: _fieldError('email'),
      ),
      keyboardType: TextInputType.emailAddress,
    ),
  );

  /// Dos campos en la misma fila; en móvil van apilados.
  Widget _pair(BuildContext context, Widget first, Widget second) {
    if (context.isCompact) {
      return Column(children: [first, const SizedBox(height: 12), second]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        const SizedBox(width: 12),
        Expanded(child: second),
      ],
    );
  }

  /// Apellido y cargo comparten fila.
  Widget _lastNameAndJob(BuildContext context) {
    final last = TextField(
      controller: _last,
      decoration: const InputDecoration(labelText: 'Apellido'),
    );
    final job = JobTitleField(
      value: _jobTitleId,
      currentName: widget.initial?.jobTitleName,
      errorText: _fieldError('job_title'),
      onChanged: (id) => setState(() => _jobTitleId = id),
    );
    return _pair(context, last, job);
  }

  @override
  Widget build(BuildContext context) {
    final legacyCompany = _clientId == null && _company.isNotEmpty;
    return FormPad(
      busy: _busy,
      error: _error,
      onSubmit: _save,
      submitLabel: widget.initial == null ? 'Crear' : 'Guardar',
      children: [
        TextField(
          controller: _first,
          decoration: InputDecoration(
            labelText: 'Nombre',
            errorText: _fieldError('first_name'),
          ),
        ),
        _lastNameAndJob(context),
        CompanyField(
          label: 'Empresa',
          name: _clientName,
          onChanged: _setCompany,
          helperText: legacyCompany
              ? 'Anotada como «$_company». Elígela para vincularla.'
              : null,
          errorText: _fieldError('client'),
        ),
        if (_clientId != null)
          PlantField(
            key: ValueKey(_clientId),
            clientId: _clientId!,
            value: _plantId,
            onChanged: (value) => setState(() => _plantId = value),
            errorText: _fieldError('plant'),
          ),
        LeadRegionFields(
          region: _region,
          commune: _commune,
          inheritedRegion: widget.initial?.regionEffective,
          regionError: _fieldError('region'),
          communeError: _fieldError('commune'),
          onRegion: (code) => setState(() => _region = code),
        ),
        DropdownButtonFormField<String>(
          isExpanded: true,
          // This Flutter SDK still reads `value` on DropdownButtonFormField.
          // ignore: deprecated_member_use
          value: leadRelationLabels.containsKey(_relation)
              ? _relation
              : defaultRelation,
          decoration: const InputDecoration(
            labelText: 'Tipo de relación',
            helperText: 'Qué es este contacto para la empresa.',
          ),
          items: [
            for (final entry in leadRelationLabels.entries)
              DropdownMenuItem(value: entry.key, child: Text(entry.value)),
          ],
          onChanged: (value) =>
              setState(() => _relation = value ?? defaultRelation),
        ),
        DropdownButtonFormField<String>(
          isExpanded: true,
          // This Flutter SDK still reads `value` on DropdownButtonFormField.
          // ignore: deprecated_member_use
          value: leadOriginLabels.containsKey(_origin) ? _origin : '',
          decoration: const InputDecoration(labelText: 'Tipo de origen'),
          items: [
            const DropdownMenuItem(value: '', child: Text('Sin origen')),
            for (final entry in leadOriginLabels.entries)
              DropdownMenuItem(value: entry.key, child: Text(entry.value)),
          ],
          onChanged: (value) => setState(() => _origin = value ?? ''),
        ),
        LeadSourceField(
          value: _sourceId,
          canCreate: _canCreateSource,
          onChanged: (id) => setState(() => _sourceId = id),
        ),
        if (_origin == referralOrigin) ...[
          CompanyField(
            label: 'Cliente que refirió',
            name: _referredClientName,
            onlyClients: true,
            onChanged: (company) => setState(() {
              _referredId = company?.id;
              _referredClientName = company?.name;
            }),
            errorText: _fieldError('referred_by_client'),
          ),
          TextField(
            controller: _referredName,
            decoration: InputDecoration(
              labelText: 'O nombre de quien refirió',
              helperText: 'Puede ser un proveedor, socio u otra empresa.',
              errorText: _fieldError('referred_by_name'),
            ),
          ),
          DropdownButtonFormField<String>(
            isExpanded: true,
            // This Flutter SDK still reads `value` on DropdownButtonFormField.
            // ignore: deprecated_member_use
            value: leadRelationLabels.containsKey(_referredRelation)
                ? _referredRelation
                : '',
            decoration: const InputDecoration(labelText: 'Quien refirió es'),
            items: [
              const DropdownMenuItem(value: '', child: Text('Sin indicar')),
              for (final entry in leadRelationLabels.entries)
                DropdownMenuItem(value: entry.key, child: Text(entry.value)),
            ],
            onChanged: (value) =>
                setState(() => _referredRelation = value ?? ''),
          ),
        ],
        _phoneAndEmail(context),
        TextField(
          controller: _notes,
          decoration: const InputDecoration(labelText: 'Notas'),
          maxLines: 2,
        ),
        if (widget.initial == null)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.contacts_outlined),
            title: const Text('Guardar también en Google Contactos'),
            subtitle: const Text('Queda en la agenda de tu cuenta de Google.'),
            value: _pushGoogle,
            onChanged: _busy ? null : (v) => setState(() => _pushGoogle = v),
          ),
      ],
    );
  }
}
