import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/crm/domain/google_contact.dart';
import 'package:nereus_app/features/crm/domain/lead_links.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';
import 'package:nereus_app/features/google/google_connect.dart';

/// Elige contactos de Google y los convierte en prospectos. Devuelve cuántos
/// se crearon (o `null` si se cerró sin importar).
Future<int?> showGoogleContactsImport(BuildContext context) => showDialog<int>(
  context: context,
  barrierDismissible: false,
  builder: (_) => const _GoogleContactsDialog(),
);

class _GoogleContactsDialog extends ConsumerStatefulWidget {
  const _GoogleContactsDialog();

  @override
  ConsumerState<_GoogleContactsDialog> createState() =>
      _GoogleContactsDialogState();
}

class _GoogleContactsDialogState extends ConsumerState<_GoogleContactsDialog> {
  final _search = TextEditingController();
  final _items = <GoogleContact>[];
  final _chosen = <String, GoogleContactChoice>{};
  Timer? _debounce;
  String _nextToken = '';
  var _loading = true;
  var _importing = false;
  var _request = 0;
  String? _error;
  var _needsReconnect = false;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
      _needsReconnect = false;
      if (reset) {
        _items.clear();
        _nextToken = '';
      }
    });
    try {
      final page = await ref
          .read(crmRepositoryProvider)
          .googleContacts(query: _search.text, pageToken: _nextToken);
      if (!mounted || request != _request) return;
      setState(() {
        _items.addAll(page.items);
        _nextToken = page.nextPageToken;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted || request != _request) return;
      final api = error is ApiError ? error : null;
      setState(() {
        _loading = false;
        _needsReconnect =
            api != null &&
            (api.code == 'contacts_scope_missing' ||
                api.code == 'google_not_connected');
        _error = userFacingErrorMessage(error);
      });
    }
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 400),
      () => _load(reset: true),
    );
  }

  void _toggle(GoogleContact contact, bool selected) {
    setState(() {
      if (selected) {
        _chosen[contact.resourceName] = GoogleContactChoice(contact: contact);
      } else {
        _chosen.remove(contact.resourceName);
      }
    });
  }

  void _update(
    String key,
    GoogleContactChoice Function(GoogleContactChoice) f,
  ) {
    final current = _chosen[key];
    if (current != null) setState(() => _chosen[key] = f(current));
  }

  Future<void> _import() async {
    setState(() {
      _importing = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(crmRepositoryProvider)
          .importGoogleContacts(_chosen.values.toList());
      if (!mounted) return;
      refreshCrm(ref);
      Navigator.pop(context, result.created);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _importing = false;
        _error = userFacingErrorMessage(error);
      });
    }
  }

  Future<void> _reconnect() async {
    try {
      await startGoogleConnect(ref);
    } on Object catch (error) {
      if (mounted) setState(() => _error = userFacingErrorMessage(error));
    }
  }

  Widget _row(GoogleContact contact) {
    final choice = _chosen[contact.resourceName];
    final detail = [
      if (contact.company.isNotEmpty) contact.company,
      if (contact.email.isNotEmpty) contact.email,
      if (contact.phone.isNotEmpty) contact.phone,
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          value: contact.imported || choice != null,
          onChanged: contact.imported || _importing
              ? null
              : (value) => _toggle(contact, value ?? false),
          title: Text(contact.name),
          subtitle: Text(
            contact.imported
                ? 'Ya es prospecto${detail.isEmpty ? '' : ' · $detail'}'
                : detail.isEmpty
                ? 'Sin más datos'
                : detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (choice != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(56, 0, 8, 12),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 170,
                  child: DropdownButtonFormField<String>(
                    isDense: true,
                    isExpanded: true,
                    // This Flutter SDK still reads `value`.
                    // ignore: deprecated_member_use
                    value: choice.relationType,
                    decoration: const InputDecoration(
                      labelText: 'Es un',
                      isDense: true,
                    ),
                    items: [
                      for (final e in leadRelationLabels.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) => _update(
                      contact.resourceName,
                      (c) => c.copyWith(relationType: v),
                    ),
                  ),
                ),
                SizedBox(
                  width: 210,
                  child: TextField(
                    decoration: const InputDecoration(
                      labelText: 'Referido por (opcional)',
                      isDense: true,
                    ),
                    onChanged: (v) => _update(
                      contact.resourceName,
                      (c) => c.copyWith(referredByName: v),
                    ),
                  ),
                ),
                if (choice.referredByName.trim().isNotEmpty)
                  SizedBox(
                    width: 150,
                    child: DropdownButtonFormField<String>(
                      isDense: true,
                      isExpanded: true,
                      // This Flutter SDK still reads `value`.
                      // ignore: deprecated_member_use
                      value: choice.referredByRelation,
                      decoration: const InputDecoration(
                        labelText: 'Quien refiere es',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('Sin indicar'),
                        ),
                        for (final e in leadRelationLabels.entries)
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                      ],
                      onChanged: (v) => _update(
                        contact.resourceName,
                        (c) => c.copyWith(referredByRelation: v),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final dialogWidth = width >= 720 ? 680.0 : (width - 32).clamp(280.0, 680.0);
    final count = _chosen.length;
    return PopScope(
      canPop: !_importing,
      child: AlertDialog(
        title: const Text('Importar de Google Contactos'),
        constraints: BoxConstraints(
          minWidth: dialogWidth,
          maxWidth: dialogWidth,
        ),
        content: SizedBox(
          width: dialogWidth,
          height: 460,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _search,
                onChanged: _onSearch,
                enabled: !_importing,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Buscar por nombre, correo o teléfono',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Elige quiénes pasan a la agenda y qué son para la empresa. '
                'Si los refirió alguien, indícalo: puede ser un cliente, '
                'proveedor u otro.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _items.isEmpty && _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _items.isEmpty
                    ? Center(
                        child: Text(
                          _error == null
                              ? 'No hay contactos con esa búsqueda.'
                              : '',
                        ),
                      )
                    : ListView(
                        children: [
                          for (final c in _items) _row(c),
                          if (_nextToken.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: OutlinedButton(
                                onPressed: _loading ? null : _load,
                                child: Text(
                                  _loading ? 'Cargando...' : 'Cargar más',
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                if (_needsReconnect)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _reconnect,
                      icon: const Icon(Icons.link, size: 16),
                      label: const Text('Conectar Google'),
                    ),
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _importing ? null : () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: count == 0 || _importing ? null : _import,
            child: Text(
              _importing
                  ? 'Importando...'
                  : count == 0
                  ? 'Importar'
                  : 'Importar $count',
            ),
          ),
        ],
      ),
    );
  }
}
