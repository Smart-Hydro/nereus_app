import 'package:dio/dio.dart';
import 'package:nereus_app/core/json_util.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/network/session_controller.dart';
import 'package:nereus_app/features/crm/domain/lead_links.dart';
import 'package:nereus_app/features/fichas/data/fixture_store.dart';

/// Empresas y plantas que se eligen desde un prospecto.
class LeadCompanyRepository {
  LeadCompanyRepository({required Dio dio, SessionController? session})
    : _dio = dio,
      _session = session;

  final Dio _dio;
  final SessionController? _session;

  /// El API exige `branch` al crear, aunque luego usa la de la sesión.
  Map<String, dynamic> get _branch {
    final id = _session?.branchId;
    return {if (id != null) 'branch': int.tryParse(id) ?? id};
  }

  /// `onlyClients` deja fuera a las empresas que aún son prospecto.
  Future<List<CompanyOption>> search(
    String query, {
    bool onlyClients = false,
  }) async {
    final rows = await _get('/api/customers/clients/', {
      'page_size': 20,
      'commercial_status': onlyClients ? 'CLIENT' : 'ALL',
      if (query.trim().isNotEmpty) 'search': query.trim(),
    });
    return rows.map(CompanyOption.fromJson).toList();
  }

  Future<CompanyOption> createProspect({
    required String name,
    String dni = '',
  }) async {
    final row = await _post('/api/customers/clients/', {
      ..._branch,
      'name': name,
      if (dni.isNotEmpty) 'dni': dni,
      'commercial_status': 'PROSPECT',
    });
    return CompanyOption.fromJson(row);
  }

  Future<List<PlantOption>> plants(String clientId) async {
    final rows = await _get('/api/customers/plants/', {
      'client': clientId,
      'is_active': true,
      'page_size': 100,
    });
    return rows.map(PlantOption.fromJson).toList();
  }

  Future<PlantOption> createPlant({
    required String clientId,
    required String name,
  }) async {
    final row = await _post('/api/customers/plants/', {
      'client': clientId,
      'name': name,
    });
    return PlantOption.fromJson(row);
  }

  Future<List<Map<String, dynamic>>> _get(
    String path,
    Map<String, dynamic> query,
  ) async {
    try {
      final response = await _dio.get<dynamic>(path, queryParameters: query);
      return asResults(response.data);
    } on Object catch (error, stack) {
      throw ApiError.fromAny(error, stack);
    }
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(path, data: body);
      return response.data ?? const {};
    } on Object catch (error, stack) {
      throw ApiError.fromAny(error, stack);
    }
  }
}

/// Demo sin red: empresas del `FixtureStore`, también sus plantas.
class FixtureLeadCompanyRepository extends LeadCompanyRepository {
  FixtureLeadCompanyRepository(this._store) : super(dio: Dio());

  final FixtureStore _store;

  @override
  Future<List<CompanyOption>> search(
    String query, {
    bool onlyClients = false,
  }) async {
    final needle = query.trim().toLowerCase();
    return [
      for (final row in _store.clients.values.map(CompanyOption.fromJson))
        if (!onlyClients || !row.isProspect)
          if (needle.isEmpty ||
              row.name.toLowerCase().contains(needle) ||
              (row.dni?.toLowerCase().contains(needle) ?? false))
            row,
    ];
  }

  @override
  Future<CompanyOption> createProspect({
    required String name,
    String dni = '',
  }) async {
    final id = _store.nextId('cli');
    final row = <String, dynamic>{
      'id': id,
      'name': name,
      'dni': dni,
      'commercial_status': 'PROSPECT',
      'is_active': true,
    };
    _store.clients[id] = row;
    return CompanyOption.fromJson(row);
  }

  @override
  Future<List<PlantOption>> plants(String clientId) async =>
      List.of(_store.plants[clientId] ?? const []);

  @override
  Future<PlantOption> createPlant({
    required String clientId,
    required String name,
  }) async {
    final plant = PlantOption(id: _store.nextId('plt'), name: name);
    _store.plants[clientId] = [...?_store.plants[clientId], plant];
    return plant;
  }
}
