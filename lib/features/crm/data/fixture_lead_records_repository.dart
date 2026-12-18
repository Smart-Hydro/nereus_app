import 'package:dio/dio.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/data/lead_records_repository.dart';
import 'package:nereus_app/features/crm/domain/chile_regions.dart';
import 'package:nereus_app/features/crm/domain/lead_date_range.dart';
import 'package:nereus_app/features/crm/domain/lead_records.dart';

/// Demo en memoria de notas, archivos, cierres y mapa.
class FixtureLeadRecordsRepository extends LeadRecordsRepository {
  FixtureLeadRecordsRepository(this._crm) : super(dio: Dio());

  final FixtureCrmRepository _crm;

  final _notes = <String, List<LeadNoteItem>>{};
  final _files =
      <({LeadFileParent parent, LeadFileItem file, List<int> data})>[];
  var _seq = 0;

  @override
  Future<void> closeRequirement({
    required String leadId,
    required String requirementId,
    required String result,
    required String reason,
  }) async {
    if (reason.trim().isEmpty) {
      throw const ApiError(message: 'El motivo es obligatorio.');
    }
    _crm.replaceRequirement(
      leadId,
      requirementId,
      (item) => item.withClose(
        result: result,
        reason: reason,
        at: DateTime.now(),
        by: 'Demo',
      ),
    );
  }

  @override
  Future<void> reopenRequirement({
    required String leadId,
    required String requirementId,
  }) async {
    _crm.replaceRequirement(leadId, requirementId, (item) => item.withClose());
  }

  @override
  Future<List<LeadNoteItem>> notes(String leadId) async => [
    ...?_notes[leadId]?.where((n) => n.pinned),
    ...?_notes[leadId]?.where((n) => !n.pinned),
  ];

  @override
  Future<void> createNote(
    String leadId,
    String body, {
    bool pinned = false,
  }) async {
    _notes
        .putIfAbsent(leadId, () => [])
        .insert(
          0,
          LeadNoteItem(
            id: 'note-${++_seq}',
            body: body,
            pinned: pinned,
            authorName: 'Demo',
            created: DateTime.now(),
          ),
        );
  }

  @override
  Future<void> updateNote(
    String leadId,
    String noteId, {
    String? body,
    bool? pinned,
  }) async {
    final list = _notes[leadId] ?? [];
    final index = list.indexWhere((n) => n.id == noteId);
    if (index < 0) return;
    final old = list[index];
    list[index] = LeadNoteItem(
      id: old.id,
      body: body ?? old.body,
      pinned: pinned ?? old.pinned,
      authorId: old.authorId,
      authorName: old.authorName,
      created: old.created,
    );
  }

  @override
  Future<void> deleteNote(String leadId, String noteId) async {
    _notes[leadId]?.removeWhere((n) => n.id == noteId);
  }

  @override
  Future<List<LeadFileItem>> files(LeadFileParent parent) async => [
    for (final row in _files)
      if (row.parent == parent) row.file,
  ];

  @override
  Future<void> uploadFile(
    LeadFileParent parent, {
    required List<int> bytes,
    required String filename,
    String name = '',
    String description = '',
    List<String> tags = const [],
  }) async {
    final lead = await _crm.lead(parent.leadId);
    final id = 'file-${++_seq}';
    _files.insert(0, (
      parent: parent,
      data: bytes,
      file: LeadFileItem(
        id: id,
        leadId: parent.leadId,
        leadName: lead.name,
        name: name.isEmpty ? filename : name,
        parent: parent.requirementId != null
            ? 'requirement'
            : parent.noteId != null
            ? 'note'
            : 'lead',
        description: description,
        tags: tags,
        originalFilename: filename,
        sizeBytes: bytes.length,
        created: DateTime.now(),
      ),
    ));
  }

  @override
  Future<List<int>> download(LeadFileItem file) async =>
      _files.firstWhere((row) => row.file.id == file.id).data;

  @override
  Future<void> updateFile(
    LeadFileItem file, {
    required String name,
    required String description,
    required List<String> tags,
  }) async {
    final index = _files.indexWhere((row) => row.file.id == file.id);
    if (index < 0) return;
    final row = _files[index];
    _files[index] = (
      parent: row.parent,
      data: row.data,
      file: LeadFileItem(
        id: file.id,
        leadId: file.leadId,
        leadName: file.leadName,
        name: name,
        parent: file.parent,
        description: description,
        tags: tags,
        originalFilename: file.originalFilename,
        sizeBytes: file.sizeBytes,
        created: file.created,
      ),
    );
  }

  @override
  Future<void> deleteFile(LeadFileItem file) async {
    _files.removeWhere((row) => row.file.id == file.id);
  }

  @override
  Future<LeadFilePage> searchFiles({
    String q = '',
    String tag = '',
    String? leadId,
    int page = 1,
  }) async {
    final needle = q.toLowerCase();
    return (
      items: [
        for (final row in _files)
          if ((leadId == null || row.file.leadId == leadId) &&
              (tag.isEmpty || row.file.tags.contains(tag)) &&
              '${row.file.name} ${row.file.leadName} ${row.file.tags.join(' ')}'
                  .toLowerCase()
                  .contains(needle))
            row.file,
      ],
      hasMore: false,
    );
  }

  @override
  Future<List<LeadTagCount>> fileTags() async {
    final counts = <String, int>{};
    for (final row in _files) {
      for (final tag in row.file.tags) {
        counts[tag] = (counts[tag] ?? 0) + 1;
      }
    }
    return [for (final e in counts.entries) (tag: e.key, count: e.value)];
  }

  @override
  Future<List<RegionSummary>> byRegion({String? from, String? to}) async {
    final leads = await _crm.leads(createdFrom: from, createdTo: to);
    final range = LeadDateRange(
      from: DateTime.tryParse(from ?? ''),
      to: DateTime.tryParse(to ?? ''),
    );
    RegionSummary row(String? code, String name) {
      final group = [
        for (final lead in leads)
          if (range.contains(lead.createdAt) && lead.regionEffective == code)
            lead,
      ];
      return RegionSummary(
        code: code,
        name: name,
        prospects: group.length,
        withRequirement: group
            .where((l) => l.requirementOutcome == 'with_requirement')
            .length,
        withOpportunity: group.where((l) => l.hasOpportunity).length,
        won: group.where((l) => l.status == 'CONVERTED').length,
      );
    }

    return [
      for (final region in chileRegions) row(region.code, region.name),
      row(null, 'Sin región'),
    ];
  }
}
