import 'dart:async';
import 'package:projects_api/projects_api.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:rxdart/rxdart.dart';
import 'get_tasks_with_projects_use_case.dart';
import 'task_filter_config.dart';
import 'task_state.dart';
import 'task_day_schedule.dart';
import 'package:plugin_runtime/owned_streams.dart';

class TasksUiFlags {
  const TasksUiFlags({this.isFormVisible = false, this.isEventMode = false});
  final bool isFormVisible;
  final bool isEventMode;
  TasksUiFlags copyWith({bool? isFormVisible, bool? isEventMode}) =>
      TasksUiFlags(
        isFormVisible: isFormVisible ?? this.isFormVisible,
        isEventMode: isEventMode ?? this.isEventMode,
      );
}

class TasksViewModel {
  TasksViewModel(this._repository, this._useCase, this._projects);
  final TasksApi _repository;
  final GetTasksWithProjectsUseCase _useCase;
  final ProjectsQueries _projects;
  final _states = BehaviorSubject<TaskScreenState>.seeded(const TasksLoading());
  final _flags = BehaviorSubject<TasksUiFlags>.seeded(const TasksUiFlags());
  final _filters = BehaviorSubject<TaskFilterConfig>.seeded(
    TaskFilterConfig(anchorDate: DateTime.now()),
  );
  final _refreshes = PublishSubject<void>();
  final _queries = OwnedStreams();
  final _selected = <Task>[];
  List<Task> get selectedTasks => List.unmodifiable(_selected);
  Stream<TaskScreenState> get state => _states.stream;
  Stream<TasksUiFlags> get uiFlags => _flags.stream;
  TasksUiFlags get currentUiFlags => _flags.value;
  Stream<TaskFilterConfig> get currentFilter => _filters.stream;
  TaskFilterConfig get currentFilterValue => _filters.value;
  TaskWithProject? activeTaskWithProject;
  Task draftTask = Task.blank();
  bool shouldRenderForm = false;
  bool isEventMode = false;
  DateTime? _calendarCreationDate;
  DateTime? _calendarCreationAnchor;

  void selectCalendarCreationDate(DateTime day) {
    if (!_accepting) return;
    _calendarCreationDate = DateTime(day.year, day.month, day.day, 0, 0, 0, 1);
    _calendarCreationAnchor = currentFilterValue.anchorDate;
  }

  StreamSubscription<void>? _subscription;
  bool _initialized = false;
  bool _accepting = true;
  bool get isActive => _accepting;
  bool _disposed = false;
  Future<void> _operations = Future.value();
  Future<void>? _closing;

  void initialize() {
    if (!_accepting) throw StateError('Tasks view model is closed.');
    if (_initialized) return;
    _initialized = true;
    _subscription =
        Rx.combineLatest2<List<TaskWithProject>, TaskFilterConfig, void>(
          _refreshable(_useCase.call),
          _filters.stream,
          _emit,
        ).listen(
          (_) {},
          onError: (Object error) {
            if (!_disposed) {
              _states.add(TasksError('Failed to load tasks: $error'));
            }
          },
        );
  }

  void refresh() {
    if (_accepting) _refreshes.add(null);
  }

  Stream<T> _refreshable<T>(Stream<T> Function() source) => _refreshes.stream
      .map((_) => source())
      .startWith(source())
      .switchMap((stream) => stream);

