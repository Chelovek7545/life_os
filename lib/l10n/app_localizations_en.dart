// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get themeSaveError =>
      'Couldn\'t save the theme. The last saved theme has been restored.';

  @override
  String get appTheme => 'App theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeSystemHelp => 'Follow device settings';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get accentColor => 'Accent color';

  @override
  String get accentColorHelp =>
      'Changes apply immediately and are saved. Interface shades adapt for readability.';

  @override
  String get accentCustomColor => 'Custom color';

  @override
  String get accentPreview => 'Preview';

  @override
  String get accentReset => 'Reset to orange';

  @override
  String get accentSaveError =>
      'Couldn\'t save the color. The last saved color has been restored.';

  @override
  String get accentOrange => 'Orange';

  @override
  String get accentBlue => 'Blue';

  @override
  String get accentViolet => 'Violet';

  @override
  String get accentGreen => 'Green';

  @override
  String get accentCyan => 'Cyan';

  @override
  String get accentRose => 'Rose';

  @override
  String get accentAmber => 'Amber';

  @override
  String get noteChooseNoteLink => 'Link to note';

  @override
  String get noteChooseFileLink => 'Link to file';

  @override
  String get notePickDeviceFile => 'Choose from device';

  @override
  String get noteLocalLinksEmpty => 'No matches';

  @override
  String get noteLinkSavedTab => 'Saved';

  @override
  String get noteLinkQuick => 'Quick';

  @override
  String get noteLinkOpenError => 'Could not open the link';

  @override
  String get noteSavedLinkUnavailable => 'Saved link unavailable';

  @override
  String get noteSharedLinkHint =>
      'The title and URL are shared. Changes appear in every note referencing this link.';

  @override
  String get noteSavedLinks => 'Saved links';

  @override
  String get noteSaveLinkToLibrary => 'Save to Links';

  @override
  String get noteLinkAlreadySaved => 'Already in saved links';

  @override
  String get noteLinkSaved => 'Link saved to Links';

  @override
  String get noteNoMatchingLinks => 'No matching links';

  @override
  String get noteInvalidAddress => 'Enter a link address or file path';

  @override
  String get noteTextStyle => 'Text style';

  @override
  String get noteParagraph => 'Text';

  @override
  String noteHeading(int level) {
    return 'Heading $level';
  }

  @override
  String get noteBold => 'Bold';

  @override
  String get noteItalic => 'Italic';

  @override
  String get noteUnderline => 'Underline';

  @override
  String get noteStrike => 'Strikethrough';

  @override
  String get noteInlineCode => 'Inline code';

  @override
  String get noteCodeBlock => 'Code block';

  @override
  String get noteBulletList => 'Bulleted list';

  @override
  String get noteNumberedList => 'Numbered list';

  @override
  String get noteTaskList => 'Task list';

  @override
  String get noteQuote => 'Quote';

  @override
  String get noteInsertLink => 'Insert link';

  @override
  String get noteInsertImage => 'Insert image';

  @override
  String get noteInsertTable => 'Insert table';

  @override
  String get noteInsertWidget => 'Insert widget';

  @override
  String get noteWidgetCounter => 'Counter';

  @override
  String get noteWidgetCard => 'Water tracker';

  @override
  String get noteWidgetExpenses => 'Expense log';

  @override
  String get noteWidgetLinked => 'Linked widgets';

  @override
  String get noteWidgetSource => 'Source';

  @override
  String get noteWidgetUses => 'Shared data';

  @override
  String get noteWidgetExportLinks => 'Save .widget with source references';

  @override
  String get noteWidgetCopyLinks => 'Copy YAML with source references';

  @override
  String get noteWidgetNoEntries => 'No entries yet';

  @override
  String get noteWidgetSearch => 'Search list';

  @override
  String get noteWidgetPreviousPoint => 'Previous point';

  @override
  String get noteWidgetNextPoint => 'Next point';

  @override
  String get noteWidgetSort => 'Sort list';

  @override
  String get noteWidgetDefaultOrder => 'Default order';

  @override
  String get noteWidgetAsc => 'Ascending';

  @override
  String get noteWidgetDesc => 'Descending';

  @override
  String get noteWidgetNoMatches => 'No matches';

  @override
  String get noteWidgetNoData => 'No data';

  @override
  String get noteWidgetBlank => 'No value';

  @override
  String get noteWidgetOtherGroups => 'Other groups';

  @override
  String get noteWidgetInvalidShares =>
      'Shares require nonnegative values with a positive total.';

  @override
  String get noteWidgetMore => 'Show more';

  @override
  String get noteWidgetDeleteEntry => 'Delete this entry?';

  @override
  String get noteWidgetRequired => 'Fill in this field';

  @override
  String get noteWidgetNumber => 'Enter a number';

  @override
  String get noteWidgetInteger => 'Enter a whole number';

  @override
  String get noteWidgetDate => 'Enter a date as YYYY-MM-DD';

  @override
  String get noteWidgetFull => 'Entry limit reached';

  @override
  String get noteWidgetStale => 'The card changed. Reopen the form.';

  @override
  String get noteWidgetTooLarge =>
      'The widget is too large. Shorten the text or move some entries.';

  @override
  String get noteWidgetImport => 'From .widget file';

  @override
  String noteWidgetInvalid(String field) {
    return 'Check the widget source. $field';
  }

  @override
  String get noteWidgetFileError => 'Could not read the UTF-8 .widget file.';

  @override
  String get noteWidgetCopy => 'Copy YAML with current values';

  @override
  String get noteWidgetCopied => 'Widget YAML copied';

  @override
  String get noteWidgetExport => 'Save .widget with current values';

  @override
  String get noteWidgetExported => 'Saved .widget file';

  @override
  String get noteWidgetShareError => 'Could not copy or save the widget.';

  @override
  String get noteUndo => 'Undo';

  @override
  String get noteRedo => 'Redo';

  @override
  String get noteLinkAddress => 'Link address';

  @override
  String get noteImageAddress => 'Image address or path';

  @override
  String get noteLinkLabel => 'Label';

  @override
  String noteColumn(int number) {
    return 'Column $number';
  }

  @override
  String get noteFormatBodyOnly => 'Formatting applies to the note body.';

  @override
  String get noteTagsLabel => 'Tags';

  @override
  String get noteAllTags => 'All tags';

  @override
  String get notePropertiesTitle => 'Properties';

  @override
  String get noteCreatedLabel => 'Created';

  @override
  String get noteModifiedLabel => 'Modified';

  @override
  String get noteProjectLoading => 'Loading…';

  @override
  String get noteProjectUnavailable => 'Project unavailable';

  @override
  String get removeFromNote => 'Remove from note';

  @override
  String get noteAddTags => 'Add tags';

  @override
  String get noteLinkProject => 'Link project';

  @override
  String noteMissingProject(String id) {
    return 'Unavailable project ($id)';
  }

  @override
  String get noteProjectsLoadError => 'Unable to load projects';

  @override
  String noteYamlError(String details) {
    return 'Invalid YAML properties. Edit the source: $details';
  }

  @override
  String get projectNoLinkedNotes =>
      'No linked notes yet. Add this project in a note\'s properties in Library.';

  @override
  String get navPulse => 'PULSE';

  @override
  String get navWorkspace => 'WORKSPACE';

  @override
  String get navTasks => 'TASKS';

  @override
  String get navProjects => 'PROJECTS';

  @override
  String get navLibrary => 'LIBRARY';

  @override
  String get settings => 'Settings';

  @override
  String get generalSettings => 'General';

  @override
  String get darkTheme => 'Dark theme';

  @override
  String get darkThemeHelp => 'Use dark appearance';

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationsHelp => 'Receive push notifications';

  @override
  String get preferences => 'Preferences';

  @override
  String get appLanguage => 'App language';

  @override
  String get systemLanguage => 'System default';

  @override
  String get languageSaveError => 'Could not save the app language. Try again.';

  @override
  String get blurEffect => 'Blur effect';

  @override
  String get blurEffectHelp => 'Blur the background behind translucent panels';

  @override
  String get aboutSystem => 'About';

  @override
  String get aboutApp => 'About the app';

  @override
  String get githubRepository => 'Source code on GitHub';

  @override
  String get githubOpenError =>
      'Could not open GitHub. Copy the link and open it in your browser.';

  @override
  String get graphSettings => 'Graph';

  @override
  String get databaseSettings => 'Database';

  @override
  String get obsidianSettings => 'Obsidian Integration';

  @override
  String get obsidianVaultPath => 'Obsidian vault path';

  @override
  String get syncSettings => 'Local sync';

  @override
  String get startupFailed => 'Could not start Pulse';

  @override
  String get startupDatabaseUnavailable => 'Could not open the Pulse database.';

  @override
  String get databaseInaccessible => 'The database file is unavailable';

  @override
  String get databaseInvalidPath => 'Choose a local SQLite file';

  @override
  String get databaseNewerVersion =>
      'This database requires a newer version of Pulse';

  @override
  String get databaseInvalidFile =>
      'The selected file does not contain a Pulse database';

  @override
  String get selectDatabaseFile => 'Choose database file';

  @override
  String get openFile => 'Open';

  @override
  String get retry => 'Retry';

  @override
  String get startingApp => 'Starting…';

  @override
  String get newTask => 'New task';

  @override
  String get createSubtask => 'Create subtask';

  @override
  String get editTask => 'Edit task';

  @override
  String get taskTitle => 'Task title';

  @override
  String get save => 'Save';

  @override
  String get taskDescription => 'Description';

  @override
  String get taskSetDay => 'Set day';

  @override
  String get taskSetStartTime => 'Set start time';

  @override
  String get taskSetEndTime => 'Set end time';

  @override
  String get taskStartsAt => 'Starts at';

  @override
  String get taskEndsAt => 'Ends at';

  @override
  String get taskNoDate => 'No date';

  @override
  String get time => 'Time';

  @override
  String get taskStatus => 'Status';

  @override
  String get taskStatusInbox => 'Inbox';

  @override
  String get taskStatusToDo => 'To do';

  @override
  String get taskStatusInProgress => 'In progress';

  @override
  String get taskStatusDone => 'Done';

  @override
  String get projects => 'Projects';

  @override
  String get chooseProject => 'Choose project';

  @override
  String get noProject => 'No project';

  @override
  String get taskDueDate => 'Due date';

  @override
  String get choose => 'Choose';

  @override
  String get deleteTask => 'Delete task';

  @override
  String get taskSaveError => 'Could not save changes. Try again.';

  @override
  String get taskMoveError => 'Could not move the task';

  @override
  String get taskStatusError => 'Could not update the task status';

  @override
  String get taskLoadError => 'Could not load tasks';

  @override
  String get refreshTasks => 'Refresh task list';

  @override
  String get unscheduledTasks => 'Unscheduled tasks';

  @override
  String get hideUnscheduledTasks => 'Hide unscheduled tasks';

  @override
  String get dropToUnschedule => 'Drop to unschedule';

  @override
  String get hideTasksWithoutTime => 'Hide tasks without a time';

  @override
  String get showTasksWithoutTime => 'Show tasks without a time';

  @override
  String get verticalWeekDays => 'Stack days vertically';

  @override
  String get horizontalWeekDays => 'Arrange days side by side';

  @override
  String get taskListView => 'List';

  @override
  String get taskCalendarView => 'Calendar';

  @override
  String get taskTimeBlock => 'Time block';

  @override
  String get taskDurationDragHint => 'Drag across days to create a task';

  @override
  String get taskNoDuration => 'No duration tasks';

  @override
  String get taskTypeAll => 'All';

  @override
  String get taskTypeOnce => 'One-off';

  @override
  String get taskTypeFixed => 'Fixed time';

  @override
  String get taskTypeDuration => 'Duration';

  @override
  String get taskTypeMulti => 'Multi-day';

  @override
  String taskMoreOnDay(Object count) {
    return '+$count more';
  }

  @override
  String get taskMinutesLabel => 'Duration in minutes';

  @override
  String taskProgressLabel(Object done, Object total) {
    return '$done of $total done';
  }

  @override
  String taskPlanned(Object time) {
    return 'Planned $time';
  }

  @override
  String get taskKanbanView => 'Kanban';

  @override
  String get kanbanFilters => 'Kanban filters';

  @override
  String get kanbanShowUndatedTasks => 'Show tasks without a date';

  @override
  String get addTask => 'Create task';

  @override
  String get noTasks => 'No tasks';

  @override
  String get dayView => 'Day';

  @override
  String get weekView => 'Week';

  @override
  String get monthView => 'Month';

  @override
  String get previousDay => 'Previous day';

  @override
  String get nextDay => 'Next day';

  @override
  String get today => 'Today';

  @override
  String get hierarchy => 'Hierarchy';

  @override
  String get clearSelection => 'Clear selection';

  @override
  String get delete => 'Delete';

  @override
  String get markDone => 'Mark done';

  @override
  String taskDateRange(String start, String end) {
    return 'Date range: $start – $end';
  }

  @override
  String workspaceArea(int number, String label) {
    return 'Pane $number · $label';
  }

  @override
  String get layoutEdit => 'Edit';

  @override
  String get layoutDone => 'Done';

  @override
  String get pulseWidgetLibrary => 'Widget library';

  @override
  String get pulseBoardLayouts => 'Pulse layouts';

  @override
  String get pulseBoardOverview => 'Overview';

  @override
  String get pulseBoardDaily => 'Daily plan';

  @override
  String get pulseBoardSaveCopy => 'Save layout as…';

  @override
  String get pulseBoardLayoutName => 'Layout name';

  @override
  String get pulseBoardDuplicateName =>
      'A layout with this name already exists';

  @override
  String get pulseBoardSaveError => 'Could not save the Pulse layout';

  @override
  String get pulseBoardHelp =>
      'Drag a widget by its title to move it, or drag an edge to resize it.';

  @override
  String get pulseBoardAlreadyAdded => 'On the board';

  @override
  String get pulseBoardNoSpace => 'No space on the board';

  @override
  String get pulseBoardAddWidget => 'Add widget';

  @override
  String get pulseBoardRemoveWidget => 'Remove widget from the board';

  @override
  String get pulseBoardSwap => 'Swap widgets';

  @override
  String get pulseBoardBlocked => 'Widgets cannot overlap';

  @override
  String get pulseMorning => 'Good Morning!';

  @override
  String pulseMorningWithName(String name) {
    return 'Good Morning, $name!';
  }

  @override
  String get pulseGreeting => 'Good Day!';

  @override
  String pulseGreetingWithName(String name) {
    return 'Good Day, $name!';
  }

  @override
  String get pulseEvening => 'Good Evening!';

  @override
  String pulseEveningWithName(String name) {
    return 'Good Evening, $name!';
  }

  @override
  String get pulseNight => 'Good Night!';

  @override
  String pulseNightWithName(String name) {
    return 'Good Night, $name!';
  }

  @override
  String get personalization => 'Personalization';

  @override
  String get welcomeSkip => 'Skip';

  @override
  String get welcomeStart => 'Get started';

  @override
  String get welcomeName => 'What should we call you?';

  @override
  String get welcomeNameHint => 'Name or nickname';

  @override
  String get welcomeHelp => 'You can change everything in Settings';

  @override
  String get welcomeLayout => 'Pulse layout';

  @override
  String get welcomeCurrent => 'Current';

  @override
  String get welcomeReplace => 'Replace the current layout?';

  @override
  String get welcomeReplaceHelp =>
      'The widget positions will change for all screen sizes. Saved copies will still be available.';

  @override
  String get welcomeReplaceAction => 'Replace';

  @override
  String get welcomeSaveError =>
      'Could not save your settings. Please try again.';

  @override
  String get pulseFocusNow => 'Focus now';

  @override
  String get pulseFocusEmpty => 'No task in focus';

  @override
  String get pulseWeek => '7 days';

  @override
  String get pulseMonth => '30 days';

  @override
  String get pulseYear => 'Year';

  @override
  String get pulseTasksDone => 'Tasks completed';

  @override
  String get pulseAverageRate => 'Average pace';

  @override
  String pulsePerDay(String value) {
    return '$value / day';
  }

  @override
  String pulseMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get workspaceEditHelp =>
      'Choose content in the pane header. Use the ⋮ menu to split or close the pane. Drag dividers to resize.';

  @override
  String get workspacePaneSize => 'Pane size';

  @override
  String get workspacePaneActions => 'Pane actions';

  @override
  String get workspaceSplitHorizontal => 'Split horizontally';

  @override
  String get workspaceSplitVertical => 'Split vertically';

  @override
  String get workspaceRestoreLayout => 'Restore layout';

  @override
  String get workspaceMaximizePane => 'Maximize pane';

  @override
  String get workspaceClosePane => 'Close pane';

  @override
  String get workspaceProjectTasks => 'Tasks by project';

  @override
  String get tasks => 'Tasks';

  @override
  String get habits => 'Habits';

  @override
  String get statistics => 'Stats';

  @override
  String get spheres => 'Spheres';

  @override
  String get workspaceDayCalendar => 'Day calendar';

  @override
  String get taskUpdateError => 'Could not update the task';

  @override
  String get workspaceSaveError => 'Could not save the workspace layout';

  @override
  String get workspaceRestoreError =>
      'Could not restore the saved layout. The default layout is open.';

  @override
  String get workspaceCloseError => 'Could not release the pane’s resources';

  @override
  String get apply => 'Apply';

  @override
  String get cancel => 'Cancel';

  @override
  String get projectTaskDateRange => 'Task date range';

  @override
  String get dateRangeStart => 'Start date';

  @override
  String get dateRangeEnd => 'End date';

  @override
  String get projectTasksLoadError => 'Could not load project tasks';

  @override
  String chooseProjects(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Choose projects ($countString)';
  }

  @override
  String get allDates => 'All dates';

  @override
  String get clearDateRange => 'Clear date range';

  @override
  String get selectProjectsPrompt => 'Choose which projects to show';

  @override
  String get panelProjects => 'Projects in this pane';

  @override
  String get searchProjects => 'Search projects';

  @override
  String get allProjects => 'All projects';

  @override
  String get includeNewProjects => 'Include new projects';

  @override
  String get noProjects => 'No projects yet';

  @override
  String get hierarchyLoadError => 'Could not load the hierarchy';

  @override
  String get taskParentError => 'Could not change the task’s parent';

  @override
  String get calendarLoadError => 'Could not load the calendar';

  @override
  String get incompleteTasks => 'Incomplete';

  @override
  String get all => 'All';

  @override
  String get completedTasks => 'Completed';

  @override
  String get noTasksOnSelectedDay => 'No tasks on the selected day';

  @override
  String get unscheduled => 'Unscheduled';

  @override
  String get tasksForDay => 'Tasks for the day';

  @override
  String get reopenTask => 'Reopen task';

  @override
  String get noUnscheduledTasks => 'No unscheduled tasks';

  @override
  String get previousWeek => 'Previous week';

  @override
  String get nextWeek => 'Next week';

  @override
  String get thisWeek => 'This week';

  @override
  String get zoomIn => 'Zoom in';

  @override
  String get zoomOut => 'Zoom out';

  @override
  String get hideUnscheduledPanel => 'Hide unscheduled panel';

  @override
  String get showUnscheduledTasks => 'Show unscheduled tasks';

  @override
  String get habitsLoadError => 'Could not load habits';

  @override
  String get noHabitsToday => 'No habits today';

  @override
  String get editHabits => 'Edit habits';

  @override
  String get habitMap => 'Habit map';

  @override
  String get noHabits => 'No habits yet';

  @override
  String get habitMapHelp => 'Tap a day to mark or unmark it';

  @override
  String get closeHabitMap => 'Close habit map';

  @override
  String habitCompletedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '$count day',
    );
    return '$_temp0';
  }

  @override
  String habitTodayDate(String date) {
    return 'Today, $date';
  }

  @override
  String get habitEveryDay => 'Every day';

  @override
  String get habitWeekdays => 'Weekdays';

  @override
  String get habitWeekends => 'Weekends';

  @override
  String get habitUnlimited => 'Ongoing';

  @override
  String habitWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks',
      one: '$count week',
    );
    return '$_temp0';
  }

  @override
  String get habitMorning => 'Morning';

  @override
  String get habitAfternoon => 'Afternoon';

  @override
  String get habitEvening => 'Evening';

  @override
  String get habitAnytime => 'Anytime';

  @override
  String get habitExactTime => 'Specific time';

  @override
  String get habitSkip => 'Skip';

  @override
  String get habitUndoSkip => 'Undo skip';

  @override
  String get habitDone => 'Mark complete';

  @override
  String get habitUndoDone => 'Mark incomplete';

  @override
  String get newHabit => 'New habit';

  @override
  String get editHabit => 'Edit habit';

  @override
  String get deleteHabit => 'Delete habit';

  @override
  String get habitTitle => 'Habit name';

  @override
  String get habitWhen => 'When';

  @override
  String get habitCustomDays => 'Custom days';

  @override
  String get habitDaysOfWeek => 'Days of the week';

  @override
  String get habitDaySchedule => 'Day schedule';

  @override
  String get habitDuration => 'Duration';

  @override
  String get habitReminder => 'Reminder';

  @override
  String get habitIcon => 'Icon';

  @override
  String get habitColor => 'Color';

  @override
  String get habitIconCheck => 'Check mark';

  @override
  String get habitIconWorkout => 'Workout';

  @override
  String get habitIconRun => 'Running';

  @override
  String get habitIconMedicine => 'Medicine';

  @override
  String get habitIconFood => 'Food';

  @override
  String get habitIconReading => 'Reading';

  @override
  String get habitIconMeditation => 'Meditation';

  @override
  String get habitIconPlant => 'Plant';

  @override
  String get habitIconSleep => 'Sleep';

  @override
  String get habitIconWater => 'Water';

  @override
  String get habitIconMood => 'Mood';

  @override
  String get habitIconStudy => 'Study';

  @override
  String get habitIconComputer => 'Computer';

  @override
  String get habitIconDrink => 'Drink';

  @override
  String get habitIconFinance => 'Finance';

  @override
  String get habitColorOrange => 'Orange';

  @override
  String get habitColorLavender => 'Lavender';

  @override
  String get habitColorLightBlue => 'Light blue';

  @override
  String get habitColorGreen => 'Green';

  @override
  String get habitColorPink => 'Pink';

  @override
  String get habitColorYellow => 'Yellow';

  @override
  String get habitColorCoral => 'Coral';

  @override
  String get habitColorTurquoise => 'Turquoise';

  @override
  String get statsNow => 'Now';

  @override
  String get noTasksToday => 'No tasks today';

  @override
  String get statsWeeklyCompleted => 'Completed in 7 days';

  @override
  String statsDailyAverage(num average) {
    final intl.NumberFormat averageNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String averageString = averageNumberFormat.format(average);

    return 'Avg: $averageString/day';
  }

  @override
  String get newSphere => 'New sphere';

  @override
  String sphereCreated(String date) {
    return 'Created $date';
  }

  @override
  String get sphereActions => 'Sphere actions';

  @override
  String deleteSphereTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get deleteSphereDescription =>
      'Goals will be detached from this sphere. Goals, projects, tasks, and canvases will be kept.';

  @override
  String get deleteSphereError => 'Could not delete the sphere.';

  @override
  String get deleteSphere => 'Delete sphere';

  @override
  String get noSpheres => 'No life spheres';

  @override
  String get createFirstSphere => 'Create your first sphere';

  @override
  String get createSphere => 'Create sphere';

  @override
  String get sphereNameHint => 'Name (for example: Work, Family, Health)';

  @override
  String get create => 'Create';

  @override
  String sphereNodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nodes',
      one: '$count node',
      zero: 'Empty',
    );
    return '$_temp0';
  }

  @override
  String get graphSphere => 'Sphere';

  @override
  String get graphGoal => 'Goal';

  @override
  String get graphProject => 'Project';

  @override
  String get graphTask => 'Task';

  @override
  String get graphNote => 'Note';

  @override
  String get graphCard => 'Card';

  @override
  String get graphGroup => 'Group';

  @override
  String canvasCardCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards',
      one: '$count card',
    );
    return '$_temp0';
  }

  @override
  String get addCard => 'Add card';

  @override
  String get searchByName => 'Search by name';

  @override
  String get noAvailableCards => 'No available cards';

  @override
  String get close => 'Close';

  @override
  String get canvases => 'Canvases';

  @override
  String get allCanvases => 'All canvases';

  @override
  String get canvasFromStructure => 'From structure';

  @override
  String get freeCanvases => 'Blank canvases';

  @override
  String get recentCanvasesFirst => 'Most recent first';

  @override
  String get sortCanvasesByName => 'By name';

  @override
  String get retryCanvases => 'Retry loading canvases';

  @override
  String get noCanvases => 'No canvases yet';

  @override
  String get noMatchingCanvases => 'No matching canvases';

  @override
  String get noCanvasesHelp =>
      'Start with a blank canvas or choose a structure to import.';

  @override
  String get noMatchingCanvasesHelp => 'Change the search or filter.';

  @override
  String get canvasActions => 'Canvas actions';

  @override
  String get openCanvas => 'Open canvas';

  @override
  String get deleteCanvas => 'Delete canvas';

  @override
  String get newCanvas => 'New canvas';

  @override
  String get currentCanvas => 'Current canvas';

  @override
  String deleteCanvasTitle(String name) {
    return 'Delete canvas “$name”?';
  }

  @override
  String get deleteCanvasDescription =>
      'The canvas, its layout, and stickers will be deleted. Tasks, projects, goals, spheres, and Markdown files will be kept.';

  @override
  String get deleteCanvasError => 'Could not delete the canvas.';

  @override
  String openCanvasError(String details) {
    return 'Could not open the canvas. $details';
  }

  @override
  String get searchCanvases => 'Search canvases';

  @override
  String canvasFilterTooltip(String label) {
    return 'Filter: $label';
  }

  @override
  String canvasSortTooltip(String label) {
    return 'Sort: $label';
  }

  @override
  String relatedCanvasesTitle(String name) {
    return 'Canvases · $name';
  }

  @override
  String get appearsInTasks => 'Appears in Tasks';

  @override
  String get appearsInProjects => 'Appears in Projects';

  @override
  String get addFromList => 'Add from list';

  @override
  String get existingCanvasKinds => 'Sphere, goal, project, or task';

  @override
  String get addGraphNote => 'Add note';

  @override
  String get stickerOrMarkdown => 'Sticker or Markdown';

  @override
  String get createFrame => 'Create frame';

  @override
  String get addToCanvas => 'Add to canvas';

  @override
  String get createProject => 'Create project';

  @override
  String get canvasStructureLoadError => 'Could not load the structure.';

  @override
  String get canvasChooseStart => 'Choose where to start';

  @override
  String get name => 'Name';

  @override
  String get canvasNameExample => 'For example, Ideas for the month';

  @override
  String get createCanvas => 'Create canvas';

  @override
  String get blankCanvas => 'Blank canvas';

  @override
  String get blankCanvasHelp => 'Add cards manually';

  @override
  String get canvasImportHelp => 'Choose branches to import';

  @override
  String get source => 'Source';

  @override
  String get canvasEmptySourceHelp =>
      'Create a sphere, goal, or project to import its structure.';

  @override
  String get canvasSourceKinds => 'Sphere, goal, or project';

  @override
  String get canvasItemsToAdd => 'What to add';

  @override
  String get expand => 'Expand';

  @override
  String get collapse => 'Collapse';

  @override
  String get preview => 'Preview';

  @override
  String createCanvasError(String details) {
    return 'Could not create the canvas. $details';
  }

  @override
  String canvasWillAdd(String cards) {
    return 'Will add: $cards';
  }

  @override
  String get switchCanvas => 'Switch canvas';

  @override
  String get graphTaskOpen => 'Open';

  @override
  String get graphTaskNotStarted => 'Not started';

  @override
  String get graphTaskDone => 'Completed';

  @override
  String get canvasNotes => 'Canvas notes';

  @override
  String get searchCanvas => 'Search canvas';

  @override
  String get searchNotes => 'Search notes';

  @override
  String get titleOrText => 'Title or text';

  @override
  String get nothingFound => 'No results found';

  @override
  String get canvasFilters => 'Canvas filters';

  @override
  String get addCanvasImage => 'Add photo';

  @override
  String get addCanvasSpreadsheet => 'Add spreadsheet';

  @override
  String get invalidCanvasData => 'Invalid data';

  @override
  String get unsupportedCanvasCard => 'Unsupported card';

  @override
  String get otherCanvasFiles => 'Other files';

  @override
  String get dropFilesOnCanvas => 'Drop files to add them to the canvas';

  @override
  String get filesFromLibrary => 'Files from Library';

  @override
  String get canvasFiles => 'Canvas files';

  @override
  String get canvasImages => 'Photos';

  @override
  String get canvasSpreadsheets => 'Spreadsheets';

  @override
  String get allFiles => 'All files';

  @override
  String get searchFiles => 'Find a file';

  @override
  String get noCanvasFiles =>
      'Add a photo or Excel file to a canvas. Its copy will appear here.';

  @override
  String get noFilesFound => 'No files found';

  @override
  String get openCanvasFile => 'Open file';

  @override
  String get attachmentPreviewError =>
      'Could not display this file. Check that it is available and valid.';

  @override
  String get emptySpreadsheet => 'This workbook has no sheets';

  @override
  String get cardTypes => 'Card types';

  @override
  String get taskStatuses => 'Task statuses';

  @override
  String get taskTags => 'Task tags';

  @override
  String get reset => 'Reset';

  @override
  String get displaySettings => 'Display settings';

  @override
  String canvasFocusZoomPercent(int percent) {
    return 'Focus zoom · $percent%';
  }

  @override
  String get canvasFocusZoomHelp =>
      'Used for search and new cards. Large cards are fitted to the screen.';

  @override
  String get saveCanvasDisplaySettings => 'Save settings in .canvas';

  @override
  String get saveCanvasDisplaySettingsHelp =>
      'Restore this canvas’s display settings, filters, camera position and zoom when opened and sync them with the file. Turn off to remove them from the file without changing the current view.';

  @override
  String get straightConnections => 'Straight connections';

  @override
  String get grid => 'Grid';

  @override
  String get animations => 'Animations';

  @override
  String get cardLabels => 'Card labels';

  @override
  String get cardDetails => 'Card details';

  @override
  String get canvasPassiveCards => 'Optimization · passive cards';

  @override
  String get canvasExperimentalEngine => 'Engine 2 · experimental';

  @override
  String get canvasExperimentalEngineHelp =>
      'Draws cards together, including selected cards. Turn off to restore your previous card mode.';

  @override
  String get canvasPassiveCardsHelp =>
      'Simpler styling for unselected cards on large boards. Selecting a card restores its regular appearance. Text and details remain visible.';

  @override
  String get projectTaskProgress => 'Task progress in projects';

  @override
  String get goalTaskProgress => 'Task progress in goals';

  @override
  String get centerTaskWhenEditing => 'Center task when editing';

  @override
  String get resetSavedSizes => 'Reset saved sizes';

  @override
  String nodeSizePercent(int percent) {
    return 'Node size · $percent%';
  }

  @override
  String get closeEditor => 'Close editor';

  @override
  String get saving => 'Saving';

  @override
  String get graphArrangeError => 'Could not arrange the graph.';

  @override
  String get graphResetSizesError => 'Could not reset node sizes.';

  @override
  String get reloadCanvasTitle => 'Reload canvas?';

  @override
  String get reloadCanvasBody =>
      'If there is a conflict, Pulse edits will be saved in a separate copy. The graph will reload from the main file.';

  @override
  String get reload => 'Reload';

  @override
  String get graphExitSaveError =>
      'Could not save the graph. Try closing it again.';

  @override
  String get canvasDeletedDuringSync => 'This canvas was deleted during sync.';

  @override
  String get canvasClipboardRestart =>
      'Restart Pulse using the latest Windows build to paste files.';

  @override
  String get goBack => 'Go back';

  @override
  String get back => 'Back';

  @override
  String get arrangeBranches => 'Arrange by branch';

  @override
  String get resetNodeSizes => 'Reset node sizes';

  @override
  String get exportCanvas => 'Export canvas';

  @override
  String get fitCanvas => 'Fit canvas';

  @override
  String get handTool => 'Hand tool';

  @override
  String get boxSelection => 'Box selection';

  @override
  String get blankSticker => 'Blank sticker';

  @override
  String get moveSubtask => 'Move subtask';

  @override
  String get makeSubtask => 'Make subtask';

  @override
  String get makeNextTask => 'Make next task';

  @override
  String get addToBoard => 'Add to board';

  @override
  String get addExistingObject => 'Add existing item';

  @override
  String get addExistingTask => 'Add existing task';

  @override
  String get cardActions => 'Card actions';

  @override
  String get groupIntoFrame => 'Group in frame';

  @override
  String get detach => 'Disconnect…';

  @override
  String get removeFromCanvas => 'Remove from canvas';

  @override
  String get deleteObject => 'Delete item';

  @override
  String get renameFrame => 'Rename frame';

  @override
  String get deleteFrame => 'Delete frame';

  @override
  String get linkCard => 'Link to card';

  @override
  String get centerCard => 'Center card';

  @override
  String get buildCanvasBranch => 'Build out tree';

  @override
  String get canvasConnectionType => 'Connection type';

  @override
  String get canvasHierarchyLink => 'Solid · hierarchy';

  @override
  String get canvasSequenceLink => 'Dashed · sequence';

  @override
  String get canvasExtendBoth => 'Solid and dashed links';

  @override
  String get canvasExtendHierarchyOnly => 'Solid links only';

  @override
  String get canvasExtendSequenceOnly => 'Dashed links only';

  @override
  String get canvasBranchUpToDate =>
      'There are no new cards or links in this branch';

  @override
  String get expandBranch => 'Expand branch';

  @override
  String get collapseBranch => 'Collapse branch';

  @override
  String get copyName => 'Copy name';

  @override
  String get addTaskToBoard => 'Add a task to the board';

  @override
  String get chooseLinkToRemove => 'Which link should be removed?';

  @override
  String get sequence => 'Sequence';

  @override
  String get noNotesInFolder =>
      'There are no notes in the selected Notes folder.';

  @override
  String get noObsidianNotes =>
      'There are no notes in the connected Obsidian vault.';

  @override
  String get markdownLibrary => 'Markdown library';

  @override
  String get noNotesFound => 'No notes found';

  @override
  String get emptySphere => 'This sphere is empty';

  @override
  String get restoringGraph => 'Restoring graph…';

  @override
  String get graphSaveFailed => 'save failed';

  @override
  String get graphDraft => 'draft';

  @override
  String get graphSaving => 'saving…';

  @override
  String get graphSaved => 'saved';

  @override
  String get taskRemovalQuestion => 'What should happen to the task?';

  @override
  String get taskRemovalHelp =>
      '“Remove from graph” removes the card from this board and keeps the task in the app.';

  @override
  String get graphObjectsDeleteHelp =>
      'The selected items will be deleted from the app. What should happen to their child items? Stickers are removed from the board. Markdown files are kept.';

  @override
  String get stickersDeleteHelp =>
      'Stickers will be removed from the board. Linked Markdown files are kept.';

  @override
  String get removeFromGraph => 'Remove from graph';

  @override
  String get deleteSubtree => 'Delete entire branch';

  @override
  String get keepChildren => 'Keep child items (hide)';

  @override
  String get removeFromBoard => 'Remove from board';

  @override
  String canvasLoaded(String path) {
    return 'Canvas loaded: $path';
  }

  @override
  String canvasExported(String path) {
    return 'Canvas saved: $path';
  }

  @override
  String canvasSavedAs(String path) {
    return 'Canvas saved: $path';
  }

  @override
  String canvasExportError(String details) {
    return 'Could not export the canvas: $details';
  }

  @override
  String exportBoardError(String details) {
    return 'Could not export the canvas: $details';
  }

  @override
  String canvasSelected(String cards) {
    return 'Selected $cards';
  }

  @override
  String deleteSelected(int count) {
    return 'Delete selected ($count)';
  }

  @override
  String linkTasksQuestion(String task, String source) {
    return 'How should “$task” be linked to “$source”?';
  }

  @override
  String linkError(String details) {
    return 'Could not create the link: $details';
  }

  @override
  String removeLinkError(String details) {
    return 'Could not remove the link: $details';
  }

  @override
  String editPlacementError(String details) {
    return 'Could not change placement: $details';
  }

  @override
  String graphNoteCreated(String path) {
    return 'Note created: $path';
  }

  @override
  String graphNoteSaved(String path) {
    return 'Note saved: $path';
  }

  @override
  String graphNoteCopySaved(String path) {
    return 'Note copy saved: $path';
  }

  @override
  String graphDeletionError(String details) {
    return 'Could not complete deletion: $details';
  }

  @override
  String deleteObjectsTitle(int count) {
    return 'Delete items ($count)?';
  }

  @override
  String canvasCardCountWithHint(String cards) {
    return '$cards · Right-click for actions';
  }

  @override
  String graphNoteAdded(String title) {
    return 'Note “$title” added to the graph.';
  }

  @override
  String graphNoteAddError(String details) {
    return 'Could not add the note: $details';
  }

  @override
  String graphCountHint(String nodes) {
    return '$nodes · Tap to edit, + to add';
  }

  @override
  String get closeCardMenu => 'Close card menu';

  @override
  String get editCard => 'Edit card';

  @override
  String get duplicateSticker => 'Duplicate as sticker';

  @override
  String get moreActions => 'More actions';

  @override
  String get noSphere => 'No sphere';

  @override
  String get noGoals => 'No goals';

  @override
  String get goals => 'Goals';

  @override
  String get allGoals => 'All goals';

  @override
  String get goalChains => 'Chains';

  @override
  String get noGoalChains =>
      'Connect goals with dashed links on a canvas to see a chain here.';

  @override
  String get sharedGoal => 'Shared goal';

  @override
  String get showSharedGoalChains => 'Show all chains for this goal';

  @override
  String get goalChainsReload => 'Reload canvases';

  @override
  String get renameGoalChain => 'Rename chain';

  @override
  String get goalChainName => 'Chain name';

  @override
  String get automaticGoalChainName => 'Automatic';

  @override
  String get goalChainRenameError => 'Could not rename the goal chain';

  @override
  String goalChainSource(String title) {
    return 'Canvas «$title» ↗';
  }

  @override
  String goalChainStage(int step, int total) {
    return 'Stage $step of $total';
  }

  @override
  String goalChainCompleted(int completed, int total) {
    return '$completed of $total goals';
  }

  @override
  String goalChainAfter(String goals) {
    return 'After: $goals';
  }

  @override
  String goalChainCanvasCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count canvases',
      one: '$count canvas',
    );
    return '$_temp0';
  }

  @override
  String get annualFocus => 'Yearly goals';

  @override
  String annualFocusSummary(int year, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count top priorities',
      one: '$count top priority',
    );
    return '$year · $_temp0';
  }

  @override
  String get annualFocusSelectYear => 'Select year';

  @override
  String get annualFocusChooseGoals => 'Choose goals';

  @override
  String get annualFocusPriorities => 'This year’s focus';

  @override
  String get annualFocusAvailableGoals => 'Available goals';

  @override
  String annualFocusSelectionHint(int limit) {
    return 'Choose up to $limit goals to give your main attention to this year.';
  }

  @override
  String get annualFocusAllSelected =>
      'All goals are already in this year’s focus';

  @override
  String get annualFocusSearchGoals => 'Search by goal or life area';

  @override
  String annualFocusSelectionCount(int count, int limit) {
    return '$count of $limit selected';
  }

  @override
  String annualFocusMoveUp(String name) {
    return 'Move up: $name';
  }

  @override
  String annualFocusRemoveGoal(String name) {
    return 'Remove from focus: $name';
  }

  @override
  String get annualFocusSaveError =>
      'Could not save your goals for the year. Try again.';

  @override
  String get chooseNoteSource => 'Choose how to add a note to the graph:';

  @override
  String get fromObsidian => 'From Obsidian';

  @override
  String get fromMarkdownLibrary => 'From Markdown library';

  @override
  String get createMarkdown => 'Create .md';

  @override
  String get edit => 'Edit';

  @override
  String get convertToMd => 'Convert to .md';

  @override
  String get saveMdCopyToFolder => 'Save a .md copy to a folder…';

  @override
  String get loadExternalVersion => 'Load external version';

  @override
  String get saveMdCopy => 'Save a .md copy';

  @override
  String get convertToMarkdown => 'Convert to Markdown';

  @override
  String get newMarkdownNote => 'New Markdown note';

  @override
  String get fileName => 'File name';

  @override
  String get noteText => 'Note text';

  @override
  String get saveCopy => 'Save a copy';

  @override
  String get convert => 'Convert';

  @override
  String noteSaveError(String details) {
    return 'Could not save the note. $details';
  }

  @override
  String get graphAddChild => 'Add item';

  @override
  String get graphNodeActions => 'Node actions';

  @override
  String get graphActionUnavailable => 'Action no longer available';

  @override
  String get graphActionUnavailableHelp =>
      'The module was disabled. Close the form and choose an available action.';

  @override
  String get graphDeleteNodeTitle => 'Delete node?';

  @override
  String graphDeleteNodeHelp(String value) {
    return '“$value” will be deleted. What should happen to its child items?';
  }

  @override
  String get graphDeleteNodeError => 'Could not delete the node. Try again.';

  @override
  String get graphLegacyDeleteTitle => 'Delete node?';

  @override
  String graphLegacyDeleteHelp(String value) {
    return '“$value” will be deleted. Choose what to do with its child items.';
  }

  @override
  String get graphKeepInvisible => 'Keep child items (hide them)';

  @override
  String get graphActionError => 'Could not complete the action. Try again.';

  @override
  String get graphNameRequired => 'Enter a name.';

  @override
  String get graphInvalidColor => 'Enter a HEX color, for example #4A90D9.';

  @override
  String get graphCreateNodeError => 'Could not create the node. Try again.';

  @override
  String get graphHexColor => 'HEX color';

  @override
  String graphNamedColor(String value) {
    return 'Color $value';
  }

  @override
  String get graphDisconnectNode => 'Disconnect node';

  @override
  String get graphDragLink => 'Drag to link';

  @override
  String get graphAddOrLink => 'Add an item or drag to link';

  @override
  String get graphSubtask => 'Subtask';

  @override
  String get editSphere => 'Edit sphere';

  @override
  String get editGoal => 'Edit goal';

  @override
  String get editProject => 'Edit project';

  @override
  String get editSubtask => 'Edit subtask';

  @override
  String get addGoal => 'Add goal';

  @override
  String get createGoal => 'Create goal';

  @override
  String get addProject => 'Add project';

  @override
  String get addGraphTask => 'Add task';

  @override
  String get addSubtask => 'Add subtask';

  @override
  String get newGraphTaskOption => 'New task';

  @override
  String get newSubtaskOption => 'New subtask';

  @override
  String get existingTaskOption => 'Existing task';

  @override
  String get newProjectOption => 'New project';

  @override
  String get newChildProjectOption => 'New subproject';

  @override
  String get newGoalOption => 'New goal';

  @override
  String get graphNotePlaceholder => 'Note…';

  @override
  String graphSelectedCount(int count) {
    return 'Selected: $count';
  }

  @override
  String get graphPan => 'Pan canvas';

  @override
  String get graphBoxSelectionHint => 'Box selection (Ctrl + drag)';

  @override
  String get graphFit => 'Fit graph';

  @override
  String get graphNoteNameRequired => 'Enter a name.';

  @override
  String get addTime => 'Add time';

  @override
  String get pickDate => 'Choose date';

  @override
  String pickNamedDate(String label) {
    return 'Choose date · $label';
  }

  @override
  String clearNamedDate(String label) {
    return 'Clear date · $label';
  }

  @override
  String get invalidTaskSchedule => 'The end must be at or after the start.';

  @override
  String get priority => 'Priority';

  @override
  String get priorityLow => 'Low';

  @override
  String get priorityNormal => 'Normal';

  @override
  String get priorityHigh => 'High';

  @override
  String get planning => 'Scheduling';

  @override
  String get projectLoadError => 'Could not load projects.';

  @override
  String get loadingProjects => 'Loading projects';

  @override
  String get unavailableProject => 'Unavailable project';

  @override
  String get graphTaskStatusError => 'Could not change the task status.';

  @override
  String get graphMarkTaskDone => 'Mark as complete';

  @override
  String graphDurationHours(int count) {
    return '$count h';
  }

  @override
  String graphDurationMinutes(int count) {
    return '$count min';
  }

  @override
  String get taskStartEnd => 'Start and end:';

  @override
  String get graphTaskDeadline => 'Deadline:';

  @override
  String get projectState => 'State';

  @override
  String get projectActive => 'Active';

  @override
  String get projectArchived => 'Archived';

  @override
  String dueBefore(String date) {
    return 'Due $date';
  }

  @override
  String get noteNameConflict =>
      'A note with this name already exists in this folder.';

  @override
  String graphTaskProgress(int completed, int total) {
    return 'Tasks completed: $completed of $total';
  }

  @override
  String graphTaskCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks',
      one: '$count task',
    );
    return '$_temp0';
  }

  @override
  String get activeProjects => 'Active';

  @override
  String get completedProjects => 'Completed';

  @override
  String get archivedProjects => 'Archive';

  @override
  String get projectTasksReadError => 'Could not load project tasks.';

  @override
  String get noProjectsTitle => 'Your projects will appear here';

  @override
  String get noProjectsInCategory => 'No projects in this category yet';

  @override
  String get firstProjectHelp =>
      'Create your first project to organize its tasks.';

  @override
  String get projectCategoryHelp =>
      'Choose another category or create a new project.';

  @override
  String get projectChangeError => 'Could not save changes. Try again.';

  @override
  String get projectTaskListError =>
      'Could not load the tasks for this project.';

  @override
  String get projectCompleted => 'Completed';

  @override
  String get projectActions => 'Project actions';

  @override
  String get restoreProject => 'Unarchive';

  @override
  String get archiveProject => 'Archive';

  @override
  String get addProjectDescription => 'Add a project description';

  @override
  String get noProjectDeadline => 'No deadline';

  @override
  String projectTaskCount(int done, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total tasks',
      one: '$total task',
    );
    return '$done / $_temp0';
  }

  @override
  String get colorHue => 'Hue';

  @override
  String get invalidHex => 'Invalid HEX color';

  @override
  String get projectTemplateBlank => 'Blank';

  @override
  String get projectTemplateStudy => 'Study';

  @override
  String get projectTemplateResearch => 'Research';

  @override
  String get projectTemplateDevelopment => 'Development';

  @override
  String get projectTemplateClinical => 'Clinical';

  @override
  String get projectTemplateStudyText =>
      'Learning goal\n\nTopics and materials\n\nStudy plan';

  @override
  String get projectTemplateResearchText =>
      'Research question\n\nMethod\n\nResults';

  @override
  String get projectTemplateDevelopmentText =>
      'Goal\n\nRequirements\n\nImplementation plan';

  @override
  String get projectTemplateClinicalText =>
      'Goal\n\nObservations\n\nPlan and next steps';

  @override
  String get projectSaveError => 'Could not save the project. Try again.';

  @override
  String get projectName => 'Project name';

  @override
  String get nameRequired => 'Enter a name';

  @override
  String get projectDeadline => 'Deadline';

  @override
  String get projectDeadlineUnset => 'Not set';

  @override
  String get clearProjectDeadline => 'Clear deadline';

  @override
  String get projectDescriptionTemplate => 'Description template';

  @override
  String get savingInProgress => 'Saving…';

  @override
  String get saveChanges => 'Save changes';

  @override
  String get resourceNotes => 'Resources and notes';

  @override
  String get librarySearchHint => 'Search resources';

  @override
  String get noteEnterFullScreen => 'Full screen';

  @override
  String get noteExitFullScreen => 'Exit full screen';

  @override
  String get resourceResizePanel =>
      'Drag to resize the resource panel. Double-click to reset';

  @override
  String get refreshNotes => 'Refresh notes';

  @override
  String get vaultRefreshError => 'Could not refresh the vault.';

  @override
  String get graphStickersAllSpheres => 'Graph stickers (all spheres)';

  @override
  String get noGraphStickers => 'No local graph stickers.';

  @override
  String get vaultIntegrationDisabled => 'Vault integration is disabled.';

  @override
  String get chooseObsidianVaultHelp =>
      'Choose an Obsidian vault path in Obsidian settings.';

  @override
  String get noMarkdownInObsidian =>
      'No .md files found in the Obsidian vault.';

  @override
  String get emptyVault => 'The vault is empty';

  @override
  String get obsidianVault => 'Obsidian Vault';

  @override
  String get showObsidianVaultPanel => 'Show Obsidian Vault';

  @override
  String get showObsidianVaultPanelHelp =>
      'A separate Library category. Notes load when opened and are excluded from All.';

  @override
  String get libraryPanelsSaveError => 'Could not save panel visibility.';

  @override
  String obsidianReadError(String details) {
    return 'Could not read the Obsidian vault: $details';
  }

  @override
  String noteOpenError(String details) {
    return 'Could not open the note: $details';
  }

  @override
  String get deleteNoteQuestion => 'Delete note?';

  @override
  String deleteNoteDescription(String name) {
    return '“$name” will be deleted from disk. Graph cards will remain, but the file will be unavailable.';
  }

  @override
  String get deleteFile => 'Delete file';

  @override
  String noteDeleteError(String details) {
    return 'Could not delete the note: $details';
  }

  @override
  String noteCreateError(String details) {
    return 'Could not create the note: $details';
  }

  @override
  String get graphMarkdownNotes => 'Graph Markdown notes';

  @override
  String get searchNotesHint => 'Search notes…';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get chooseNotesFolderHelp =>
      'Choose the Notes folder in graph settings';

  @override
  String get notesFolderNotSelected => 'No Notes folder selected';

  @override
  String markdownReadError(String details) {
    return 'Could not read the Notes folder: $details';
  }

  @override
  String get noMarkdownNotes => 'No Markdown notes yet';

  @override
  String get noMarkdownNotesHelp =>
      'Use + to create a note, or add a .md file to the Notes folder.';

  @override
  String get searchMarkdownAgainHelp =>
      'Try another title or a word from the note.';

  @override
  String get noteActions => 'Note actions';

  @override
  String get pathCopied => 'Path copied';

  @override
  String get rename => 'Rename';

  @override
  String get copyPath => 'Copy path';

  @override
  String get deleteNote => 'Delete note';

  @override
  String get emptyNote => 'Empty note';

  @override
  String noteModifiedDateTime(String date, String time) {
    return '$date, $time';
  }

  @override
  String get noteEditMode => 'Edit';

  @override
  String get noteSplitMode => 'Split view';

  @override
  String get noteOriginalUnavailable =>
      'The original file is unavailable. The saved version is shown.';

  @override
  String get noteUnsavedChanges => 'Unsaved changes';

  @override
  String get saveNoteChangesQuestion => 'Save changes to the note?';

  @override
  String get discardChanges => 'Discard changes';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get renameNote => 'Rename note';

  @override
  String get markdownSourceHint => 'Markdown text';

  @override
  String get noteInvalidFileName =>
      'Enter a valid file name without a folder path.';

  @override
  String get noteUnsupportedRename => 'Only .md files can be renamed.';

  @override
  String noteRenameError(String details) {
    return 'Could not rename the note. $details';
  }

  @override
  String get defaultStorageFolder => 'Default folder';

  @override
  String get applicationSupportFolder => 'Application support folder';

  @override
  String get externalApplicationStorage => 'External app storage';

  @override
  String get databaseFolder => 'Database folder';

  @override
  String get databaseNameInUse => 'tasks.sqlite already exists';

  @override
  String get overwriteDatabase => 'Overwrite';

  @override
  String get importDatabase => 'Import';

  @override
  String get copyDatabase => 'Make a copy';

  @override
  String get sqliteFile => 'SQLite file';

  @override
  String get chooseFolder => 'Choose folder';

  @override
  String get useDefaultDatabaseFolder => 'Use default folder';

  @override
  String get databaseLocationAfterRestart => 'Location after restart';

  @override
  String get databaseFolderChangeFailed => 'Could not change the SQLite folder';

  @override
  String get overwriteDatabaseHelp =>
      'Overwrite replaces tasks.sqlite with the current database.';

  @override
  String get databaseOverwriteUnavailable =>
      'tasks.sqlite cannot be replaced right now.';

  @override
  String copyDatabaseHelp(String fileName) {
    return 'Make a copy saves the current database as $fileName in this folder.';
  }

  @override
  String get importDatabaseHelp =>
      'Import opens the existing tasks.sqlite database without merging it with the current one.';

  @override
  String get databaseActionAfterRestart =>
      'The selected action will run the next time the app starts.';

  @override
  String get databaseCopyAfterRestart =>
      'The current database will be copied the next time the app starts.';

  @override
  String get cancelDatabaseMove => 'Cancel database move';

  @override
  String get vaultFolder => 'Folder inside the vault';

  @override
  String get vaultRoot => 'Vault root';

  @override
  String vaultFolderListFailed(String details) {
    return 'Could not load the vault folders. $details';
  }

  @override
  String get graphFoldersSaved => 'Folders saved';

  @override
  String get graphFileLocation => 'Graph file location';

  @override
  String get graphFileStorage => 'Where to store files';

  @override
  String get graphStorageObsidian => 'In the Obsidian vault';

  @override
  String get graphStorageDesktop => 'In a Pulse folder on this computer';

  @override
  String get graphStorageDevice => 'In Pulse storage on this device';

  @override
  String get graphStorageShared => 'In a folder you choose';

  @override
  String get graphSharedFolderHelp =>
      'Pulse will save boards, notes, exports, and backups in this folder.';

  @override
  String get graphDeviceFolderHelp =>
      'Boards, new graph notes, exports, and backups will be stored in the app’s internal folder.';

  @override
  String get graphPulseFolder => 'Pulse root folder';

  @override
  String get choosePulseFolder => 'Choose Pulse folder';

  @override
  String get graphDesktopFolderHelp =>
      'Pulse stores files in the Boards, Notes, Exports, and Backups subfolders. Notes in the connected Obsidian vault stay available in their current location.';

  @override
  String obsidianVaultLocation(String path) {
    return 'Vault path: $path';
  }

  @override
  String get graphVaultFoldersHelp =>
      'Choose folders for boards and new graph notes. Leave a field blank to use the vault root. Existing notes stay in place and can still be added to a canvas.';

  @override
  String get sphereBoards => 'Sphere boards';

  @override
  String get newGraphMarkdownNotes => 'New graph Markdown notes';

  @override
  String get canvasExports => 'Canvas exports';

  @override
  String get backups => 'Backups';

  @override
  String get archiveTitle => 'Full Pulse archive';

  @override
  String get archiveHelp =>
      'Database, boards, notes, links, attachments and settings. The ZIP is unencrypted. External files, keys, passwords and tokens are excluded.';

  @override
  String get archiveExport => 'Export ZIP';

  @override
  String get archiveImport => 'Import ZIP';

  @override
  String get archiveSaved => 'Archive saved';

  @override
  String get archivePrompt =>
      'Only use archives you trust. On restart Pulse will switch to the archived data in a new folder. Your old database and files will be retained. Archived preferences will replace the current ones. Receiving sync updates will be disabled.';

  @override
  String get archivePending => 'Close and reopen Pulse to complete the import.';

  @override
  String get archiveCancel => 'Cancel import';

  @override
  String get archiveFailed =>
      'Could not import the archive. Check the file and available storage. The previous database was preserved.';

  @override
  String get archiveBusy => 'Preparing archive…';

  @override
  String get dbMigrationFailed =>
      'Database upgrade failed. A pre-migration snapshot is available. Retry or select a backup. If the error persists you may need an updated version of Pulse.';

  @override
  String get dbMigrationBlocked =>
      'Could not create a verified snapshot. The database upgrade did not start. Check free space or choose another folder under Backups.';

  @override
  String get dbBackupManage => 'SQLite snapshots';

  @override
  String get dbBackupHelp =>
      'Pulse backs up the database before migration and recovery. Each folder keeps the five most recent automatic copies. Manual copies stay until deleted.';

  @override
  String get dbBackupScope =>
      'SQLite data only. Board files, notes, attachments and preferences are stored separately.';

  @override
  String get dbBackupCreate => 'Back up now';

  @override
  String get dbBackupRestore => 'Restore';

  @override
  String get dbBackupPrompt =>
      'On next launch, Pulse will switch to this snapshot. Later changes will remain in the previous database. Receiving sync updates will be disabled. Files will stay unchanged.';

  @override
  String get dbBackupPending =>
      'Restore scheduled. Fully close Pulse and open it again.';

  @override
  String get dbBackupCancel => 'Cancel restore';

  @override
  String get dbBackupMove => 'Finish or cancel the database move first.';

  @override
  String get dbBackupDelete => 'Permanently delete this snapshot?';

  @override
  String get dbBackupEmpty => 'There are no snapshots for this database yet.';

  @override
  String get dbBackupSchema => 'Schema';

  @override
  String get dbBackupMigration => 'Before migration';

  @override
  String get dbBackupManual => 'Manual';

  @override
  String get dbBackupRecovery => 'Before restore';

  @override
  String get dbBackupFailed =>
      'Operation failed. Check the snapshot, folder permissions and available space.';

  @override
  String get dbBackupFolder => 'Folder for new backups';

  @override
  String get dbBackupHistory => 'Backup history';

  @override
  String get dbBackupRetry => 'Restore and start';

  @override
  String get dbBackupRecoverNow =>
      'Pulse will verify the snapshot and try to start with it. The original database will be preserved. Receiving sync updates will be disabled. Files will stay unchanged.';

  @override
  String get dbBackupUpdated => 'Backup created and verified';

  @override
  String get dbBackupOpen => 'Manage backups';

  @override
  String get dbBackupProtected => 'Automatically before migration';

  @override
  String get saveGraphFolders => 'Save folders';

  @override
  String graphFolderOperationFailed(String details) {
    return 'Could not update the graph folders. $details';
  }

  @override
  String get settingNotSet => 'Not set';

  @override
  String get settingConfigured => 'Set';

  @override
  String settingSaveFailed(String details) {
    return 'Could not save the setting. $details';
  }

  @override
  String get telegramBotToken => 'Telegram bot token';

  @override
  String get telegramAllowedUsers => 'Allowed Telegram user IDs';

  @override
  String get telegramAllowedUsersEmpty => 'Add user IDs to start the bot';

  @override
  String get telegramAllowedUsersInvalid =>
      'Enter numeric user IDs separated by commas.';

  @override
  String get startTelegramBot => 'Start Telegram bot';

  @override
  String get stopTelegramBot => 'Stop Telegram bot';

  @override
  String get telegramAddToken => 'Add a bot token in Settings';

  @override
  String get telegramAddAllowedUsers =>
      'Add allowed Telegram user IDs in Settings.';

  @override
  String get telegramInvalidToken => 'Invalid Telegram bot token.';

  @override
  String get telegramPollingConflict =>
      'Another app instance or service is receiving messages for this bot. Stop it and start the bot again.';

  @override
  String get telegramPollingFailed =>
      'Could not receive Telegram messages. Check your connection and try again.';

  @override
  String telegramToggleFailed(String details) {
    return 'Could not start or stop the Telegram bot: $details';
  }

  @override
  String syncProgressCount(int done, int total) {
    return '$done of $total journal entries';
  }

  @override
  String syncProgressCountShort(int done, int total) {
    return '$done of $total';
  }

  @override
  String get syncQrNotFound =>
      'No Pulse pairing QR code was found in the image.';

  @override
  String get syncLocalIp => 'This device’s IP address';

  @override
  String get syncLocalIpHelp =>
      'Wi-Fi or Ethernet address on the local network';

  @override
  String get syncChooseLocalIp => 'Choose local IP address';

  @override
  String get syncCompleteReview =>
      'Sync completed. Open sync settings to review changes.';

  @override
  String get syncCompleteNotice => 'Sync completed successfully.';

  @override
  String get syncConnecting => 'Connecting…';

  @override
  String get syncTransferring => 'Transferring changes…';

  @override
  String get syncSavingFiles => 'Saving Canvas boards and notes…';

  @override
  String get syncCompleted => 'Sync completed';

  @override
  String get syncInterrupted => 'Sync interrupted';

  @override
  String get syncReady => 'Ready to sync';

  @override
  String get syncNoNewChanges => 'No new changes';

  @override
  String get syncProgress => 'Sync progress';

  @override
  String get syncNotes => 'Notes';

  @override
  String get syncChooseNotesFolder => 'Choose the Notes folder';

  @override
  String get syncInProgress => 'In progress';

  @override
  String get syncUnchanged => 'Unchanged';

  @override
  String get syncSectionInterrupted => 'Interrupted';

  @override
  String get syncWaitingToSave => 'Waiting to save';

  @override
  String get syncWaiting => 'Waiting to sync';

  @override
  String get syncScanOnOtherDevice => 'Scan the QR code on the other device';

  @override
  String get syncQrExpiry => 'The one-time QR code expires in 5 minutes.';

  @override
  String get syncQrImages => 'Images';

  @override
  String get syncQrScanner => 'Scan Pulse QR code';

  @override
  String get syncCameraUnavailable =>
      'The camera is unavailable. Check camera permissions.';

  @override
  String get syncAimAtQr => 'Point the camera at the Pulse pairing QR code.';

  @override
  String get syncShowOtherQr => 'Show the QR code from the other device.';

  @override
  String syncWaitingForDevice(String name) {
    return 'Waiting for “$name” to finish pairing.';
  }

  @override
  String syncPendingCount(int count) {
    return 'Pending changes: $count';
  }

  @override
  String syncConflictCount(int count) {
    return 'Conflicts: $count';
  }

  @override
  String syncLastExchange(String date, String time) {
    return 'Last sync: $date, $time';
  }

  @override
  String syncDeviceRequestsPairing(String name) {
    return '$name is requesting to pair.';
  }

  @override
  String syncConfirmDevice(String name) {
    return 'Confirm pairing with “$name”';
  }

  @override
  String syncWaitDeviceConfirmation(String name) {
    return 'Waiting for confirmation from “$name”';
  }

  @override
  String get syncThisDevice => 'This device';

  @override
  String get syncSectionReady => 'Done';

  @override
  String get syncClosePanel => 'Close sync panel';

  @override
  String get syncPairingDevices => 'Pairing devices';

  @override
  String get syncRunning => 'Sync in progress';

  @override
  String get syncError => 'Sync error';

  @override
  String get syncPairRequest => 'Device pairing request';

  @override
  String get syncNeedsAttention => 'Some changes need attention';

  @override
  String get syncAddDevice => 'Add device';

  @override
  String get syncNotesOnBothDevices =>
      'Choose the Notes folder in the graph settings on both devices to display notes.';

  @override
  String get syncNoExchangeYet => 'No sync has run in this session.';

  @override
  String get syncRetryExchange => 'Retry sync';

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncTitle => 'Sync';

  @override
  String get syncReopenPanel => 'Reopen the sync panel.';

  @override
  String get syncLanReceive => 'Receive over local network';

  @override
  String get syncReceiveOn => 'Receiving enabled';

  @override
  String get syncReceiveOff => 'Receiving disabled';

  @override
  String get syncCreateSpaceFirstShort => 'Create a sync space first';

  @override
  String get syncChooseIp => 'Choose IP address';

  @override
  String get syncReceiveIp => 'IP address for receiving';

  @override
  String get syncFinishingPairing => 'Finishing pairing…';

  @override
  String get syncNearbyDevices => 'Nearby devices';

  @override
  String get syncVerifySavedPairing => 'Verify the saved pairing in settings.';

  @override
  String get syncNoDevices => 'No devices paired yet.';

  @override
  String get syncHideQr => 'Hide QR code';

  @override
  String get syncDeviceVisible => 'Device visible on the local network';

  @override
  String get syncEnableOtherDevice =>
      'Open Pulse and enable receiving on the other device.';

  @override
  String get syncCompareCode => 'Compare the code on both screens';

  @override
  String get syncConfirmPairing => 'Confirm pairing';

  @override
  String get syncCodesMatch => 'Codes match';

  @override
  String get syncReject => 'Decline';

  @override
  String get syncShowQr => 'Show QR code';

  @override
  String get syncScanQr => 'Scan QR code';

  @override
  String get syncOpenQrImage => 'Open QR code from an image';

  @override
  String get syncOpenSettings => 'Open settings';

  @override
  String get syncPairDevice => 'Pair device';

  @override
  String get syncDevices => 'Devices';

  @override
  String get syncDirectConnection => 'Direct connection · P2P';

  @override
  String get syncVisibleOnLan => 'Visible on the local network';

  @override
  String get syncSelectedDevice => 'Selected for sync';

  @override
  String syncPairingWithDevice(String name) {
    return 'Pairing with $name';
  }

  @override
  String syncPendingCountHelp(int count) {
    return 'Waiting for completion or link repairs: $count. Sync again if the connection was interrupted.';
  }

  @override
  String get syncPendingChanges => 'Pending changes';

  @override
  String get syncPendingHelp =>
      'Sync again to finish incomplete groups. You can resolve name or link conflicts manually.';

  @override
  String get syncPendingDeletionGroup =>
      'Waiting for the deletion group to complete';

  @override
  String get syncSavedVersion => 'Saved version';

  @override
  String get syncRepair => 'Repair';

  @override
  String get syncRemovePredecessor => 'Remove predecessor task';

  @override
  String get syncRemovePredecessors => 'Remove links to predecessor tasks';

  @override
  String get syncRemoveParentTask => 'Unlink parent task';

  @override
  String get syncUnlinkProject => 'Unlink project';

  @override
  String get syncClearTaskTags => 'Remove tags from this task';

  @override
  String get syncRemoveParentProject => 'Unlink parent project';

  @override
  String get syncUnlinkGoal => 'Unlink goal';

  @override
  String get syncUnlinkSphere => 'Unlink sphere';

  @override
  String get syncRepairSavedVersion => 'Repair saved version';

  @override
  String get syncRepairHelp =>
      'The original version stays in history. If part of a group is missing, run sync again first.';

  @override
  String get syncNewTagName => 'New tag name';

  @override
  String get syncTagNameLength => 'Enter a name between 1 and 20 characters';

  @override
  String get syncMoveWorkLog => 'Move time entry to a task';

  @override
  String get syncRetryBeforeRepair =>
      'Sync again before repairing this record.';

  @override
  String get syncSaveRepair => 'Save repair';

  @override
  String get syncSettingsHelp =>
      'Sync tasks, projects, spheres, goals, habits, Canvas boards, Markdown notes and saved .link files over the local network.';

  @override
  String get syncConfirmOnOtherDevice =>
      'Finishing pairing. Confirm the request on the other device.';

  @override
  String get syncChooseNotesInGraphSettings =>
      'Choose the Notes folder in the graph settings on each device.';

  @override
  String get syncResolveIndependently =>
      'Resolve conflicts separately on each device';

  @override
  String get syncApplyNextTime => 'Applies the next time you sync.';

  @override
  String get syncCreateSpace => 'Create a sync space on this device';

  @override
  String get syncInvitationFromDevice => 'Invitation from another device';

  @override
  String get syncJoinEmptyDatabase => 'Join with an empty database';

  @override
  String get syncUseInvitationInThisSpace =>
      'Use an invitation in this sync space';

  @override
  String get syncInviteDevice => 'Invite device';

  @override
  String get syncCopyInvitation => 'Copy invitation';

  @override
  String get syncConfirmOwnDevice => 'Confirm if this is your device.';

  @override
  String get syncConfirm => 'Confirm';

  @override
  String get syncVerifyPairing => 'Verify pairing';

  @override
  String get syncRevokeAccess => 'Revoke access';

  @override
  String get syncViewPending => 'View pending changes';

  @override
  String get syncNoUnresolvedConflicts => 'No unresolved conflicts.';

  @override
  String syncCardTitle(String name) {
    return 'Card “$name”';
  }

  @override
  String syncEdgeTitle(String from, String to) {
    return 'Link “$from” → “$to”';
  }

  @override
  String get syncWorkLog => 'Time entry';

  @override
  String get syncTag => 'Tag';

  @override
  String get syncHabit => 'Habit';

  @override
  String get syncHabitEntry => 'Habit check-in';

  @override
  String get syncMarkdownNote => 'Markdown note';

  @override
  String get syncSticker => 'Sticker';

  @override
  String get syncNodePosition => 'Node position';

  @override
  String get syncCanvasBoard => 'Canvas board';

  @override
  String get syncRecord => 'Record';

  @override
  String get syncDeletion => 'Deletion';

  @override
  String get syncRecordState => 'Record state';

  @override
  String get syncRecordDeleted => 'Deleted';

  @override
  String get syncRecordSaved => 'Saved';

  @override
  String get syncVersionData => 'Version data';

  @override
  String get syncFieldLabel => 'Label';

  @override
  String get syncFieldText => 'Text';

  @override
  String get syncFieldCreated => 'Created';

  @override
  String get syncFieldUpdated => 'Updated';

  @override
  String get syncFieldEnd => 'End';

  @override
  String get syncFieldDeadline => 'Deadline';

  @override
  String get syncFieldDate => 'Date';

  @override
  String get syncFieldWorkStarted => 'Work started';

  @override
  String get syncFieldWorkEnded => 'Work ended';

  @override
  String get syncFieldChecked => 'Checked';

  @override
  String get syncFieldSpace => 'Space';

  @override
  String get syncFieldSpaceId => 'Space (ID)';

  @override
  String get syncFieldTimer => 'Timer duration, sec';

  @override
  String get syncFieldEffort => 'Effort weight';

  @override
  String get syncFieldTags => 'Tags';

  @override
  String get syncFieldParentTask => 'Parent task';

  @override
  String get syncFieldPredecessors => 'Predecessor tasks';

  @override
  String get syncFieldParentProject => 'Parent project';

  @override
  String get syncFieldType => 'Type';

  @override
  String get syncFieldTime => 'Scheduled time';

  @override
  String get syncFieldDurationWeeks => 'Duration, weeks';

  @override
  String get syncFieldIcon => 'Icon';

  @override
  String get syncFieldPath => 'File path';

  @override
  String get syncChooseSections => 'What to sync';

  @override
  String get syncFieldCardFile => 'Card file';

  @override
  String get syncFieldFileSection => 'File section';

  @override
  String get syncFieldMarkdown => 'Markdown file';

  @override
  String get syncFieldUrl => 'Link URL';

  @override
  String get syncFieldX => 'X position';

  @override
  String get syncFieldY => 'Y position';

  @override
  String get syncFieldWidth => 'Width';

  @override
  String get syncFieldHeight => 'Height';

  @override
  String get syncFieldFromNode => 'Source card';

  @override
  String get syncFieldToNode => 'Target card';

  @override
  String get syncFieldFromSide => 'Source side';

  @override
  String get syncFieldToSide => 'Target side';

  @override
  String get syncFieldFromEnd => 'Source marker';

  @override
  String get syncFieldToEnd => 'Target marker';

  @override
  String get syncFieldBackground => 'Background';

  @override
  String get syncFieldBackgroundStyle => 'Background placement';

  @override
  String get syncFieldPulse => 'Pulse properties';

  @override
  String get syncStatusOpen => 'Open';

  @override
  String get syncStatusDone => 'Done';

  @override
  String get syncStatusNotStarted => 'Not started';

  @override
  String get syncStatusPending => 'Pending';

  @override
  String get syncStatusSkipped => 'Skipped';

  @override
  String get syncTypeMorning => 'Morning';

  @override
  String get syncTypeAfternoon => 'Afternoon';

  @override
  String get syncTypeEvening => 'Evening';

  @override
  String get syncTypeTimed => 'At a set time';

  @override
  String get syncTypeFile => 'File';

  @override
  String get syncTypeLink => 'Link';

  @override
  String get syncTypeGroup => 'Group';

  @override
  String get syncYes => 'Yes';

  @override
  String get syncNo => 'No';

  @override
  String get syncBoardProperties => 'Board properties';

  @override
  String get syncOnBoard => 'Presence on board';

  @override
  String get syncAbsent => 'Absent';

  @override
  String get syncPresent => 'Present';

  @override
  String get syncCardOrder => 'Card order';

  @override
  String get syncEdgeOrder => 'Link order';

  @override
  String syncOwnerDeviceDecides(String name) {
    return '“$name” resolves conflicts.';
  }

  @override
  String syncConflictingRecordCount(int count) {
    return 'Conflicting records: $count';
  }

  @override
  String syncChangedFieldCount(int count) {
    return 'Changed fields: $count';
  }

  @override
  String syncChooseVersion(String name) {
    return 'Choose version: $name';
  }

  @override
  String get syncOtherDevice => 'Other device';

  @override
  String get syncOwnerDecides =>
      'The device that started the sync resolves conflicts.';

  @override
  String get syncResolutionPendingDelivery => 'Resolution waiting to be sent';

  @override
  String get syncNoConflicts => 'No conflicts.';

  @override
  String get syncVersionsMatch => 'The versions have identical content.';

  @override
  String get syncBackToSync => 'Back to sync';

  @override
  String get syncConflictResolution => 'Resolve sync conflicts';

  @override
  String get syncChanged => 'Changed';

  @override
  String get syncRefreshConflicts => 'Refresh conflicts';

  @override
  String get syncOnlyDifferences => 'Differences only';

  @override
  String get syncChooseChangedValues =>
      'Choose a value for each changed field.';

  @override
  String get syncConflictingRecords => 'Conflicting records';

  @override
  String get syncChangedFieldsPrefix => 'Changed fields: ';

  @override
  String get syncOnlyConfirmDeletion =>
      'You can confirm deletion for this record.';

  @override
  String get syncSaveMerge => 'Save merge';

  @override
  String get syncMergeManually => 'Merge manually';

  @override
  String get syncNoteMergeHelp =>
      'Select lines from each device. You can keep lines from both versions, omit a fragment, or edit the result before saving.';

  @override
  String get syncMergeCommonLines => 'Shared lines are kept automatically.';

  @override
  String get syncMergeResult => 'Resulting note';

  @override
  String get syncMergeEmptyLine => 'Empty line';

  @override
  String syncMergeFragment(int number) {
    return 'Fragment $number';
  }

  @override
  String syncMergeUseFragment(String name) {
    return 'Use $name';
  }

  @override
  String get syncMergeSkipFragment => 'Omit fragment';

  @override
  String get syncMergeEditedHelp =>
      'The result contains manual edits. Reset these edits to resume selecting lines.';

  @override
  String get syncMergeResetEdits => 'Reset result edits';

  @override
  String get syncMergeAcceptLeft => 'Accept all from left';

  @override
  String get syncMergeAcceptRight => 'Accept all from right';

  @override
  String get syncMergeAutomatic => 'Auto merge';

  @override
  String get syncMergeAutoHelp =>
      'Apply independent changes from the common version. Review overlapping edits manually.';

  @override
  String get syncMergeNoBase =>
      'Auto merge requires a common version in the sync history.';

  @override
  String get syncMergeSearch => 'Find in note…';

  @override
  String get syncMergeDisplay => 'Comparison display';

  @override
  String get syncMergeLineNumbers => 'Line numbers';

  @override
  String get syncMergeBoth => 'Keep both lines';

  @override
  String get syncMergeChooseLine => 'Choose the line version';

  @override
  String syncMergeFromVersion(String name) {
    return 'from $name';
  }

  @override
  String get syncMergeCombined => 'Merged';

  @override
  String syncMergeVersion(String name) {
    return 'Version $name';
  }

  @override
  String syncMergeLineCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines',
      one: '1 line',
      zero: '0 lines',
    );
    return '$_temp0';
  }

  @override
  String get syncMergeReady => 'Ready to save';

  @override
  String get syncMergePreview => 'Preview';

  @override
  String get syncMergeEditResult => 'Edit resulting note';

  @override
  String get syncDiffTitle => 'Sync conflict';

  @override
  String get syncDiffAllLeft => 'All from left';

  @override
  String get syncDiffAllRight => 'All from right';

  @override
  String get syncDiffConflicts => 'Conflicts';

  @override
  String get syncDiffSearch => 'Search text';

  @override
  String syncDiffRemaining(int pending, int total) {
    return '$pending of $total remaining';
  }

  @override
  String syncDiffResolved(int resolved, int total) {
    return '$resolved of $total conflicts resolved';
  }

  @override
  String get syncDiffAllResolved => 'All conflicts resolved';

  @override
  String get syncDiffUnresolved => 'No decision selected';

  @override
  String get syncDiffUnresolvedRow => 'No version selected';

  @override
  String syncDiffCycleHint(int number, String state) {
    return 'Line $number: $state. Click to change the decision';
  }

  @override
  String get syncDiffClickHint => 'Click an icon to change the decision';

  @override
  String get syncDiffNoResults => 'No matching lines';

  @override
  String get syncDiffDraft => 'Draft';

  @override
  String get syncDiffApply => 'Apply';

  @override
  String get syncDiffDraftSaved => 'Merge draft saved on this device';

  @override
  String get syncDiffDraftFailed => 'Could not save or open the merge draft';

  @override
  String get syncDiffDiscardTitle => 'Reset result edits?';

  @override
  String get syncDiffDiscardBody =>
      'Changing a line decision will replace the text you edited manually.';

  @override
  String get syncConfirmDeletion => 'Confirm deletion';

  @override
  String get syncConfirmVersion => 'Confirm version';

  @override
  String get syncLocalVersion => 'Local version';

  @override
  String get syncRemoteVersion => 'Remote version';

  @override
  String get syncEmptyValue => 'Empty';

  @override
  String get syncShowFullText => 'Show full text';

  @override
  String get syncFailureMissingLocalIp =>
      'Enter this device’s IP address. Choose a Wi-Fi or Ethernet address.';

  @override
  String get syncFailureInvalidLocalIp =>
      'Choose this device’s local IP address.';

  @override
  String get syncFailureMissingPeerIp =>
      'The other device’s IP address is missing. Set it in Pulse and create a new invitation.';

  @override
  String get syncFailureInvalidEndpoint =>
      'Enter an HTTPS address for a device on the local network.';

  @override
  String get syncFailureStopped => 'Sync has stopped.';

  @override
  String get syncFailureBusy => 'Wait for the current sync to finish.';

  @override
  String get syncFailureExchangeFailed =>
      'Sync did not complete. Check the address, connection, and device pairing.';

  @override
  String get syncFailureSecretStorageUnavailable =>
      'Could not open secure storage. Network sync is disabled.';

  @override
  String get syncFailureRestoreReceiveFailed =>
      'Could not restore receiving over the local network.';

  @override
  String get syncFailureDeviceKeyMismatch =>
      'The device key does not match the database. Set up sync again.';

  @override
  String get syncFailureAcceptFailed => 'Could not accept the connection.';

  @override
  String get syncFailureInvitationClosed => 'The invitation is closed.';

  @override
  String get syncFailureCreateSpaceFirst => 'Create a sync space first.';

  @override
  String get syncFailureDecidePendingPairing =>
      'Confirm or decline the pending device request first.';

  @override
  String get syncFailureAlreadyPaired => 'This device is already paired.';

  @override
  String get syncFailureNearbyDeviceGone =>
      'The device is no longer nearby. Open its sync panel or use a QR code.';

  @override
  String get syncFailureInvalidInvitation =>
      'The invitation has expired or is unsupported.';

  @override
  String get syncFailureUpdateBothDevices =>
      'Update Pulse on both devices before pairing.';

  @override
  String get syncFailureBelongsToAnotherSpace =>
      'This device already belongs to another sync space. Its data is intact.';

  @override
  String get syncFailureRequiresEmptyDatabase =>
      'Pairing requires an empty database. Existing data is intact.';

  @override
  String get syncFailureCannotPairWithSelf =>
      'A device cannot pair with itself.';

  @override
  String get syncFailureConfirmationExpired =>
      'Confirmation expired. Create a new invitation.';

  @override
  String get syncFailurePairingCancelled => 'Pairing was cancelled.';

  @override
  String get syncFailureRequestClosed => 'The request is already closed.';

  @override
  String get syncFailurePairingDidNotComplete =>
      'The other device did not finish pairing. Create a new invitation.';

  @override
  String get syncFailurePairingDeclined => 'Pairing was declined.';

  @override
  String get syncFailureAccessRevoked => 'The device’s access was revoked.';

  @override
  String get syncFailureDeviceNotPaired => 'The device is not paired.';

  @override
  String get syncFailureFinishSpaceSetup =>
      'Finish setting up the sync space first.';

  @override
  String get syncFailureAccessNotConfirmed =>
      'The other device did not confirm access. Pair the devices again.';

  @override
  String get syncFailureConflictOwnerOnly =>
      'Only the device that started the sync can resolve this conflict.';

  @override
  String get syncFailureCertificateChanged =>
      'The device’s certificate has changed.';

  @override
  String get syncFailurePeerBusy => 'The other device is already syncing.';

  @override
  String get syncFailurePeerStorageFailed =>
      'Could not read or save notes or Canvas boards on the other device.';

  @override
  String get syncFailureRequestDenied =>
      'The device declined the request. Check the invitation and access.';

  @override
  String get syncFailureSpaceNotSet => 'The sync space has not been set up.';

  @override
  String get syncFailureInvitationUsed =>
      'The invitation has expired or was already used.';

  @override
  String get syncFailureNotAuthorized => 'The device is not authorized.';

  @override
  String get syncFailureDifferentSpaces =>
      'The devices belong to different sync spaces.';

  @override
  String get syncFailureMatchVersions =>
      'Install the same version of Pulse on both devices.';

  @override
  String get syncFailureNoUniqueCanvasIds =>
      'Some Canvas cards or links lack unique IDs.';

  @override
  String get syncFailureMissingLinkedCard =>
      'A board link points to a missing card. Include the card or remove the link.';

  @override
  String get syncFailureRecordIdChanged =>
      'The selected fields change the record ID.';

  @override
  String get syncFailureSaveReceiveFailed =>
      'Could not save receiving settings.';

  @override
  String syncFailureUnreachable(String endpoint) {
    return 'Could not connect to $endpoint. Check the address, receiving in Pulse, and local network access in your VPN.';
  }

  @override
  String syncFailureTimeout(String endpoint) {
    return 'The device at $endpoint did not respond in time. Check receiving in Pulse and local network access in your VPN.';
  }

  @override
  String get syncFailureConflictChanged =>
      'The record changed. Open the conflict again.';

  @override
  String get syncFailureNoteTooLarge =>
      'A Markdown note exceeds the 1 MB sync limit.';

  @override
  String get syncFailureNotesDifferOnlyByCase =>
      'Some names in the Notes folder differ only in letter case.';

  @override
  String get syncFailureNotesFolderChanged =>
      'The Notes folder is unavailable or its contents changed. Sync again.';

  @override
  String get syncFailureCannotMergeVersions =>
      'These versions cannot be merged. Refresh the conflict list.';

  @override
  String get syncFailureBoardChanged =>
      'A Canvas board changed during sync. Sync again.';

  @override
  String get syncFailureCanvasTooLarge =>
      'A Canvas file exceeds the 1 MiB sync limit.';

  @override
  String get syncFailureCanvasLinkFailed =>
      'Could not link a Canvas card to a file in the Notes folder.';

  @override
  String get syncFailureCanvasFileUnavailable =>
      'The Canvas card’s file path is unavailable on this device.';

  @override
  String get syncActionFailed =>
      'Could not complete the action. Your data was kept on this device.';

  @override
  String get syncExchangeActionFailed => 'Could not finish syncing.';

  @override
  String get syncReceiveChangeFailed =>
      'Could not change local network receiving.';

  @override
  String get syncPairRequestFailed => 'Could not request pairing.';

  @override
  String get syncCreateQrFailed => 'Could not create a pairing QR code.';

  @override
  String get syncPairQrFailed => 'Could not pair using the QR code.';

  @override
  String get syncReceiveIpChangeFailed =>
      'Could not change the IP address for receiving.';

  @override
  String get syncConfirmPairingFailed => 'Could not confirm pairing.';

  @override
  String get syncLoadConflictsFailed => 'Could not load conflicts.';

  @override
  String get syncApplyVersionFailed => 'Could not apply this version.';

  @override
  String get syncSaveChoicesFailed =>
      'Could not save the selected values. Check links and dates or refresh the conflict list.';

  @override
  String get syncChoicesInvalid =>
      'The selected values are incompatible. Check dates, links, and card types.';

  @override
  String get workLogRemove => 'Delete work log';

  @override
  String get workLogUnderMinute => '< 1 min';

  @override
  String workLogCount(int count) {
    return 'Work logs · $count';
  }

  @override
  String workLogToday(String duration) {
    return 'Today: $duration';
  }

  @override
  String workLogShowMore(int count) {
    return 'Show more ($count)';
  }

  @override
  String workLogDateLabel(String date, String time) {
    return 'Date: $date, $time';
  }

  @override
  String workLogStartTime(String time) {
    return 'Start: $time';
  }

  @override
  String workLogEndTime(String time) {
    return 'End: $time';
  }

  @override
  String get workLogTimePair =>
      'Set both the start and end times or clear them.';

  @override
  String get workLogSaveFailed => 'Could not save the work log. Try again.';

  @override
  String get taskAttachExistingFailed =>
      'Could not link the task. Check the link and try again.';

  @override
  String get workLogsLoadFailed => 'Could not load work logs';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get workLogNoDescription => 'No description';

  @override
  String get workLogs => 'Work logs';

  @override
  String get workLogNoTime => 'No time recorded';

  @override
  String get workLogUpdateFailed => 'Could not save changes.';

  @override
  String get workLogsHeading => 'Work logs';

  @override
  String get workLogAdd => 'Add work log';

  @override
  String get workLogEdit => 'Edit work log';

  @override
  String get workLogsEmpty => 'No work logs for this task';

  @override
  String get workLogDescription => 'Work log description';

  @override
  String get workLogDescriptionHint => 'What did you work on?';

  @override
  String get workLogEnd => 'End';

  @override
  String get workLogWithoutTime => 'Clear time';

  @override
  String get taskPrevious => 'Previous task';

  @override
  String get taskNext => 'Next task';

  @override
  String get taskLinks => 'Linked tasks';

  @override
  String get taskSequence => 'Task sequence';

  @override
  String get taskAddPrevious => 'Add previous task';

  @override
  String get taskCurrent => 'Current task';

  @override
  String get taskNoLink => 'No link';

  @override
  String get taskUnlink => 'Remove link';

  @override
  String get taskUnlinkFailed => 'Could not remove the link.';

  @override
  String get taskNoLinkCandidates => 'No tasks available';

  @override
  String get taskLinkChangeFailed =>
      'Could not change the link. Reopen the task list and try again.';

  @override
  String get taskPickerSearch => 'Search by title…';

  @override
  String get taskPickerLinkExisting => 'Link existing task';

  @override
  String get taskPickerSearchOrCreate => 'Find or create a task…';

  @override
  String taskPickerCreate(String title) {
    return 'Create “$title”';
  }

  @override
  String get taskAttachExistingSubtask => 'Attach existing subtask';

  @override
  String get taskAttachExisting => 'Attach existing task';

  @override
  String get taskNoSubtaskCandidates => 'No tasks available as subtasks';

  @override
  String get taskNoUnassignedToAttach => 'No tasks without a project';

  @override
  String quickTaskSavedMany(int count) {
    return 'Tasks added: $count';
  }

  @override
  String quickTaskPartialSave(int count) {
    return 'Saved $count. The remaining tasks are still in the note so you can try again.';
  }

  @override
  String quickTaskDraftCount(int count) {
    return 'Task drafts · $count';
  }

  @override
  String quickTaskUnknownProject(String name) {
    return 'Project “$name” was not found. Choose a project.';
  }

  @override
  String quickTaskDuplicateProject(String name) {
    return 'Several projects are named “$name”. Choose the one you want.';
  }

  @override
  String quickTaskDeadlineOn(String date) {
    return 'Deadline $date';
  }

  @override
  String quickTaskStartAt(String time) {
    return 'Start · $time';
  }

  @override
  String quickTaskEndAt(String time) {
    return 'End · $time';
  }

  @override
  String get quickTaskDuplicateField =>
      'A field is specified more than once for this task.';

  @override
  String get quickTaskInvalidDate => 'Check the task date.';

  @override
  String get quickTaskInvalidDeadline => 'Check the deadline date.';

  @override
  String get quickTaskInvalidTime => 'Check the task time.';

  @override
  String get quickTaskMissingProjectName => 'Enter a project name.';

  @override
  String get quickTaskMissingTitle => 'Add a task title.';

  @override
  String get quickTaskSaveFailed => 'Could not save the tasks. Try again.';

  @override
  String get quickTaskTitle => 'Quick entry';

  @override
  String get quickTaskSavedOne => 'Task created';

  @override
  String get quickTaskDate => 'Task date';

  @override
  String get quickTaskLoadingProjects => 'Loading projects…';

  @override
  String get quickTaskNoProjects => 'No projects yet.';

  @override
  String get quickTaskExample =>
      'Finish homework tomorrow at 7 am, project: Study';

  @override
  String get quickTaskInputHelp =>
      'Press space to turn a recognized field into a chip. Start each task on a new line.';

  @override
  String get quickTaskAddOne => 'Add task';

  @override
  String get quickTaskAddMany => 'Add tasks';

  @override
  String get quickTaskEditTitle => 'Edit title';

  @override
  String get quickTaskEditDate => 'Edit date';

  @override
  String get quickTaskEditTime => 'Edit time';

  @override
  String get quickTaskEditDeadline => 'Edit deadline';

  @override
  String get quickTaskEditPriority => 'Edit priority';

  @override
  String get quickTaskEditProject => 'Edit project';

  @override
  String get quickTaskUntitled => 'Untitled';

  @override
  String get quickTaskTimeLabel => 'Time';

  @override
  String get quickTaskTime => 'Task time';

  @override
  String get quickTaskAddEnd => 'Add end time';

  @override
  String get quickTaskClearEnd => 'Remove end time';

  @override
  String get quickTaskTimeOrder => 'The end time must be after the start time.';

  @override
  String get clearTime => 'Clear time';

  @override
  String get canvasPngFailed => 'Could not create the PNG image.';

  @override
  String get syncCancel => 'Cancel sync';

  @override
  String get syncCancelling => 'Cancelling sync…';

  @override
  String get syncCancelled => 'Sync cancelled';

  @override
  String get syncCancelFailed => 'Could not cancel sync. Try again.';

  @override
  String get projectStructure => 'Structure';

  @override
  String get projectTypeLabel => 'Project';

  @override
  String get projectProgressTitle => 'Project progress';

  @override
  String get projectTasksTotal => 'Total tasks';

  @override
  String get projectSubprojectsTotal => 'Subprojects';

  @override
  String get projectDeadlines => 'Deadlines';

  @override
  String get projectFilters => 'Filters';

  @override
  String get projectSort => 'Sort';

  @override
  String get projectFilterCompletion => 'Completion';

  @override
  String get projectFilterOpen => 'Unfinished';

  @override
  String get projectFilterDeadline => 'Deadline';

  @override
  String get projectFilterScheduled => 'With deadline';

  @override
  String get projectFilterOverdue => 'Overdue';

  @override
  String get projectFilterNoDeadline => 'Without deadline';

  @override
  String get projectSortOriginal => 'Default order';

  @override
  String get projectSortDeadline => 'By deadline';

  @override
  String get projectSortProgress => 'By progress';

  @override
  String get newNotesFolder => 'New folder';

  @override
  String get folderName => 'Folder name';

  @override
  String get folderNameConflict =>
      'A file or folder with this name already exists here.';

  @override
  String get folderInvalidName =>
      'Enter a valid folder name without a path or special characters.';

  @override
  String folderCreateError(String details) {
    return 'Could not create folder: $details';
  }

  @override
  String get moveNoteToFolder => 'Move to folder…';

  @override
  String noteMoveError(String details) {
    return 'Could not move note: $details';
  }

  @override
  String get notesRootFolder => 'Notes';

  @override
  String get emptyNotesFolder => 'Empty folder';

  @override
  String folderNoteCount(int count) {
    return 'Notes: $count';
  }

  @override
  String folderChildCount(int count) {
    return 'Folders: $count';
  }

  @override
  String get projectResources => 'Resources';

  @override
  String get projectNoResources =>
      'Add files, notes or canvases to this project';

  @override
  String get resourceAddFile => 'Add file';

  @override
  String get resourceLinkExisting => 'Link resource';

  @override
  String get resourceCreateCanvas => 'Create project canvas';

  @override
  String get resourceExtendCanvas => 'Add missing project items';

  @override
  String get resourceDetach => 'Unlink from project';

  @override
  String get resourceCopy => 'Create a copy';

  @override
  String get resourceUnavailable => 'Source unavailable';

  @override
  String get resourceOpenExternal => 'Open file';

  @override
  String get resourceSearch => 'Search resources...';

  @override
  String get resourceAll => 'All resources';

  @override
  String get resourceCategoryNotes => 'Notes';

  @override
  String get resourceCategoryCanvases => 'Canvases / Graphs';

  @override
  String get resourceCategoryImages => 'Images';

  @override
  String get resourceCategoryTables => 'Tables';

  @override
  String get resourceCategoryDocuments => 'Documents (PDF)';

  @override
  String get resourceCategoryOther => 'Other';

  @override
  String get resourceSortUpdated => 'Updated ↓';

  @override
  String get resourceSortName => 'Name';

  @override
  String get resourceSortType => 'Type';

  @override
  String get resourceSort => 'Sort resources';

  @override
  String get resourceGridView => 'Grid view';

  @override
  String get resourceListView => 'List view';

  @override
  String get resourceNewNote => 'New note';

  @override
  String get resourceNoteTitle => 'Note title';

  @override
  String get resourceNewCanvas => 'New canvas';

  @override
  String get resourceAddImage => 'Add image';

  @override
  String get resourceAddTable => 'Add table';

  @override
  String get resourceUpload => 'Upload file';

  @override
  String get resourcePinned => 'Pinned';

  @override
  String get resourcePin => 'Pin';

  @override
  String get resourceUnpin => 'Unpin';

  @override
  String get resourceNoMatches => 'No resources match your filters';

  @override
  String get resourceHideSidebar => 'Hide resource categories';

  @override
  String get resourceShowSidebar => 'Show resource categories';

  @override
  String get projectResizePanel =>
      'Drag to resize the project panel. Double-click to reset';

  @override
  String get resourceSyncLimit =>
      'File saved locally. Attachment sync supports files up to 32 MiB.';

  @override
  String get projectExpand => 'Expand branch';

  @override
  String get projectCollapse => 'Collapse branch';

  @override
  String get projectNoDeadlines => 'No deadlines in this branch';

  @override
  String projectOverdueDate(String date) {
    return 'Overdue · $date';
  }

  @override
  String projectSubprojectCount(int count) {
    return 'Subprojects: $count';
  }

  @override
  String get libraryLinks => 'Links';

  @override
  String get linksSubtitle =>
      'Web resources, organized in your Pulse/Links folder';

  @override
  String get newLink => 'New link';

  @override
  String get linkTitle => 'Title';

  @override
  String get linkUrl => 'URL';

  @override
  String get linkDescription => 'Description';

  @override
  String get linkPreviewUrl => 'Preview image URL (optional)';

  @override
  String get linkOpen => 'Open link';

  @override
  String get linkCopy => 'Copy link';

  @override
  String get linkCopied => 'Link copied';

  @override
  String get linkRelatedNotes => 'Related notes';

  @override
  String get linkChooseNotes => 'Choose related notes';

  @override
  String get linkInvalid => 'Invalid link data';

  @override
  String get linkEmpty => 'No links here yet';

  @override
  String get linkSearch => 'Search links…';

  @override
  String get linkDeleteTitle => 'Delete this link?';

  @override
  String get linkDeleteBody =>
      'The .link file will be deleted. The linked resource and notes will be kept.';

  @override
  String get linkValidation => 'Enter a title and a valid HTTP(S) URL.';

  @override
  String get linkAdded => 'Added';

  @override
  String get linkFavorite => 'Favorite';

  @override
  String get linkFolder => 'New folder';

  @override
  String get linkMove => 'Move to folder';

  @override
  String get linkGallery => 'Gallery';

  @override
  String get linkList => 'List';

  @override
  String get linkEdit => 'Edit link';

  @override
  String get linkUnavailableNote => 'Note unavailable';

  @override
  String get linkSaveError => 'Could not save the link. Refresh and retry.';

  @override
  String get canvasFilterGroups => 'Filter groups';

  @override
  String get createCanvasFilterGroup => 'Create filter group';

  @override
  String get canvasFilterGroupName => 'Group name';

  @override
  String get canvasFilterGroupHelp =>
      'Hide or show the selected cards together.';

  @override
  String get hideCanvasFilterGroup => 'Hide group';

  @override
  String get showCanvasFilterGroup => 'Show group';

  @override
  String get removeCanvasFilterGroup => 'Remove group';

  @override
  String get addToCanvasFilterGroup => 'Add to filter group…';

  @override
  String get canvasNoFilterGroupMembership => 'Not in any groups';

  @override
  String removeFromNamedCanvasFilterGroup(String group) {
    return 'Remove from “$group”';
  }

  @override
  String get libraryForward => 'Forward';

  @override
  String get librarySubtitle => 'All your notes, links and files in one place';

  @override
  String get libraryAddResource => 'Add resource';

  @override
  String get libraryUp => 'Parent folder';

  @override
  String libraryItemCount(int count) {
    return 'Items: $count';
  }

  @override
  String get resourceRenameFolder => 'Rename folder';

  @override
  String get resourceDeleteFolder => 'Delete folder';

  @override
  String resourceDeleteFilePrompt(String name) {
    return '“$name” will be moved to the trash. You can restore it from Resources.';
  }

  @override
  String get resourceTrash => 'Trash';

  @override
  String get resourceTrashEmpty => 'Trash is empty';

  @override
  String get resourceTrashClear => 'Empty trash';

  @override
  String get resourceTrashClearPrompt =>
      'Permanently delete all attachments and reference records in the trash?';

  @override
  String get resourceTrashRestore => 'Restore';

  @override
  String get resourceTrashPurge => 'Delete permanently';

  @override
  String resourceTrashPurgePrompt(String name) {
    return 'Permanently delete “$name” from disk?';
  }

  @override
  String resourceTrashPurgeLinkPrompt(String name) {
    return 'Permanently remove the reference to “$name” from the trash? Only the reference record will be deleted.';
  }

  @override
  String get resourceTrashUnknownFolder =>
      'Original folder unknown. Restore to the attachments root.';

  @override
  String get resourceTrashConflict =>
      'The folder already contains a file with that name. Rename it before restoring.';

  @override
  String resourceTrashError(String details) {
    return 'Could not update the trash: $details';
  }

  @override
  String get resourceDeleteFileLink => 'Remove file reference';

  @override
  String resourceDeleteFileLinkPrompt(String name) {
    return 'Remove the reference to “$name” from the library?';
  }

  @override
  String resourceDeleteFileError(String details) {
    return 'Could not delete the file: $details';
  }

  @override
  String resourceDeleteFolderPrompt(String name) {
    return 'Remove “$name” and all its contents from the library? A recovery copy will be kept in Backups/ResourceFolders.';
  }

  @override
  String resourceFolderError(String details) {
    return 'Could not update the folder: $details';
  }

  @override
  String get updatesShutdownError =>
      'Pulse could not finish closing. The installer will wait. Check your data and close Pulse manually.';

  @override
  String get updatesAutomatic => 'Automatically check for updates';

  @override
  String get updatesAutomaticHelp =>
      'Once a day. Installation requires your confirmation.';

  @override
  String get updatesWindow => 'Pulse updates';

  @override
  String get updatesChecking => 'Checking for updates…';

  @override
  String get updatesCheckingHelp =>
      'Looking for the latest stable release on GitHub.';

  @override
  String get updatesCurrent => 'You’re up to date';

  @override
  String get updatesCurrentHelp =>
      'There are no newer stable releases of Pulse.';

  @override
  String get updatesAvailable => 'An update is available';

  @override
  String get updatesAvailableHelp =>
      'Pulse will verify the downloaded installer and ask before closing.';

  @override
  String get updatesManualHelp =>
      'This release is available on GitHub. Automatic installation is not available for this version.';

  @override
  String get updatesAndroidHelp =>
      'Open the GitHub release and download the file ending in -android.apk. Confirm installation in Android.';

  @override
  String get updatesAndroidTestHelp =>
      'This build uses a test key. Before switching to the main APK, export a full ZIP outside the app and verify that it restores. Keep Pulse installed until then.';

  @override
  String get updatesAndroidPending => 'APK not published yet';

  @override
  String get updatesAndroidPendingHelp =>
      'A newer Pulse release exists, but the main Android APK is not available yet. Check again later.';

  @override
  String get updatesConnection => 'Couldn’t reach GitHub';

  @override
  String get updatesOfflineHelp =>
      'Check your internet connection and try again.';

  @override
  String get updatesUnavailable => 'Couldn’t check for updates';

  @override
  String get updatesUnavailableHelp =>
      'GitHub didn’t return release information. Try again later.';

  @override
  String get updatesInvalidHelp =>
      'The update information is incomplete or invalid. You can check the release on GitHub.';

  @override
  String get updatesOpen => 'Open on GitHub';

  @override
  String get updatesDownload => 'Download update';

  @override
  String get updatesLater => 'Later';

  @override
  String get updatesDone => 'Done';

  @override
  String get updatesDownloadError =>
      'Couldn’t start the download. Please try again.';

  @override
  String get updatesCheck => 'Check for updates';

  @override
  String get updatesCurrentVersion => 'Current version';

  @override
  String get updatesError =>
      'Could not check for updates. Please try again later.';

  @override
  String get updatesInstallTitle => 'Install Pulse update';

  @override
  String get updatesCloseEditors =>
      'Save your changes and close open dialogs and editors, then try installing again.';

  @override
  String get updatesInstallPrompt =>
      'Save any unfinished edits before continuing. Pulse will finish pending writes, close and start the update installer.';

  @override
  String get updatesInstall => 'Install update';

  @override
  String get updatesSaveError =>
      'Could not finish saving your data. The update was cancelled.';
}
