import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/features/crm/domain/lead_date_range.dart';
import 'package:nereus_app/features/crm/domain/pipeline_fields.dart';

/// Lo que el usuario dejó puesto en el Pipeline: vista, búsqueda, filtros,
/// rango y posición del tablero. Vive fuera de la pantalla para que, al abrir
/// una oportunidad y volver, el Pipeline quede tal como estaba.
@immutable
class PipelineUiState {
  const PipelineUiState({
    this.view = 'kanban',
    this.query = '',
    this.filter = const PipelineFilter(),
    this.range = LeadDateRange.all,
    this.hideClosed = false,
    this.showHidden = false,
    this.kanbanOffset = 0,
  });

  /// Slug de la vista (`kanban`, `indicadores`…).
  final String view;
  final String query;
  final PipelineFilter filter;
  final LeadDateRange range;
  final bool hideClosed;
  final bool showHidden;
  final double kanbanOffset;

  PipelineUiState copyWith({
    String? view,
    String? query,
    PipelineFilter? filter,
    LeadDateRange? range,
    bool? hideClosed,
    bool? showHidden,
    double? kanbanOffset,
  }) => PipelineUiState(
    view: view ?? this.view,
    query: query ?? this.query,
    filter: filter ?? this.filter,
    range: range ?? this.range,
    hideClosed: hideClosed ?? this.hideClosed,
    showHidden: showHidden ?? this.showHidden,
    kanbanOffset: kanbanOffset ?? this.kanbanOffset,
  );
}

class PipelineUi extends Notifier<PipelineUiState> {
  @override
  PipelineUiState build() => const PipelineUiState();

  // ignore: use_setters_to_change_properties
  void save(PipelineUiState next) => state = next;
}

final pipelineUiProvider = NotifierProvider<PipelineUi, PipelineUiState>(
  PipelineUi.new,
);
