import 'package:nereus_app/features/crm/domain/crm_models.dart';

/// Los cambios de etapa son historial: el API los deja sin completar.
bool followUpIsDone(FollowUpItem item) =>
    item.isCompleted || item.activityType == 'STAGE_CHANGE';

({List<FollowUpItem> scheduled, List<FollowUpItem> done}) groupFollowUps(
  List<FollowUpItem> items,
) {
  final scheduled = [
    for (final item in items)
      if (!followUpIsDone(item)) item,
  ]..sort((a, b) => _compare(a.scheduledAt, b.scheduledAt));
  final done = [
    for (final item in items)
      if (followUpIsDone(item)) item,
  ]..sort((a, b) => _compare(_doneAt(b), _doneAt(a), missingLast: false));
  return (scheduled: scheduled, done: done);
}

DateTime? _doneAt(FollowUpItem item) =>
    item.completedAt ?? item.createdAt ?? item.scheduledAt;

/// Sin fecha va al final en ambos órdenes.
int _compare(DateTime? a, DateTime? b, {bool missingLast = true}) {
  if (a == null && b == null) return 0;
  if (a == null) return missingLast ? 1 : -1;
  if (b == null) return missingLast ? -1 : 1;
  return a.compareTo(b);
}
