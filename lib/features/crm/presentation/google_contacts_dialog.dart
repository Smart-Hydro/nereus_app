import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/crm/domain/google_contact.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';
import 'package:nereus_app/features/google/google_connect.dart';

/// Elige contactos de Google y los trae a la agenda (como prospectos solo si
/// se marca). Devuelve cuántos se crearon (o `null` si se cerró sin importar).
Future<int?> showGoogleContactsImport(BuildContext context) => showDialog<int>(
  context: context,
  barrierDismissible: false,
  builder: (_) => const _GoogleContactsDialog(),
);

enum _ContactFilter {
  fresh('Nuevos'),
  imported('Ya en la agenda'),
  kilde('Con etiqueta Kilde'),
  dismissed('Descartados');

  const _ContactFilter(this.label);
  final String label;

  bool matches(GoogleContact c) => switch (this) {
    fresh => c.isNew,
    imported => c.imported,
    kilde => c.inKilde,
    dismissed => c.dismissed,
  };
}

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
  var _filter = _ContactFilter.fresh;
  var _syncing = false;
  DateTime? _lastSynced;
  String? _syncMessage;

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
        _lastSynced = page.lastSyncedAt ?? _lastSynced;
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

  /// «Guardar también como prospecto»: apagado por defecto.
  void _setProspect(GoogleContact contact, bool prospect) {
    final current = _chosen[contact.resourceName];
    if (current == null) return;
    setState(
      () => _chosen[contact.resourceName] = current.copyWith(
        prospect: prospect,
      ),
    );
  }

  void _setAllProspects(bool prospect) {
    setState(() {
      for (final key in _chosen.keys.toList()) {
        _chosen[key] = _chosen[key]!.copyWith(prospect: prospect);
      }
    });
  }

  /// Marca o desmarca todos los contactos nuevos que se ven ahora.
  void _toggleAll(List<GoogleContact> visible, bool selected) {
    setState(() {
      for (final c in visible) {
        if (!c.isNew) continue;
        if (selected) {
          _chosen.putIfAbsent(
            c.resourceName,
            () => GoogleContactChoice(contact: c),
          );
        } else {
          _chosen.remove(c.resourceName);
        }
      }
    });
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

  Future<void> _setDismissed(GoogleContact contact, bool dismissed) async {
    final repo = ref.read(crmRepositoryProvider);
    setState(() => _error = null);
    try {
      if (dismissed) {
        await repo.dismissGoogleContacts([contact.resourceName]);
      } else {
        await repo.restoreGoogleContacts([contact.resourceName]);
      }
      if (!mounted) return;
      setState(() {
        _chosen.remove(contact.resourceName);
        final at = _items.indexWhere(
          (c) => c.resourceName == contact.resourceName,
        );
        if (at >= 0) _items[at] = contact.withDismissed(dismissed);
      });
    } on Object catch (error) {
      if (mounted) setState(() => _error = userFacingErrorMessage(error));
    }
  }

  Future<void> _sync() async {
    setState(() {
      _syncing = true;
      _error = null;
      _syncMessage = null;
    });
    try {
      final result = await ref.read(crmRepositoryProvider).syncGoogleContacts();
      if (!mounted) return;
      refreshCrm(ref);
      setState(() {
        _syncing = false;
        _lastSynced = result.lastSyncedAt ?? _lastSynced;
        _syncMessage = result.message;
      });
    } on Object catch (error) {
      if (!mounted) return;
      final api = error is ApiError ? error : null;
      setState(() {
        _syncing = false;
        _needsReconnect =
            api != null &&
            (api.code == 'contacts_scope_missing' ||
                api.code == 'google_not_connected');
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

  String get _emptyMessage => switch (_filter) {
    _ContactFilter.fresh => 'No hay contactos nuevos por revisar.',
    _ContactFilter.imported => 'Aún no has traído contactos de Google.',
    _ContactFilter.kilde =>
      'Ningún contacto tiene la etiqueta «Kilde - prospectos» en Google.',
    _ContactFilter.dismissed => 'No has descartado ningún contacto.',
  };

  static const _addLabel = 'Agregar a la agenda';

  /// Selector «Contacto | Prospecto» de un contacto elegido. Si ya tiene la
  /// etiqueta en Google, entra como prospecto y no se puede cambiar aquí.
  Widget _typePicker(GoogleContact contact, GoogleContactChoice choice) {
    if (contact.inKilde) {
      return Text(
        'Entra como prospecto: ya tiene la etiqueta en Google.',
        style: Theme.of(context).textTheme.bodySmall,
      );
    }
    return SegmentedButton<bool>(
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: const [
        ButtonSegment(value: false, label: Text('Contacto')),
        ButtonSegment(value: true, label: Text('Prospecto')),
      ],
      selected: {choice.prospect},
      onSelectionChanged: _importing
          ? null
          : (s) => _setProspect(contact, s.first),
    );
  }

  Widget _row(GoogleContact contact) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final choice = _chosen[contact.resourceName];
    final picked = choice != null;
    final selectable = contact.isNew;
    final detail = [
      if (contact.company.isNotEmpty) contact.company,
      if (contact.email.isNotEmpty) contact.email,
      if (contact.phone.isNotEmpty) contact.phone,
    ].join(' · ');
    final initial = contact.name.trim().isEmpty
        ? '?'
        : contact.name.trim().characters.first.toUpperCase();
    final info = Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: picked
              ? scheme.primary
              : scheme.surfaceContainerHighest,
          foregroundColor: picked ? scheme.onPrimary : scheme.onSurfaceVariant,
          child: Text(initial),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      contact.name,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (contact.inKilde) ...[
                    const SizedBox(width: 6),
                    Tooltip(
                      message:
                          'Tiene la etiqueta «Kilde - prospectos» en Google',
                      child: Icon(
                        Icons.label_outline,
                        size: 16,
                        color: scheme.primary,
                      ),
                    ),
                  ],
                ],
              ),
              Text(
                contact.imported
                    ? 'Ya está en la agenda · sincronizado${detail.isEmpty ? '' : ' · $detail'}'
                    : detail.isEmpty
                    ? 'Sin más datos'
                    : detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );

    Widget? trailing;
    if (contact.dismissed) {
      trailing = TextButton(
        onPressed: _importing ? null : () => _setDismissed(contact, false),
        child: const Text('Restaurar'),
      );
    } else if (selectable) {
      trailing = IconButton(
        tooltip: 'No es un contacto para la agenda',
        icon: const Icon(Icons.block_outlined, size: 20),
        onPressed: _importing ? null : () => _setDismissed(contact, true),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: picked
            ? scheme.primaryContainer.withValues(alpha: 0.45)
            : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: picked ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: selectable && !_importing
              ? () => _toggle(contact, !picked)
              : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (selectable)
                      Checkbox(
                        key: ValueKey('pick-${contact.resourceName}'),
                        value: picked,
                        semanticLabel: '$_addLabel: ${contact.name}',
                        onChanged: _importing
                            ? null
                            : (v) => _toggle(contact, v ?? false),
                      )
                    else
                      const SizedBox(width: 12),
                    Expanded(child: info),
                    ?trailing,
                  ],
                ),
                if (choice != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(52, 4, 8, 4),
                    child: _typePicker(contact, choice),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    final width = size.width;
    final dialogWidth = width >= 720 ? 680.0 : (width - 32).clamp(280.0, 680.0);
    final bodyHeight = (size.height * 0.62).clamp(360.0, 620.0);
    final count = _chosen.length;
    final prospects = _chosen.values.where((c) => c.isProspect).length;
    final visible = [
      for (final c in _items)
        if (_filter.matches(c)) c,
    ];
    final freshVisible = [
      for (final c in visible)
        if (c.isNew) c,
    ];
    final selectedVisible = freshVisible
        .where((c) => _chosen.containsKey(c.resourceName))
        .length;
    final allProspects = count > 0 && _chosen.values.every((c) => c.isProspect);
    final noProspects = count > 0 && _chosen.values.every((c) => !c.isProspect);
    return PopScope(
      canPop: !_importing,
      child: AlertDialog(
        title: Row(
          children: [
            const Expanded(child: Text('Importar de Google Contactos')),
            TextButton.icon(
              onPressed: _syncing || _importing ? null : _sync,
              icon: const Icon(Icons.sync, size: 18),
              label: Text(_syncing ? 'Sincronizando...' : 'Sincronizar ahora'),
            ),
          ],
        ),
        constraints: BoxConstraints(
          minWidth: dialogWidth,
          maxWidth: dialogWidth,
        ),
        content: SizedBox(
          width: dialogWidth,
          height: bodyHeight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _syncMessage ??
                    (_lastSynced == null
                        ? 'Se sincroniza sola cada hora. Entran como contacto; '
                              'los prospectos llevan la etiqueta «Kilde - prospectos».'
                        : 'Última sincronización: '
                              '${NereusFormat.dateTime(_lastSynced)} · se repite '
                              'sola cada hora.'),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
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
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final f in _ContactFilter.values)
                    ChoiceChip(
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(f.label),
                          const SizedBox(width: 6),
                          Text(
                            '${_items.where(f.matches).length}',
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              if (_filter == _ContactFilter.fresh && freshVisible.isNotEmpty)
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 4,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: _importing
                          ? null
                          : () => _toggleAll(
                              freshVisible,
                              selectedVisible != freshVisible.length,
                            ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Checkbox(
                            tristate: true,
                            value: selectedVisible == 0
                                ? false
                                : selectedVisible == freshVisible.length
                                ? true
                                : null,
                            onChanged: _importing
                                ? null
                                : (v) => _toggleAll(freshVisible, v ?? false),
                          ),
                          Text('Seleccionar todos (${freshVisible.length})'),
                          const SizedBox(width: 8),
                        ],
                      ),
                    ),
                    if (count > 0)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Todos como prospecto'),
                          const SizedBox(width: 8),
                          SegmentedButton<bool>(
                            showSelectedIcon: false,
                            emptySelectionAllowed: true,
                            style: const ButtonStyle(
                              visualDensity: VisualDensity.compact,
                            ),
                            segments: const [
                              ButtonSegment(value: false, label: Text('No')),
                              ButtonSegment(value: true, label: Text('Sí')),
                            ],
                            selected: {
                              if (allProspects) true,
                              if (noProspects) false,
                            },
                            onSelectionChanged: _importing
                                ? null
                                : (s) {
                                    if (s.isNotEmpty) _setAllProspects(s.first);
                                  },
                          ),
                        ],
                      ),
                  ],
                ),
              const Divider(height: 8),
              Expanded(
                child: _items.isEmpty && _loading
                    ? const Center(child: CircularProgressIndicator())
                    : visible.isEmpty && _nextToken.isEmpty
                    ? Center(
                        child: Text(
                          _error != null
                              ? ''
                              : _items.isEmpty
                              ? 'No hay contactos con esa búsqueda.'
                              : _emptyMessage,
                        ),
                      )
                    : ListView(
                        children: [
                          for (final c in visible) _row(c),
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
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: [
          Text(
            count == 0
                ? 'Nada elegido'
                : '$count elegidos · $prospects prospectos',
            style: theme.textTheme.bodySmall,
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                onPressed: _importing ? null : () => Navigator.pop(context),
                child: const Text('Cancelar'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: count == 0 || _importing ? null : _import,
                child: Text(
                  _importing
                      ? 'Agregando...'
                      : count == 0
                      ? _addLabel
                      : count == 1
                      ? 'Agregar 1 contacto'
                      : 'Agregar $count contactos',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
