import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/org/data/team_repository.dart';

Future<void> showTeamEditor(
  BuildContext context,
  WidgetRef ref,
  TeamData team, {
  TeamMember? member,
  bool invite = false,
}) async {
  final result = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => Dialog(
      alignment: Alignment.centerRight,
      insetPadding: EdgeInsets.all(
        MediaQuery.sizeOf(context).width < 600 ? 8 : 24,
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: _Editor(team: team, member: member, invite: invite),
      ),
    ),
  );
  if (result != null && context.mounted) {
    ref.invalidate(teamProvider);
    ref.invalidate(branchMembersProvider);
    showFriendlyOk(context, result);
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({
    required this.team,
    required this.member,
    required this.invite,
  });
  final TeamData team;
  final TeamMember? member;
  final bool invite;
  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  final form = GlobalKey<FormState>();
  final changes = <String, dynamic>{};
  bool busy = false;
  String? error;
  TeamMember? get member => widget.member;
  bool get profile => member?.canEditProfile ?? widget.team.canManage;
  bool get assignment => member?.canEdit ?? widget.team.canManage;
  late String? role = member?.roleCode;
  late bool active = member?.isActive ?? true;

  Future<void> _execute(Future<String> Function(TeamRepository) action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final message = await action(ref.read(teamRepositoryProvider));
      if (mounted) Navigator.pop(context, message);
    } on Object catch (e, stack) {
      if (mounted) {
        setState(() {
          busy = false;
          error = userFacingErrorMessage(ApiError.fromAny(e, stack));
        });
      }
    }
  }

  Future<void> _save() async {
    if (!form.currentState!.validate()) return;
    changes.clear();
    form.currentState!.save();
    if (assignment && role != member?.roleCode) changes['role_code'] = role;
    if (member != null && assignment && active != member!.isActive) {
      changes['is_active'] = active;
    }
    if (changes.isEmpty) {
      Navigator.pop(context);
      return;
    }
    if (changes['is_active'] == false) {
      final ok = await confirmAction(
        context,
        title: 'Desactivar acceso',
        message:
            '${member!.userName} perderá el acceso a esta sucursal. Podrás reactivarlo después.',
        destructive: true,
        confirmLabel: 'Desactivar',
      );
      if (!mounted || !ok) return;
    }
    await _execute((repo) async {
      if (widget.invite) {
        final selected = widget.team.roles.firstWhere((r) => r.code == role);
        final queued = await repo.invite(
          widget.team.branchId,
          changes['email'] as String,
          selected.id,
        );
        return queued
            ? 'Invitación en cola de envío.'
            : 'Usuario agregado. No se pudo poner el correo en cola.';
      }
      await repo.save(member?.id, changes);
      return member == null
          ? 'Usuario creado. Puedes enviar la invitación desde su ficha.'
          : 'Cambios guardados.';
    });
  }

  Future<void> _email() async {
    final m = member!;
    final action = m.pending
        ? 'Enviar invitación'
        : 'Enviar enlace de recuperación';
    final ok = await confirmAction(
      context,
      title: action,
      message:
          'Se solicitará el envío a ${m.userEmail}. Se cerrará la ficha sin guardar cambios.',
      confirmLabel: 'Enviar',
    );
    if (!mounted || !ok) return;
    await _execute((repo) async {
      if (m.pending) {
        final queued = await repo.resend(widget.team.branchId, m.userId);
        return queued
            ? 'Invitación en cola de envío.'
            : 'No se pudo poner la invitación en cola.';
      }
      await ref.read(authRepositoryProvider).forgotPassword(m.userEmail);
      return 'Se solicitó la recuperación de contraseña.';
    });
  }

  Widget _field(
    String key,
    String label,
    String initial, {
    bool? editable,
    TextInputType? type,
    String? hint,
  }) {
    final enabled = editable ?? profile;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        initialValue: initial,
        readOnly: !enabled,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          suffixIcon: enabled ? null : const Icon(Icons.lock_outline, size: 18),
        ),
        validator: (raw) {
          final value = raw?.trim() ?? '';
          if (!enabled || member != null && initial == value) return null;
          if (value.isEmpty && key != 'phone') return 'Completa este campo.';
          if (key == 'email' &&
              !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
            return 'Ingresa un correo válido.';
          }
          return null;
        },
        onSaved: (raw) {
          final value = raw?.trim() ?? '';
          if (enabled && value != initial) changes[key] = value;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = member;
    final title = widget.invite
        ? 'Invitar por correo'
        : m == null
        ? 'Crear usuario'
        : 'Ficha de usuario';
    final roles = widget.team.roles;
    return PopScope(
      canPop: !busy,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(title, style: theme.textTheme.headlineSmall),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: busy ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              if (m == null)
                Text(
                  widget.invite
                      ? 'Enviaremos un correo para acceder a la sucursal.'
                      : 'La cuenta se creará sin enviar un correo. Podrás invitar a la persona después.',
                  style: theme.textTheme.bodyMedium,
                ),
              const SizedBox(height: 20),
              if (!widget.invite) ...[
                _field('first_name', 'Nombres', m?.firstName ?? ''),
                _field('last_name', 'Apellidos', m?.lastName ?? ''),
                if (profile || (m?.dni.isNotEmpty ?? false))
                  _field('dni', 'RUT', m?.dni ?? '', hint: '12.345.678-9'),
                if (profile || (m?.phone.isNotEmpty ?? false))
                  _field(
                    'phone',
                    'Teléfono (opcional)',
                    m?.phone ?? '',
                    type: TextInputType.phone,
                  ),
              ],
              _field(
                'email',
                'Correo electrónico',
                m?.userEmail ?? '',
                editable: m?.canEditEmail ?? widget.team.canManage,
                type: TextInputType.emailAddress,
              ),
              DropdownButtonFormField<String>(
                initialValue: role,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Rol en la sucursal',
                ),
                items: [
                  if (m != null && !roles.any((r) => r.code == m.roleCode))
                    DropdownMenuItem(
                      value: m.roleCode,
                      enabled: false,
                      child: Text(m.roleName),
                    ),
                  for (final r in roles)
                    DropdownMenuItem(
                      value: r.code,
                      child: Text(r.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                validator: (v) => v == null ? 'Selecciona un rol.' : null,
                onChanged: assignment && !busy
                    ? (v) => setState(() => role = v)
                    : null,
              ),
              if (m != null) ...[
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Acceso a esta sucursal'),
                  subtitle: Text(active ? 'Activo' : 'Inactivo'),
                  value: active,
                  onChanged: assignment && !busy
                      ? (v) => setState(() => active = v)
                      : null,
                ),
                if (assignment && m.isActive && m.userEmail.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: busy ? null : _email,
                    icon: Icon(
                      m.pending ? Icons.mail_outline : Icons.lock_reset,
                    ),
                    label: Text(
                      m.pending ? 'Enviar invitación' : 'Recuperar contraseña',
                    ),
                  ),
              ],
              if (error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              const SizedBox(height: 18),
              if (busy)
                const LinearProgressIndicator()
              else if (profile || assignment)
                FilledButton(
                  onPressed: _save,
                  child: Text(
                    widget.invite
                        ? 'Enviar invitación'
                        : m == null
                        ? 'Crear usuario'
                        : 'Guardar cambios',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
