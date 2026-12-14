/// Opens a new task draft with its hierarchy preselected, without saving it.
class TaskCreationRequest {
  const TaskCreationRequest({this.projectId, this.parentTaskId, this.startsAt});

  final String? projectId;
  final String? parentTaskId;
  final DateTime? startsAt;
}
