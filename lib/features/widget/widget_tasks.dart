import '../../core/providers/providers.dart';
import '../../data/models/ui/ui_models.dart';

List<Task> flattenTasks(TasksState state) {
  final byId = <String, Task>{};
  for (final list in state.groups.values) {
    for (final t in list) {
      byId[t.id] = t;
    }
  }
  for (final t in state.searchResults) {
    byId.putIfAbsent(t.id, () => t);
  }
  return byId.values.toList();
}
