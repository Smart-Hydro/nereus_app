import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/json_util.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';

typedef TeamRequest = KildeAccessRequest;

class TeamRole {
  TeamRole.fromJson(Map<String, dynamic> row)
    : id = asInt(row['id']),
      code = asString(row['code']),
      name = asString(row['name'], fallback: asString(row['code']));
  final int id;
  final String code;
  final String name;
}

class TeamMember {
  TeamMember.fromJson(Map<String, dynamic> row)
    : id = asInt(row['id']),
      userId = asInt(row['user']),
      userName = asString(row['user_name']),
      userEmail = asString(row['user_email']),
      firstName = asString(row['first_name']),
      lastName = asString(row['last_name']),
      dni = asString(row['dni']),
      phone = asString(row['phone']),
      roleName = asString(
        row['role_name'],
        fallback: asString(row['role_code']),
      ),
      roleCode = asString(row['role_code']),
      isActive = row['is_active'] == true,
      pending = row['pending'] == true,
      canEditEmail = row['can_edit_email'] == true,
      canEdit = row['can_edit'] == true,
      canEditProfile = row['can_edit_profile'] == true;

  final int id;
  final int userId;
  final String userName;
  final String userEmail;
  final String firstName;
  final String lastName;
  final String dni;
  final String phone;
  final String roleName;
  final String roleCode;
  final bool isActive;
  final bool pending;
  final bool canEditEmail;
  final bool canEdit;
  final bool canEditProfile;
}

class TeamData {
  TeamData.fromJson(Map<String, dynamic> data, {this.requestError})
    : canReviewRequests =
          data['can_review_requests'] == true || data['can_manage'] == true,
      branchId = asInt(data['branch_id']),
      canManage = data['can_manage'] == true,
      roles = asMapList(data['roles']).map(TeamRole.fromJson).toList(),
      members = asMapList(data['members']).map(TeamMember.fromJson).toList(),
      requests = asMapList(data['requests']).map(TeamRequest.fromJson).toList();
  final int branchId;
  final bool canManage;
  final bool canReviewRequests;
  final List<TeamRole> roles;
  final List<TeamMember> members;
  final List<TeamRequest> requests;
  final String? requestError;
}

final teamRepositoryProvider = Provider(
  (ref) => TeamRepository(ref.watch(dioProvider)),
);
final teamProvider = FutureProvider.autoDispose<TeamData>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(teamRepositoryProvider).load();
}, retry: (_, _) => null);

class TeamRepository {
  TeamRepository(this._dio);
  final Dio _dio;
  static const _team = '/api/branches/team/';
  static const _requests = '/api/crm/kilde/access-requests/';

  Future<TeamData> load() async {
    try {
      return await _fetch();
    } on Object catch (e, stack) {
      throw ApiError.fromAny(e, stack);
    }
  }

  Future<TeamData> _fetch() async {
    final data = {...asMap((await _dio.get<dynamic>(_team)).data)};
    if (data['members'] is! List) {
      throw const FormatException('Directorio inválido');
    }
    String? error;
    if (data['can_manage'] == true || data['can_review_requests'] == true) {
      try {
        final requests = asMap(
          (await _dio.get<dynamic>(_requests)).data,
        )['requests'];
        if (requests is! List) {
          throw const FormatException('Solicitudes inválidas');
        }
        data['requests'] = requests;
      } on Object catch (e, stack) {
        error = userFacingErrorMessage(ApiError.fromAny(e, stack));
      }
    }
    return TeamData.fromJson(data, requestError: error);
  }

  Future<void> approve(int id, String roleCode) async {
    await _dio.post<dynamic>(
      '$_requests$id/approve/',
      data: {'role_code': roleCode},
    );
  }

  Future<void> reject(int id) async {
    await _dio.post<dynamic>('$_requests$id/reject/');
  }

  Future<void> save(int? id, Map<String, dynamic> fields) async {
    if (id == null) {
      await _dio.post<dynamic>(_team, data: fields);
    } else {
      await _dio.patch<dynamic>('$_team$id/', data: fields);
    }
  }

  Future<bool> invite(int branchId, String email, int roleId) async {
    final response = await _dio.post<dynamic>(
      '/api/branches/$branchId/invite-user/',
      data: {'email': email, 'role_definition': roleId},
    );
    return asMap(response.data)['invitation_queued'] == true;
  }

  Future<bool> resend(int branchId, int userId) async {
    final response = await _dio.post<dynamic>(
      '/api/branches/$branchId/resend-invitation/',
      data: {'user_id': userId},
    );
    return asMap(response.data)['invitation_queued'] == true;
  }
}
