import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/crm/domain/lead_links.dart';
import 'package:nereus_app/features/crm/providers/lead_company_providers.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';

/// Campo que abre el buscador de empresas por nombre o RUT.
class CompanyField extends StatelessWidget {
  const CompanyField({
    super.key,
    required this.label,
    required this.name,
    required this.onChanged,
    this.onlyClients = false,
    this.helperText,
    this.errorText,
  });

  final String label;
  final String? name;
  final ValueChanged<CompanyOption?> onChanged;
  final bool onlyClients;
  final String? helperText;
  final String? errorText;

  Future<void> _pick(BuildContext context) async {
    final picked = await showDialog<CompanyOption>(
      context: context,
      builder: (context) => _CompanyDialog(onlyClients: onlyClients),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final empty = name == null || name!.isEmpty;
    return InkWell(
      onTap: () => _pick(context),
      child: InputDecorator(
        isEmpty: empty,
        decoration: InputDecoration(
          labelText: label,
          helperText: helperText,
          errorText: errorText,
          suffixIcon: empty
              ? const Icon(Icons.search, size: 18)
              : IconButton(
                  tooltip: 'Quitar',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => onChanged(null),
                ),
        ),
        child: empty
            ? null
            : Text(name!, style: Theme.of(context).textTheme.titleMedium),
      ),
    );
  }
}

class _CompanyDialog extends ConsumerStatefulWidget {
  const _CompanyDialog({required this.onlyClients});

  final bool onlyClients;

  @override
  ConsumerState<_CompanyDialog> createState() => _CompanyDialogState();
}

class _CompanyDialogState extends ConsumerState<_CompanyDialog> {
  final _query = TextEditingController();
  final _newName = TextEditingController();
  final _dni = TextEditingController();
  Timer? _debounce;
  List<CompanyOption> _rows = const [];
  var _request = 0;
  var _loading = true;
  var _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_search());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    _newName.dispose();
    _dni.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final request = ++_request;
    try {
      final rows = await ref
          .read(leadCompanyRepositoryProvider)
          .search(_query.text, onlyClients: widget.onlyClients);
      if (!mounted || request != _request) return;
      setState(() {
        _rows = rows;
        _loading = false;
        _error = null;
      });
    } on Object catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = userFacingErrorMessage(error);
      });
    }
  }

  void _onQueryChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _search);
    setState(() => _loading = true);
  }

  Future<void> _create() async {
    final name = _newName.text.trim().isNotEmpty
        ? _newName.text.trim()
        : _query.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final company = await ref
          .read(leadCompanyRepositoryProvider)
          .createProspect(name: name, dni: _dni.text.trim());
      if (!mounted) return;
      refreshCrm(ref);
      Navigator.pop(context, company);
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
    final canCreate = !widget.onlyClients && !_loading;
    final name = _newName.text.trim().isNotEmpty
        ? _newName.text.trim()
        : _query.text.trim();
    return AlertDialog(
      title: Text(widget.onlyClients ? 'Elegir cliente' : 'Elegir empresa'),
      content: SizedBox(
        width: 420,
        height: 440,
        child: Column(
          children: [
            TextField(
              controller: _query,
              autofocus: true,
              onChanged: _onQueryChanged,
              decoration: const InputDecoration(
                labelText: 'Buscar por nombre o RUT',
              ),
            ),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            Expanded(
              child: ListView(
                children: [
                  for (final row in _rows)
                    ListTile(
                      title: Text(row.name),
                      subtitle: Text(
                        [
                          if (row.dni != null && row.dni!.isNotEmpty) row.dni!,
                          if (row.isProspect) 'Prospecto',
                        ].join(' · '),
                      ),
                      onTap: () => Navigator.pop(context, row),
                    ),
                  if (!_loading && _rows.isEmpty)
                    const ListTile(title: Text('Sin resultados')),
                ],
              ),
            ),
            if (canCreate) ...[
              TextField(
                controller: _newName,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Nombre de la empresa nueva *',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _dni,
                decoration: const InputDecoration(
                  labelText: 'RUT de la empresa nueva (opcional)',
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy || name.isEmpty ? null : _create,
                icon: const Icon(Icons.add, size: 16),
                label: Text(
                  name.isEmpty ? 'Crear empresa nueva' : 'Crear «$name»',
                ),
              ),
              if (name.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'Escribe el nombre de la empresa para crearla.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}