  Future<T> _enqueue<T>(Future<T> Function() action) {
    if (!_accepting) {
      return Future.error(StateError('Tasks view model is closed.'));
    }
    final result = _operations.then((_) => action());
    _operations = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  void showForm() {
    if (!_accepting) return;
    if (activeTaskWithProject == null && draftTask.startsAt == null) {
      final day = _calendarCreationAnchor == currentFilterValue.anchorDate
          ? _calendarCreationDate ?? currentFilterValue.anchorDate
          : currentFilterValue.anchorDate;
      draftTask = draftTask.copyWith(
        startsAt: Wrapped(DateTime(day.year, day.month, day.day, 0, 0, 0, 1)),
      );
    }
    _openForm();
  }

  void _openForm() {
    shouldRenderForm = true;
    _flags.add(currentUiFlags.copyWith(isFormVisible: true));
  }

  void hideForm() {
    if (!_accepting) return;
    _flags.add(currentUiFlags.copyWith(isFormVisible: false));
    draftTask = Task.blank();
  }

  void disableForm() {
    if (!_accepting) return;
    shouldRenderForm = false;
    activeTaskWithProject = null;
  }

  void toggleEventMode() {
    if (_accepting) {
      _flags.add(
        currentUiFlags.copyWith(isEventMode: !currentUiFlags.isEventMode),
      );
    }
  }

  void updateFilter(TaskFilterConfig Function(TaskFilterConfig) updater) {
    if (_accepting) _filters.add(updater(_filters.value));
  }

  void resetFilters() =>
      updateFilter((old) => TaskFilterConfig(anchorDate: old.anchorDate));

  List<TaskWithProject> _filterTasks(
    List<TaskWithProject> items,
    TaskFilterConfig filter, {
    bool includeUnscheduled = false,
    int bufferDays = 0,
  }) {
    final anchor = filter.anchorDate;
    final periodFrom = switch (filter.period) {
      DatePeriod.day => DateTime(anchor.year, anchor.month, anchor.day),
      DatePeriod.week => DateTime(
        anchor.year,
        anchor.month,
        anchor.day - anchor.weekday + 1,
      ),
      DatePeriod.month => DateTime(anchor.year, anchor.month),
      DatePeriod.year => DateTime(anchor.year),
    };
    final periodUntil = switch (filter.period) {
      DatePeriod.day => DateTime(
        periodFrom.year,
        periodFrom.month,
        periodFrom.day + 1,
      ),
      DatePeriod.week => DateTime(
        periodFrom.year,
        periodFrom.month,
        periodFrom.day + 7,
      ),
      DatePeriod.month => DateTime(periodFrom.year, periodFrom.month + 1),
      DatePeriod.year => DateTime(periodFrom.year + 1),
    };
    final from = DateTime(
      periodFrom.year,
      periodFrom.month,
      periodFrom.day - bufferDays,
    );
    final until = DateTime(
      periodUntil.year,
      periodUntil.month,
      periodUntil.day + bufferDays,
    );
    return items
        .where((item) {
          final task = item.task;
          final start = task.startsAt;
          final end = task.endsAt;
          final last = start != null && end != null && !end.isBefore(start)
              ? end
              : start;
          final matchesDate = task.selectedDates.isNotEmpty
              ? task.selectedDates.any(
                  (d) => !d.isBefore(from) && d.isBefore(until),
                )
              : start == null
              ? includeUnscheduled
              : start.isBefore(until) &&
                    !DateTime(last!.year, last.month, last.day).isBefore(from);
          return matchesDate &&
              (filter.projectIds.isEmpty ||
                  filter.projectIds.contains(task.projectId)) &&
              (filter.tagIds.isEmpty ||
                  task.tags.any((tag) => filter.tagIds.contains(tag.id))) &&
              (filter.showCompleted == null ||
                  task.isCompleted == filter.showCompleted);
        })
        .toList(growable: false);
  }

  void _emit(List<TaskWithProject> tasks, TaskFilterConfig filter) {
    if (_disposed) return;
    final scheduled = <TaskWithProject>[];
    final unscheduled = <TaskWithProject>[];
    for (final item in _filterTasks(tasks, filter, includeUnscheduled: true)) {
      final task = item.task;
      (task.startsAt == null && task.selectedDates.isEmpty
              ? unscheduled
              : scheduled)
          .add(item);
    }
    if (scheduled.isEmpty && unscheduled.isEmpty && _selected.isEmpty) {
      _states.add(const TasksEmpty());
    } else {
      _states.add(
        TasksLoaded(
          tasks: scheduled,
          unscheduledTasks: unscheduled,
          selectedTasks: _selected,
          curTask: scheduled.isEmpty ? null : scheduled.first.task,
        ),
      );
    }
  }

  void clearTaskSelection() {
    if (!_accepting) return;
    _selected.clear();
    _emitSelection();
  }

  void toggleTaskSelection(Task task) {
    if (!_accepting) return;
    _selected.any((item) => item.id == task.id)
        ? _selected.removeWhere((item) => item.id == task.id)
        : _selected.add(task);
    _emitSelection();
  }

  void _emitSelection() {
    if (_states.value case final TasksLoaded current) {
      _states.add(
        TasksLoaded(
          tasks: current.tasks,
          unscheduledTasks: current.unscheduledTasks,
          selectedTasks: _selected,
          curTask: current.curTask,
        ),
      );
    }
  }

  void startEditingTask(TaskWithProject item) {
    if (!_accepting) return;
    activeTaskWithProject = item;
    draftTask = item.task;
  }

  void openTaskInEditor(Task task) {
    if (!_accepting) return;
    startEditingTask(TaskWithProject(task: task));
    showForm();
  }

  void openNewTaskInEditor(TaskCreationRequest request) {
    if (!_accepting) return;
    activeTaskWithProject = null;
    draftTask = Task.blank().copyWith(
      projectId: Wrapped(request.projectId),
      parentTaskId: Wrapped(request.parentTaskId),
      startsAt: Wrapped(request.startsAt),
    );
    _openForm();
  }

  Future<Task?> getTask(String id) => _enqueue(() => _repository.getById(id));
  Stream<List<Task>> watchAllTasks() =>
      _queries.watch(() => _refreshable(_repository.watchTasks));
  Stream<List<Project>> watchProjects() =>
      _queries.watch(() => _refreshable(_projects.watchAllProjects));
  final _calendarTaskStreams =
      <(int, DatePeriod?), Stream<List<TaskWithProject>>>{};
  Stream<List<TaskWithProject>> watchCalendarTasks({
    int bufferDays = 0,
    DatePeriod? period,
  }) {
    if (!_accepting) throw StateError('Tasks view model is closed.');
    RangeError.checkNotNegative(bufferDays, 'bufferDays');
    return _calendarTaskStreams.putIfAbsent(
      (bufferDays, period),
      () => _queries.watch(
        () => Rx.combineLatest2(_refreshable(_useCase.call), _filters.stream, (
          List<TaskWithProject> items,
          TaskFilterConfig filter,
        ) {
          return _filterTasks(
            items,
            period == null ? filter : filter.copyWith(period: period),
            bufferDays: bufferDays,
          );
        }),
      ),
    );
  }

  Future<void> addTask(Task task) => _enqueue(
    () => _repository.addTask(task.copyWith(createdAt: DateTime.now())),
  );
  Future<void> updateTask(Task task) =>
      _enqueue(() => _repository.updateTask(task));
  Future<void> setTaskStatus(String id, TaskStatus status) =>
      _enqueue(() => _repository.setTaskStatus(id, status));
  Future<void> updateTaskFromEditor(Task draft) =>
      _enqueue(() => _saveEditorDraft(draft));

  Future<void> saveAndOpenLinkedTask(Task draft, String linkedId) =>
      _enqueue(() async {
        bool isCurrent() =>
            isActive &&
            currentUiFlags.isFormVisible &&
            activeTaskWithProject?.task.id == draft.id;
        if (!isCurrent()) return;
        final linked = await _repository.getById(linkedId);
        if (linked == null) throw StateError('Связанная задача удалена.');
        if (!isCurrent()) return;
        await _saveEditorDraft(draft, requireExisting: true);
        if (isCurrent()) openTaskInEditor(linked);
      });

  Future<void> _saveEditorDraft(
    Task draft, {
    bool requireExisting = false,
  }) async {
    final current = await _repository.getById(draft.id);
    if (current == null) {
      if (requireExisting) throw StateError('Задача удалена.');
      return;
    }
    await _repository.updateTask(
      current.copyWith(
        title: draft.title,
        description: draft.description,
        projectId: Wrapped(draft.projectId),
        startsAt: Wrapped(draft.startsAt),
        endsAt: Wrapped(draft.endsAt),
        selectedDates: draft.selectedDates,
        timerSeconds: draft.timerSeconds,
        dueDate: Wrapped(draft.dueDate),
        status: draft.status,
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> scheduleTask(String id, DateTime? startsAt, DateTime? endsAt) =>
      _enqueue(() async {
        final commands = _repository;
        if (commands is TaskScheduleCommands) {
          await (commands as TaskScheduleCommands).setTaskSchedule(
            id,
            startsAt,
            endsAt,
          );
          return;
        }
        final current = await _repository.getById(id);
        if (current == null ||
            (current.startsAt == startsAt && current.endsAt == endsAt)) {
          return;
        }
        await _repository.updateTask(
          current.copyWith(
            startsAt: Wrapped(startsAt),
            endsAt: Wrapped(endsAt),
            updatedAt: DateTime.now(),
          ),
        );
      });

  Future<void> moveTaskToDay(
    String id,
    DateTime sourceDay,
    DateTime targetDay,
  ) => _enqueue(() async {
    final current = await _repository.getById(id);
    final start = current?.startsAt;
    if (current == null || (start == null && current.selectedDates.isEmpty))
      return;
    final moved = moveTaskScheduleToDay(current, sourceDay, targetDay);
    if (moved.startsAt == current.startsAt && current.selectedDates.isEmpty)
      return;
    await _repository.updateTask(moved.copyWith(updatedAt: DateTime.now()));
  });

  Future<void> makeTaskDateOnly(String id, DateTime day) => _enqueue(() async {
    final current = await _repository.getById(id);
    if (current == null) return;
    await _repository.updateTask(
      current.copyWith(
        startsAt: Wrapped(DateTime(day.year, day.month, day.day, 0, 0, 0, 1)),
        endsAt: const Wrapped(null),
        updatedAt: DateTime.now(),
      ),
    );
  });

  Future<void> moveTaskUnder(String id, String parentId) =>
      _enqueue(() => _repository.moveTaskUnder(id, parentId));

  Future<void> replaceTaskSequenceLink(
    String id,
    TaskSequenceDirection direction, {
    required String? oldTaskId,
    required String? newTaskId,
    String? newTaskTitle,
  }) => _enqueue(() {
    if (activeTaskWithProject?.task.id != id || !currentUiFlags.isFormVisible) {
      throw StateError('Редактор задачи закрыт.');
    }
    return _repository.replaceTaskSequenceLink(
      id,
      direction,
      oldTaskId: oldTaskId,
      newTaskId: newTaskId,
      newTaskTitle: newTaskTitle,
    );
  });

  Future<void> rescheduleTask(
    String id, {
    int? startMinutes,
    int? durationMinutes,
    DateTime? newDate,
  }) => _enqueue(() async {
    final current = await _repository.getById(id);
    final currentStart = current?.startsAt;
    if (current == null || currentStart == null) return;
    final reference = newDate ?? currentStart;
    final startsAt = startMinutes == null && newDate == null
        ? currentStart
        : DateTime(
            reference.year,
            reference.month,
            reference.day,
            startMinutes == null ? currentStart.hour : startMinutes ~/ 60,
            startMinutes == null ? currentStart.minute : startMinutes % 60,
          );
    await _repository.updateTask(
      current.copyWith(
        startsAt: Wrapped(startsAt),
        endsAt: Wrapped(
          startsAt.add(
            Duration(minutes: durationMinutes ?? current.duration.inMinutes),
          ),
        ),
        updatedAt: DateTime.now(),
      ),
    );
  });

  Future<void> toggleTask(Task task) => setTaskStatus(
    task.id,
    task.isCompleted ? TaskStatus.inProgress : TaskStatus.done,
  );
  Future<void> deleteTask(String id) =>
      _enqueue(() => _repository.deleteTask(id));
  Future<void> deleteSelectedTask() {
    final targets = selectedTasks;
    return _enqueue(() async {
      for (final task in targets) {
        await _repository.deleteTask(task.id);
      }
    });
  }

  Future<void> markSelectedAsDone() {
    final targets = selectedTasks;
    return _enqueue(() async {
      for (final task in targets) {
        await _repository.setTaskStatus(task.id, TaskStatus.done);
      }
    });
  }

  void stopAccepting() {
    _accepting = false;
    _queries.stopAccepting();
  }

  Future<void> dispose() => _closing ??= _dispose();
  Future<void> _dispose() async {
    stopAccepting();
    await _operations;
    _disposed = true;
    try {
      await _subscription?.cancel();
    } finally {
      await Future.wait([
        _queries.close(),
        _states.close(),
        _flags.close(),
        _filters.close(),
        _refreshes.close(),
      ]);
    }
  }
}
