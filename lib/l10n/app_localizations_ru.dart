// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get themeSaveError =>
      'Не удалось сохранить тему. Восстановлен предыдущий сохранённый вариант.';

  @override
  String get appTheme => 'Тема оформления';

  @override
  String get themeSystem => 'Системная';

  @override
  String get themeSystemHelp => 'Следовать настройкам устройства';

  @override
  String get themeLight => 'Светлая';

  @override
  String get themeDark => 'Тёмная';

  @override
  String get accentColor => 'Акцентный цвет';

  @override
  String get accentColorHelp =>
      'Цвет применяется сразу и сохраняется. Оттенки интерфейса подстраиваются для читаемости.';

  @override
  String get accentCustomColor => 'Свой цвет';

  @override
  String get accentPreview => 'Предпросмотр';

  @override
  String get accentReset => 'Вернуть оранжевый';

  @override
  String get accentSaveError =>
      'Не удалось сохранить цвет. Восстановлен предыдущий сохранённый вариант.';

  @override
  String get accentOrange => 'Оранжевый';

  @override
  String get accentBlue => 'Синий';

  @override
  String get accentViolet => 'Фиолетовый';

  @override
  String get accentGreen => 'Зелёный';

  @override
  String get accentCyan => 'Голубой';

  @override
  String get accentRose => 'Розовый';

  @override
  String get accentAmber => 'Янтарный';

  @override
  String get noteChooseNoteLink => 'Ссылка на заметку';

  @override
  String get noteChooseFileLink => 'Ссылка на файл';

  @override
  String get notePickDeviceFile => 'Выбрать с устройства';

  @override
  String get noteLocalLinksEmpty => 'Ничего не найдено';

  @override
  String get noteLinkSavedTab => 'Saved';

  @override
  String get noteLinkQuick => 'Quick';

  @override
  String get noteLinkOpenError => 'Не удалось открыть ссылку';

  @override
  String get noteSavedLinkUnavailable => 'Сохранённая ссылка недоступна';

  @override
  String get noteSharedLinkHint =>
      'Название и адрес общие. Изменения появятся во всех заметках с этой ссылкой.';

  @override
  String get noteSavedLinks => 'Сохранённые ссылки';

  @override
  String get noteSaveLinkToLibrary => 'Сохранить в Links';

  @override
  String get noteLinkAlreadySaved => 'Уже в сохранённых ссылках';

  @override
  String get noteLinkSaved => 'Ссылка сохранена в Links';

  @override
  String get noteNoMatchingLinks => 'Подходящих ссылок нет';

  @override
  String get noteInvalidAddress => 'Введите адрес ссылки или путь к файлу';

  @override
  String get noteTextStyle => 'Стиль текста';

  @override
  String get noteParagraph => 'Текст';

  @override
  String noteHeading(int level) {
    return 'Заголовок $level';
  }

  @override
  String get noteBold => 'Полужирный';

  @override
  String get noteItalic => 'Курсив';

  @override
  String get noteUnderline => 'Подчёркнутый';

  @override
  String get noteStrike => 'Зачёркнутый';

  @override
  String get noteInlineCode => 'Код в строке';

  @override
  String get noteCodeBlock => 'Блок кода';

  @override
  String get noteBulletList => 'Маркированный список';

  @override
  String get noteNumberedList => 'Нумерованный список';

  @override
  String get noteTaskList => 'Список задач';

  @override
  String get noteQuote => 'Цитата';

  @override
  String get noteInsertLink => 'Вставить ссылку';

  @override
  String get noteInsertImage => 'Вставить изображение';

  @override
  String get noteInsertTable => 'Вставить таблицу';

  @override
  String get noteInsertWidget => 'Вставить виджет';

  @override
  String get noteWidgetCounter => 'Счётчик';

  @override
  String get noteWidgetCard => 'Трекер воды';

  @override
  String get noteWidgetExpenses => 'Журнал расходов';

  @override
  String get noteWidgetLinked => 'Связанные виджеты';

  @override
  String get noteWidgetSource => 'Источник';

  @override
  String get noteWidgetUses => 'Общие данные';

  @override
  String get noteWidgetExportLinks =>
      'Сохранить .widget со ссылками на источники';

  @override
  String get noteWidgetCopyLinks => 'Копировать YAML со ссылками на источники';

  @override
  String get noteWidgetNoEntries => 'Пока нет записей';

  @override
  String get noteWidgetSearch => 'Поиск в списке';

  @override
  String get noteWidgetPreviousPoint => 'Предыдущая точка';

  @override
  String get noteWidgetNextPoint => 'Следующая точка';

  @override
  String get noteWidgetSort => 'Сортировка списка';

  @override
  String get noteWidgetDefaultOrder => 'По умолчанию';

  @override
  String get noteWidgetAsc => 'По возрастанию';

  @override
  String get noteWidgetDesc => 'По убыванию';

  @override
  String get noteWidgetNoMatches => 'Нет совпадений';

  @override
  String get noteWidgetNoData => 'Нет данных';

  @override
  String get noteWidgetBlank => 'Без значения';

  @override
  String get noteWidgetOtherGroups => 'Другие группы';

  @override
  String get noteWidgetInvalidShares =>
      'Для долей нужны неотрицательные значения с суммой больше нуля.';

  @override
  String get noteWidgetMore => 'Показать ещё';

  @override
  String get noteWidgetDeleteEntry => 'Удалить эту запись?';

  @override
  String get noteWidgetRequired => 'Заполните поле';

  @override
  String get noteWidgetNumber => 'Введите число';

  @override
  String get noteWidgetInteger => 'Введите целое число';

  @override
  String get noteWidgetDate => 'Введите дату в формате ГГГГ-ММ-ДД';

  @override
  String get noteWidgetFull => 'Достигнут лимит записей';

  @override
  String get noteWidgetStale => 'Карточка изменилась. Откройте форму заново.';

  @override
  String get noteWidgetTooLarge =>
      'Виджет не помещается в блок. Сократите текст или перенесите часть записей.';

  @override
  String get noteWidgetImport => 'Из файла .widget';

  @override
  String noteWidgetInvalid(String field) {
    return 'Проверьте виджет в исходнике. $field';
  }

  @override
  String get noteWidgetFileError =>
      'Не удалось прочитать файл .widget в UTF-8.';

  @override
  String get noteWidgetCopy => 'Копировать YAML с текущими значениями';

  @override
  String get noteWidgetCopied => 'YAML виджета скопирован';

  @override
  String get noteWidgetExport => 'Сохранить .widget с текущими значениями';

  @override
  String get noteWidgetExported => 'Файл .widget сохранён';

  @override
  String get noteWidgetShareError =>
      'Не удалось скопировать или сохранить виджет.';

  @override
  String get noteUndo => 'Отменить';

  @override
  String get noteRedo => 'Повторить';

  @override
  String get noteLinkAddress => 'Адрес ссылки';

  @override
  String get noteImageAddress => 'Адрес или путь к изображению';

  @override
  String get noteLinkLabel => 'Подпись';

  @override
  String noteColumn(int number) {
    return 'Столбец $number';
  }

  @override
  String get noteFormatBodyOnly =>
      'Форматирование доступно для основного текста заметки.';

  @override
  String get noteTagsLabel => 'Теги';

  @override
  String get noteAllTags => 'Все теги';

  @override
  String get notePropertiesTitle => 'Свойства';

  @override
  String get noteCreatedLabel => 'Создано';

  @override
  String get noteModifiedLabel => 'Изменено';

  @override
  String get noteProjectLoading => 'Загрузка…';

  @override
  String get noteProjectUnavailable => 'Проект недоступен';

  @override
  String get removeFromNote => 'Убрать из заметки';

  @override
  String get noteAddTags => 'Добавить теги';

  @override
  String get noteLinkProject => 'Связать с проектом';

  @override
  String noteMissingProject(String id) {
    return 'Недоступный проект ($id)';
  }

  @override
  String get noteProjectsLoadError => 'Не удалось загрузить проекты';

  @override
  String noteYamlError(String details) {
    return 'Ошибка в свойствах YAML. Исправьте исходник: $details';
  }

  @override
  String get projectNoLinkedNotes =>
      'Связанных заметок пока нет. Добавьте этот проект в свойствах заметки в Library.';

  @override
  String get navPulse => 'ПУЛЬС';

  @override
  String get navWorkspace => 'ПРОСТРАНСТВО';

  @override
  String get navTasks => 'ЗАДАЧИ';

  @override
  String get navProjects => 'ПРОЕКТЫ';

  @override
  String get navLibrary => 'БИБЛИОТЕКА';

  @override
  String get settings => 'Настройки';

  @override
  String get generalSettings => 'Основные';

  @override
  String get darkTheme => 'Тёмная тема';

  @override
  String get darkThemeHelp => 'Включить ночное оформление';

  @override
  String get notifications => 'Уведомления';

  @override
  String get notificationsHelp => 'Получать push-уведомления';

  @override
  String get preferences => 'Предпочтения';

  @override
  String get appLanguage => 'Язык приложения';

  @override
  String get systemLanguage => 'Как в системе';

  @override
  String get languageSaveError =>
      'Не удалось сохранить язык приложения. Попробуйте ещё раз.';

  @override
  String get blurEffect => 'Эффект размытия (Blur)';

  @override
  String get blurEffectHelp => 'Включить размытие стеклянных панелей';

  @override
  String get aboutSystem => 'О системе';

  @override
  String get aboutApp => 'О программе';

  @override
  String get githubRepository => 'Исходный код на GitHub';

  @override
  String get githubOpenError =>
      'Не удалось открыть GitHub. Скопируйте ссылку и откройте её в браузере.';

  @override
  String get graphSettings => 'Граф';

  @override
  String get databaseSettings => 'База данных';

  @override
  String get obsidianSettings => 'Интеграция с Obsidian';

  @override
  String get obsidianVaultPath => 'Путь к хранилищу Obsidian (Vault)';

  @override
  String get syncSettings => 'Локальная синхронизация';

  @override
  String get startupFailed => 'Не удалось запустить Pulse';

  @override
  String get startupDatabaseUnavailable =>
      'Не удалось открыть базу данных Pulse.';

  @override
  String get databaseInaccessible => 'Файл базы данных недоступен';

  @override
  String get databaseInvalidPath => 'Выберите локальный файл SQLite';

  @override
  String get databaseNewerVersion =>
      'Для этой базы нужна более новая версия Pulse';

  @override
  String get databaseInvalidFile =>
      'Выбранный файл не содержит базу данных Pulse';

  @override
  String get selectDatabaseFile => 'Выбрать файл базы данных';

  @override
  String get openFile => 'Открыть';

  @override
  String get retry => 'Повторить';

  @override
  String get startingApp => 'Запускаем…';

  @override
  String get newTask => 'Новая задача';

  @override
  String get createSubtask => 'Создать подзадачу';

  @override
  String get editTask => 'Редактирование задачи';

  @override
  String get taskTitle => 'Название задачи';

  @override
  String get save => 'Сохранить';

  @override
  String get taskDescription => 'Описание';

  @override
  String get taskSetDay => 'Выбрать день';

  @override
  String get taskSetStartTime => 'Время начала';

  @override
  String get taskSetEndTime => 'Время окончания';

  @override
  String get taskStartsAt => 'Начало';

  @override
  String get taskEndsAt => 'Окончание';

  @override
  String get taskNoDate => 'Без даты';

  @override
  String get time => 'Время';

  @override
  String get taskStatus => 'Статус';

  @override
  String get taskStatusInbox => 'Входящие';

  @override
  String get taskStatusToDo => 'К выполнению';

  @override
  String get taskStatusInProgress => 'В работе';

  @override
  String get taskStatusDone => 'Готово';

  @override
  String get projects => 'Проекты';

  @override
  String get chooseProject => 'Выбрать проект';

  @override
  String get noProject => 'Без проекта';

  @override
  String get taskDueDate => 'Дедлайн';

  @override
  String get choose => 'Выбрать';

  @override
  String get deleteTask => 'Удалить задачу';

  @override
  String get taskSaveError =>
      'Не удалось сохранить изменения. Попробуйте ещё раз.';

  @override
  String get taskMoveError => 'Не удалось перенести задачу';

  @override
  String get taskStatusError => 'Не удалось изменить статус задачи';

  @override
  String get taskLoadError => 'Не удалось загрузить задачи';

  @override
  String get refreshTasks => 'Обновить список задач';

  @override
  String get unscheduledTasks => 'Задачи без дня';

  @override
  String get hideUnscheduledTasks => 'Скрыть задачи без дня';

  @override
  String get dropToUnschedule => 'Перетащите, чтобы убрать дату';

  @override
  String get hideTasksWithoutTime => 'Скрыть задачи без времени';

  @override
  String get showTasksWithoutTime => 'Показать задачи без времени';

  @override
  String get verticalWeekDays => 'Дни по вертикали';

  @override
  String get horizontalWeekDays => 'Дни по горизонтали';

  @override
  String get taskListView => 'Список';

  @override
  String get taskCalendarView => 'Календарь';

  @override
  String get taskTimeBlock => 'Таймблок';

  @override
  String get taskDurationDragHint => 'Протяните по дням, чтобы создать задачу';

  @override
  String get taskNoDuration => 'Длительных задач нет';

  @override
  String get taskTypeAll => 'Все';

  @override
  String get taskTypeOnce => 'Разовые';

  @override
  String get taskTypeFixed => 'Жёсткое время';

  @override
  String get taskTypeDuration => 'Длительные';

  @override
  String get taskTypeMulti => 'Многодневные';

  @override
  String taskMoreOnDay(Object count) {
    return '+$count ещё';
  }

  @override
  String get taskMinutesLabel => 'Длительность в минутах';

  @override
  String taskProgressLabel(Object done, Object total) {
    return 'Выполнено $done из $total';
  }

  @override
  String taskPlanned(Object time) {
    return 'Запланировано $time';
  }

  @override
  String get taskKanbanView => 'Канбан';

  @override
  String get kanbanFilters => 'Фильтры канбана';

  @override
  String get kanbanShowUndatedTasks => 'Показывать задачи без даты';

  @override
  String get addTask => 'Создать задачу';

  @override
  String get noTasks => 'Нет задач';

  @override
  String get dayView => 'День';

  @override
  String get weekView => 'Неделя';

  @override
  String get monthView => 'Месяц';

  @override
  String get previousDay => 'Предыдущий день';

  @override
  String get nextDay => 'Следующий день';

  @override
  String get today => 'Сегодня';

  @override
  String get hierarchy => 'Иерархия';

  @override
  String get clearSelection => 'Снять выделение';

  @override
  String get delete => 'Удалить';

  @override
  String get markDone => 'Завершить';

  @override
  String taskDateRange(String start, String end) {
    return 'Период: $start — $end';
  }

  @override
  String workspaceArea(int number, String label) {
    return 'Область $number · $label';
  }

  @override
  String get layoutEdit => 'Изменить';

  @override
  String get layoutDone => 'Готово';

  @override
  String get pulseWidgetLibrary => 'Библиотека виджетов';

  @override
  String get pulseBoardLayouts => 'Макеты Pulse';

  @override
  String get pulseBoardOverview => 'Обзор';

  @override
  String get pulseBoardDaily => 'Дела на день';

  @override
  String get pulseBoardSaveCopy => 'Сохранить макет как…';

  @override
  String get pulseBoardLayoutName => 'Название макета';

  @override
  String get pulseBoardDuplicateName => 'Макет с таким названием уже есть';

  @override
  String get pulseBoardSaveError => 'Не удалось сохранить макет Pulse';

  @override
  String get pulseBoardHelp =>
      'Тяните за заголовок, чтобы переместить виджет, за край — чтобы изменить размер.';

  @override
  String get pulseBoardAlreadyAdded => 'Уже на доске';

  @override
  String get pulseBoardNoSpace => 'На доске нет места';

  @override
  String get pulseBoardAddWidget => 'Добавить виджет';

  @override
  String get pulseBoardRemoveWidget => 'Убрать виджет с доски';

  @override
  String get pulseBoardSwap => 'Обмен местами';

  @override
  String get pulseBoardBlocked => 'Пересечение запрещено';

  @override
  String get pulseMorning => 'Доброе утро!';

  @override
  String pulseMorningWithName(String name) {
    return 'Доброе утро, $name!';
  }

  @override
  String get pulseGreeting => 'Добрый день!';

  @override
  String pulseGreetingWithName(String name) {
    return 'Добрый день, $name!';
  }

  @override
  String get pulseEvening => 'Добрый вечер!';

  @override
  String pulseEveningWithName(String name) {
    return 'Добрый вечер, $name!';
  }

  @override
  String get pulseNight => 'Доброй ночи!';

  @override
  String pulseNightWithName(String name) {
    return 'Доброй ночи, $name!';
  }

  @override
  String get personalization => 'Персонализация';

  @override
  String get welcomeSkip => 'Пропустить';

  @override
  String get welcomeStart => 'Начать';

  @override
  String get welcomeName => 'Как к вам обращаться?';

  @override
  String get welcomeNameHint => 'Имя или псевдоним';

  @override
  String get welcomeHelp => 'Всё можно изменить в настройках';

  @override
  String get welcomeLayout => 'Макет Pulse';

  @override
  String get welcomeCurrent => 'Текущий';

  @override
  String get welcomeReplace => 'Заменить текущий макет?';

  @override
  String get welcomeReplaceHelp =>
      'Расположение виджетов изменится на всех размерах экрана. Сохранённые копии останутся доступны.';

  @override
  String get welcomeReplaceAction => 'Заменить';

  @override
  String get welcomeSaveError =>
      'Не удалось сохранить настройки. Попробуйте ещё раз.';

  @override
  String get pulseFocusNow => 'Фокус сейчас';

  @override
  String get pulseFocusEmpty => 'Нет задачи в фокусе';

  @override
  String get pulseWeek => '7 дней';

  @override
  String get pulseMonth => '30 дней';

  @override
  String get pulseYear => 'Год';

  @override
  String get pulseTasksDone => 'Выполнено задач';

  @override
  String get pulseAverageRate => 'Средний темп';

  @override
  String pulsePerDay(String value) {
    return '$value / день';
  }

  @override
  String pulseMinutes(int minutes) {
    return '$minutes мин';
  }

  @override
  String get workspaceEditHelp =>
      'Выберите содержимое в заголовке области. В меню ⋮ можно разделить область или закрыть её. Границы можно перетаскивать.';

  @override
  String get workspacePaneSize => 'Размер областей';

  @override
  String get workspacePaneActions => 'Действия области';

  @override
  String get workspaceSplitHorizontal => 'Разделить горизонтально';

  @override
  String get workspaceSplitVertical => 'Разделить вертикально';

  @override
  String get workspaceRestoreLayout => 'Вернуть раскладку';

  @override
  String get workspaceMaximizePane => 'Развернуть область';

  @override
  String get workspaceClosePane => 'Закрыть область';

  @override
  String get workspaceProjectTasks => 'Задачи по проектам';

  @override
  String get tasks => 'Задачи';

  @override
  String get habits => 'Привычки';

  @override
  String get statistics => 'Статистика';

  @override
  String get spheres => 'Сферы';

  @override
  String get workspaceDayCalendar => 'Календарь на день';

  @override
  String get taskUpdateError => 'Не удалось обновить задачу';

  @override
  String get workspaceSaveError =>
      'Не удалось сохранить раскладку рабочего пространства';

  @override
  String get workspaceRestoreError =>
      'Сохранённая раскладка недоступна. Открыта стандартная раскладка.';

  @override
  String get workspaceCloseError => 'Не удалось закрыть ресурсы области';

  @override
  String get apply => 'Применить';

  @override
  String get cancel => 'Отмена';

  @override
  String get projectTaskDateRange => 'Период задач';

  @override
  String get dateRangeStart => 'Начало периода';

  @override
  String get dateRangeEnd => 'Конец периода';

  @override
  String get projectTasksLoadError => 'Не удалось загрузить задачи проектов';

  @override
  String chooseProjects(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Выбрать проекты ($countString)';
  }

  @override
  String get allDates => 'Все даты';

  @override
  String get clearDateRange => 'Сбросить период';

  @override
  String get selectProjectsPrompt => 'Выберите проекты для отображения';

  @override
  String get panelProjects => 'Проекты в панели';

  @override
  String get searchProjects => 'Поиск проектов';

  @override
  String get allProjects => 'Все проекты';

  @override
  String get includeNewProjects => 'Включая новые проекты';

  @override
  String get noProjects => 'Проектов пока нет';

  @override
  String get hierarchyLoadError => 'Не удалось загрузить иерархию';

  @override
  String get taskParentError => 'Не удалось изменить родителя задачи';

  @override
  String get calendarLoadError => 'Не удалось загрузить календарь';

  @override
  String get incompleteTasks => 'Невыполненные';

  @override
  String get all => 'Все';

  @override
  String get completedTasks => 'Выполненные';

  @override
  String get noTasksOnSelectedDay => 'На выбранный день задач нет';

  @override
  String get unscheduled => 'Без расписания';

  @override
  String get tasksForDay => 'Задачи на день';

  @override
  String get reopenTask => 'Вернуть в работу';

  @override
  String get noUnscheduledTasks => 'Нет задач без дня';

  @override
  String get previousWeek => 'Предыдущая неделя';

  @override
  String get nextWeek => 'Следующая неделя';

  @override
  String get thisWeek => 'Эта неделя';

  @override
  String get zoomIn => 'Увеличить масштаб';

  @override
  String get zoomOut => 'Уменьшить масштаб';

  @override
  String get hideUnscheduledPanel => 'Скрыть панель задач без дня';

  @override
  String get showUnscheduledTasks => 'Показать задачи без дня';

  @override
  String get habitsLoadError => 'Не удалось загрузить привычки';

  @override
  String get noHabitsToday => 'На сегодня привычек нет';

  @override
  String get editHabits => 'Редактировать привычки';

  @override
  String get habitMap => 'Карта выполненных дней';

  @override
  String get noHabits => 'Привычек пока нет';

  @override
  String get habitMapHelp => 'Тап по дню — отметить или снять выполнение';

  @override
  String get closeHabitMap => 'Закрыть карту привычек';

  @override
  String habitCompletedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня',
      many: '$count дней',
      few: '$count дня',
      one: '$count день',
    );
    return '$_temp0';
  }

  @override
  String habitTodayDate(String date) {
    return 'Сегодня, $date';
  }

  @override
  String get habitEveryDay => 'Каждый день';

  @override
  String get habitWeekdays => 'По будням';

  @override
  String get habitWeekends => 'По выходным';

  @override
  String get habitUnlimited => 'Без ограничения';

  @override
  String habitWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count недели',
      many: '$count недель',
      few: '$count недели',
      one: '$count неделя',
    );
    return '$_temp0';
  }

  @override
  String get habitMorning => 'Утро';

  @override
  String get habitAfternoon => 'День';

  @override
  String get habitEvening => 'Вечер';

  @override
  String get habitAnytime => 'В любое время';

  @override
  String get habitExactTime => 'Точное время';

  @override
  String get habitSkip => 'Пропустить';

  @override
  String get habitUndoSkip => 'Отменить пропуск';

  @override
  String get habitDone => 'Отметить выполнение';

  @override
  String get habitUndoDone => 'Снять отметку';

  @override
  String get newHabit => 'Новая привычка';

  @override
  String get editHabit => 'Редактировать привычку';

  @override
  String get deleteHabit => 'Удалить привычку';

  @override
  String get habitTitle => 'Название привычки';

  @override
  String get habitWhen => 'Когда';

  @override
  String get habitCustomDays => 'Выбор дней';

  @override
  String get habitDaysOfWeek => 'Дни недели';

  @override
  String get habitDaySchedule => 'Расписание по дням';

  @override
  String get habitDuration => 'Длительность';

  @override
  String get habitReminder => 'Напоминание';

  @override
  String get habitIcon => 'Иконка';

  @override
  String get habitColor => 'Цвет';

  @override
  String get habitIconCheck => 'Галочка';

  @override
  String get habitIconWorkout => 'Тренировка';

  @override
  String get habitIconRun => 'Бег';

  @override
  String get habitIconMedicine => 'Лекарство';

  @override
  String get habitIconFood => 'Питание';

  @override
  String get habitIconReading => 'Чтение';

  @override
  String get habitIconMeditation => 'Медитация';

  @override
  String get habitIconPlant => 'Растение';

  @override
  String get habitIconSleep => 'Сон';

  @override
  String get habitIconWater => 'Вода';

  @override
  String get habitIconMood => 'Настроение';

  @override
  String get habitIconStudy => 'Учёба';

  @override
  String get habitIconComputer => 'Компьютер';

  @override
  String get habitIconDrink => 'Напиток';

  @override
  String get habitIconFinance => 'Финансы';

  @override
  String get habitColorOrange => 'Оранжевый';

  @override
  String get habitColorLavender => 'Сиреневый';

  @override
  String get habitColorLightBlue => 'Голубой';

  @override
  String get habitColorGreen => 'Зелёный';

  @override
  String get habitColorPink => 'Розовый';

  @override
  String get habitColorYellow => 'Жёлтый';

  @override
  String get habitColorCoral => 'Коралловый';

  @override
  String get habitColorTurquoise => 'Бирюзовый';

  @override
  String get statsNow => 'Сейчас';

  @override
  String get noTasksToday => 'На сегодня задач нет';

  @override
  String get statsWeeklyCompleted => 'Выполнено за 7 дней';

  @override
  String statsDailyAverage(num average) {
    final intl.NumberFormat averageNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String averageString = averageNumberFormat.format(average);

    return 'В среднем $averageString/день';
  }

  @override
  String get newSphere => 'Новая сфера';

  @override
  String sphereCreated(String date) {
    return '$date · создана';
  }

  @override
  String get sphereActions => 'Действия сферы';

  @override
  String deleteSphereTitle(String name) {
    return 'Удалить сферу «$name»?';
  }

  @override
  String get deleteSphereDescription =>
      'Цели будут отвязаны от сферы. Цели, проекты, задачи и канвасы сохранятся.';

  @override
  String get deleteSphereError => 'Не удалось удалить сферу.';

  @override
  String get deleteSphere => 'Удалить сферу';

  @override
  String get noSpheres => 'Нет сфер жизни';

  @override
  String get createFirstSphere => 'Создайте первую сферу';

  @override
  String get createSphere => 'Создать сферу';

  @override
  String get sphereNameHint => 'Название (например: Работа, Семья, Здоровье)';

  @override
  String get create => 'Создать';

  @override
  String sphereNodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count узла',
      many: '$count узлов',
      few: '$count узла',
      one: '$count узел',
      zero: 'пусто',
    );
    return '$_temp0';
  }

  @override
  String get graphSphere => 'Сфера';

  @override
  String get graphGoal => 'Цель';

  @override
  String get graphProject => 'Проект';

  @override
  String get graphTask => 'Задача';

  @override
  String get graphNote => 'Заметка';

  @override
  String get graphCard => 'Карточка';

  @override
  String get graphGroup => 'Группа';

  @override
  String canvasCardCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count карточки',
      many: '$count карточек',
      few: '$count карточки',
      one: '$count карточка',
    );
    return '$_temp0';
  }

  @override
  String get addCard => 'Добавить карточку';

  @override
  String get searchByName => 'Поиск по названию';

  @override
  String get noAvailableCards => 'Нет доступных карточек';

  @override
  String get close => 'Закрыть';

  @override
  String get canvases => 'Канвасы';

  @override
  String get allCanvases => 'Все канвасы';

  @override
  String get canvasFromStructure => 'Из структуры';

  @override
  String get freeCanvases => 'Свободные';

  @override
  String get recentCanvasesFirst => 'Сначала недавние';

  @override
  String get sortCanvasesByName => 'По названию';

  @override
  String get retryCanvases => 'Повторить загрузку канвасов';

  @override
  String get noCanvases => 'Пока нет канвасов';

  @override
  String get noMatchingCanvases => 'Канвасы не найдены';

  @override
  String get noCanvasesHelp => 'Начните с пустой доски или выберите структуру.';

  @override
  String get noMatchingCanvasesHelp => 'Измените запрос или фильтр.';

  @override
  String get canvasActions => 'Действия канваса';

  @override
  String get openCanvas => 'Открыть канвас';

  @override
  String get deleteCanvas => 'Удалить канвас';

  @override
  String get newCanvas => 'Новый канвас';

  @override
  String get currentCanvas => 'Текущий канвас';

  @override
  String deleteCanvasTitle(String name) {
    return 'Удалить канвас «$name»?';
  }

  @override
  String get deleteCanvasDescription =>
      'Будет удалена доска с её раскладкой и стикерами. Задачи, проекты, цели, сферы и файлы Markdown сохранятся.';

  @override
  String get deleteCanvasError => 'Не удалось удалить канвас.';

  @override
  String openCanvasError(String details) {
    return 'Не удалось открыть канвас. $details';
  }

  @override
  String get searchCanvases => 'Поиск канвасов';

  @override
  String canvasFilterTooltip(String label) {
    return 'Фильтр: $label';
  }

  @override
  String canvasSortTooltip(String label) {
    return 'Сортировка: $label';
  }

  @override
  String relatedCanvasesTitle(String name) {
    return 'Канвасы · $name';
  }

  @override
  String get appearsInTasks => 'Появится в задачах';

  @override
  String get appearsInProjects => 'Появится в проектах';

  @override
  String get addFromList => 'Добавить из списка';

  @override
  String get existingCanvasKinds => 'Сфера, цель, проект или задача';

  @override
  String get addGraphNote => 'Добавить заметку';

  @override
  String get stickerOrMarkdown => 'Стикер или Markdown';

  @override
  String get createFrame => 'Создать рамку';

  @override
  String get addToCanvas => 'Добавить на канвас';

  @override
  String get createProject => 'Создать проект';

  @override
  String get canvasStructureLoadError => 'Не удалось загрузить структуру.';

  @override
  String get canvasChooseStart => 'Выберите, с чего начать';

  @override
  String get name => 'Название';

  @override
  String get canvasNameExample => 'Например, Идеи на месяц';

  @override
  String get createCanvas => 'Создать канвас';

  @override
  String get blankCanvas => 'Пустой канвас';

  @override
  String get blankCanvasHelp => 'Добавьте карточки вручную';

  @override
  String get canvasImportHelp => 'Выберите ветки для импорта';

  @override
  String get source => 'Источник';

  @override
  String get canvasEmptySourceHelp =>
      'Создайте сферу, цель или проект, чтобы импортировать структуру.';

  @override
  String get canvasSourceKinds => 'Сфера, цель или проект';

  @override
  String get canvasItemsToAdd => 'Что добавить';

  @override
  String get expand => 'Развернуть';

  @override
  String get collapse => 'Свернуть';

  @override
  String get preview => 'Предпросмотр';

  @override
  String createCanvasError(String details) {
    return 'Не удалось создать канвас. $details';
  }

  @override
  String canvasWillAdd(String cards) {
    return 'Будет добавлено: $cards';
  }

  @override
  String get switchCanvas => 'Переключить канвас';

  @override
  String get graphTaskOpen => 'Открыто';

  @override
  String get graphTaskNotStarted => 'Не начато';

  @override
  String get graphTaskDone => 'Выполнено';

  @override
  String get canvasNotes => 'Заметки канваса';

  @override
  String get searchCanvas => 'Поиск по канвасу';

  @override
  String get searchNotes => 'Поиск заметок';

  @override
  String get titleOrText => 'Название или текст';

  @override
  String get nothingFound => 'Ничего не найдено';

  @override
  String get canvasFilters => 'Фильтры канваса';

  @override
  String get addCanvasImage => 'Добавить фото';

  @override
  String get addCanvasSpreadsheet => 'Добавить таблицу';

  @override
  String get invalidCanvasData => 'Недопустимые данные';

  @override
  String get unsupportedCanvasCard => 'Неподдерживаемая карточка';

  @override
  String get otherCanvasFiles => 'Другие файлы';

  @override
  String get dropFilesOnCanvas =>
      'Отпустите файлы, чтобы добавить их на канвас';

  @override
  String get filesFromLibrary => 'Файлы из Library';

  @override
  String get canvasFiles => 'Файлы канвасов';

  @override
  String get canvasImages => 'Фото';

  @override
  String get canvasSpreadsheets => 'Таблицы';

  @override
  String get allFiles => 'Все файлы';

  @override
  String get searchFiles => 'Найти файл';

  @override
  String get noCanvasFiles =>
      'Добавьте фото или Excel на канвас — копии появятся здесь.';

  @override
  String get noFilesFound => 'Файлы не найдены';

  @override
  String get openCanvasFile => 'Открыть файл';

  @override
  String get attachmentPreviewError =>
      'Не удалось показать файл. Проверьте, что он доступен и не повреждён.';

  @override
  String get emptySpreadsheet => 'В книге нет листов';

  @override
  String get cardTypes => 'Типы карточек';

  @override
  String get taskStatuses => 'Статусы задач';

  @override
  String get taskTags => 'Теги задач';

  @override
  String get reset => 'Сбросить';

  @override
  String get displaySettings => 'Настройки отображения';

  @override
  String canvasFocusZoomPercent(int percent) {
    return 'Приближение к ноде · $percent%';
  }

  @override
  String get canvasFocusZoomHelp =>
      'При поиске и создании. Большие карточки вписываются в экран.';

  @override
  String get saveCanvasDisplaySettings => 'Сохранять настройки в .canvas';

  @override
  String get saveCanvasDisplaySettingsHelp =>
      'Восстанавливать вид, фильтры, положение камеры и масштаб при открытии и синхронизировать вместе с файлом. При отключении настройки удаляются из файла, текущий вид остаётся.';

  @override
  String get straightConnections => 'Прямые связи';

  @override
  String get grid => 'Сетка';

  @override
  String get animations => 'Анимации';

  @override
  String get cardLabels => 'Подписи карточек';

  @override
  String get cardDetails => 'Подробности карточек';

  @override
  String get canvasPassiveCards => 'Оптимизация · пассивные карточки';

  @override
  String get canvasExperimentalEngine => 'Движок 2 · экспериментальный';

  @override
  String get canvasExperimentalEngineHelp =>
      'Рисует карточки вместе, включая выделенные. При отключении вернётся прежний режим карточек.';

  @override
  String get canvasPassiveCardsHelp =>
      'Упрощённое оформление невыделенных карточек для больших досок. При выделении возвращается обычный вид. Текст и детали сохраняются.';

  @override
  String get projectTaskProgress => 'Прогресс задач в проектах';

  @override
  String get goalTaskProgress => 'Прогресс задач в целях';

  @override
  String get centerTaskWhenEditing => 'Центрировать задачу при редактировании';

  @override
  String get resetSavedSizes => 'Сбросить сохранённые размеры';

  @override
  String nodeSizePercent(int percent) {
    return 'Размер узлов · $percent%';
  }

  @override
  String get closeEditor => 'Закрыть редактор';

  @override
  String get saving => 'Сохранение';

  @override
  String get graphArrangeError => 'Не удалось разложить граф.';

  @override
  String get graphResetSizesError => 'Не удалось сбросить размеры узлов.';

  @override
  String get reloadCanvasTitle => 'Перечитать Canvas?';

  @override
  String get reloadCanvasBody =>
      'При конфликте правки Pulse останутся в отдельной копии, а граф загрузится из основного файла.';

  @override
  String get reload => 'Перечитать';

  @override
  String get graphExitSaveError =>
      'Не удалось сохранить граф. Повторите выход.';

  @override
  String get canvasDeletedDuringSync => 'Канвас удалён при синхронизации.';

  @override
  String get canvasClipboardRestart =>
      'Чтобы вставлять файлы, перезапустите Pulse из свежей сборки Windows.';

  @override
  String get goBack => 'Вернуться';

  @override
  String get back => 'Назад';

  @override
  String get arrangeBranches => 'Разложить по веткам';

  @override
  String get resetNodeSizes => 'Сбросить размеры узлов';

  @override
  String get exportCanvas => 'Экспорт канваса';

  @override
  String get fitCanvas => 'Вписать канвас';

  @override
  String get handTool => 'Рука';

  @override
  String get boxSelection => 'Выделение рамкой';

  @override
  String get blankSticker => 'Пустой стикер';

  @override
  String get moveSubtask => 'Перенести подзадачу';

  @override
  String get makeSubtask => 'Сделать подзадачей';

  @override
  String get makeNextTask => 'Сделать следующей задачей';

  @override
  String get addToBoard => 'Добавить на доску';

  @override
  String get addExistingObject => 'Добавить существующий объект';

  @override
  String get addExistingTask => 'Добавить существующую задачу';

  @override
  String get cardActions => 'Действия с карточкой';

  @override
  String get groupIntoFrame => 'Объединить в рамку';

  @override
  String get detach => 'Отсоединить…';

  @override
  String get removeFromCanvas => 'Убрать с канваса';

  @override
  String get deleteObject => 'Удалить объект';

  @override
  String get renameFrame => 'Переименовать рамку';

  @override
  String get deleteFrame => 'Удалить рамку';

  @override
  String get linkCard => 'Связать с карточкой';

  @override
  String get centerCard => 'Показать в центре';

  @override
  String get buildCanvasBranch => 'Достроить дерево';

  @override
  String get canvasConnectionType => 'Тип связи';

  @override
  String get canvasHierarchyLink => 'Обычная · иерархия';

  @override
  String get canvasSequenceLink => 'Пунктирная · последовательность';

  @override
  String get canvasExtendBoth => 'Обычные и пунктирные';

  @override
  String get canvasExtendHierarchyOnly => 'Только обычные';

  @override
  String get canvasExtendSequenceOnly => 'Только пунктирные';

  @override
  String get canvasBranchUpToDate =>
      'В этой ветке нет новых карточек или связей';

  @override
  String get expandBranch => 'Развернуть ветку';

  @override
  String get collapseBranch => 'Свернуть ветку';

  @override
  String get copyName => 'Скопировать название';

  @override
  String get addTaskToBoard => 'Добавить задачу на доску';

  @override
  String get chooseLinkToRemove => 'Какую связь убрать?';

  @override
  String get sequence => 'Последовательность';

  @override
  String get noNotesInFolder => 'В выбранной папке Notes нет заметок.';

  @override
  String get noObsidianNotes => 'В подключённом Obsidian нет заметок.';

  @override
  String get markdownLibrary => 'Markdown-хранилище';

  @override
  String get noNotesFound => 'Заметки не найдены';

  @override
  String get emptySphere => 'Сфера пуста';

  @override
  String get restoringGraph => 'Восстанавливаем граф…';

  @override
  String get graphSaveFailed => 'ошибка сохранения';

  @override
  String get graphDraft => 'черновик';

  @override
  String get graphSaving => 'сохраняем…';

  @override
  String get graphSaved => 'сохранено';

  @override
  String get taskRemovalQuestion => 'Что сделать с задачей?';

  @override
  String get taskRemovalHelp =>
      '«Убрать с графа» удалит карточку с доски и сохранит задачу в приложении.';

  @override
  String get graphObjectsDeleteHelp =>
      'Выбранные сущности будут удалены из приложения. Что сделать с дочерними объектами? Стикеры удаляются только с доски, файлы .md сохраняются.';

  @override
  String get stickersDeleteHelp =>
      'Стикеры будут удалены с доски. Связанные файлы .md сохраняются.';

  @override
  String get removeFromGraph => 'Убрать с графа';

  @override
  String get deleteSubtree => 'Удалить всё поддерево';

  @override
  String get keepChildren => 'Сохранить детей (скрыть)';

  @override
  String get removeFromBoard => 'Удалить с доски';

  @override
  String canvasLoaded(String path) {
    return 'Canvas загружен: $path';
  }

  @override
  String canvasExported(String path) {
    return 'Canvas сохранён: $path';
  }

  @override
  String canvasSavedAs(String path) {
    return 'Канвас сохранён: $path';
  }

  @override
  String canvasExportError(String details) {
    return 'Не удалось экспортировать Canvas: $details';
  }

  @override
  String exportBoardError(String details) {
    return 'Не удалось экспортировать канвас: $details';
  }

  @override
  String canvasSelected(String cards) {
    return 'Выбрано $cards';
  }

  @override
  String deleteSelected(int count) {
    return 'Удалить выбранные ($count)';
  }

  @override
  String linkTasksQuestion(String task, String source) {
    return 'Как связать «$task» с задачей «$source»?';
  }

  @override
  String linkError(String details) {
    return 'Не удалось создать связь: $details';
  }

  @override
  String removeLinkError(String details) {
    return 'Не удалось убрать связь: $details';
  }

  @override
  String editPlacementError(String details) {
    return 'Не удалось изменить размещение: $details';
  }

  @override
  String graphNoteCreated(String path) {
    return 'Заметка создана: $path';
  }

  @override
  String graphNoteSaved(String path) {
    return 'Заметка сохранена: $path';
  }

  @override
  String graphNoteCopySaved(String path) {
    return 'Копия заметки сохранена: $path';
  }

  @override
  String graphDeletionError(String details) {
    return 'Не удалось завершить удаление: $details';
  }

  @override
  String deleteObjectsTitle(int count) {
    return 'Удалить объекты ($count)?';
  }

  @override
  String canvasCardCountWithHint(String cards) {
    return '$cards · ПКМ — действия';
  }

  @override
  String graphNoteAdded(String title) {
    return 'Заметка «$title» добавлена на граф!';
  }

  @override
  String graphNoteAddError(String details) {
    return 'Не удалось добавить заметку: $details';
  }

  @override
  String graphCountHint(String nodes) {
    return '$nodes · тап — изменить, «+» — добавить';
  }

  @override
  String get closeCardMenu => 'Закрыть меню карточки';

  @override
  String get editCard => 'Редактировать карточку';

  @override
  String get duplicateSticker => 'Дублировать как стикер';

  @override
  String get moreActions => 'Другие действия';

  @override
  String get noSphere => 'Без сферы';

  @override
  String get noGoals => 'Нет целей';

  @override
  String get goals => 'Цели';

  @override
  String get allGoals => 'Все цели';

  @override
  String get goalChains => 'Цепочки';

  @override
  String get noGoalChains =>
      'Соедините цели пунктирными связями на канвасе, чтобы увидеть цепочку здесь.';

  @override
  String get sharedGoal => 'Общая цель';

  @override
  String get showSharedGoalChains => 'Показать все цепочки этой цели';

  @override
  String get goalChainsReload => 'Обновить список канвасов';

  @override
  String get renameGoalChain => 'Переименовать цепочку';

  @override
  String get goalChainName => 'Название цепочки';

  @override
  String get automaticGoalChainName => 'Автоматически';

  @override
  String get goalChainRenameError => 'Не удалось изменить название цепочки';

  @override
  String goalChainSource(String title) {
    return 'Канвас «$title» ↗';
  }

  @override
  String goalChainStage(int step, int total) {
    return 'Этап $step из $total';
  }

  @override
  String goalChainCompleted(int completed, int total) {
    return '$completed из $total целей';
  }

  @override
  String goalChainAfter(String goals) {
    return 'После: $goals';
  }

  @override
  String goalChainCanvasCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count канваса',
      many: '$count канвасов',
      few: '$count канваса',
      one: '$count канвас',
    );
    return '$_temp0';
  }

  @override
  String get annualFocus => 'Цели года';

  @override
  String annualFocusSummary(int year, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count главного приоритета',
      many: '$count главных приоритетов',
      few: '$count главных приоритета',
      one: '$count главный приоритет',
    );
    return '$year · $_temp0';
  }

  @override
  String get annualFocusSelectYear => 'Выбрать год';

  @override
  String get annualFocusChooseGoals => 'Выбрать цели';

  @override
  String get annualFocusPriorities => 'В фокусе года';

  @override
  String get annualFocusAvailableGoals => 'Доступные цели';

  @override
  String annualFocusSelectionHint(int limit) {
    return 'Выберите до $limit целей, которым хотите уделить главное внимание в этом году.';
  }

  @override
  String get annualFocusAllSelected => 'Все цели уже в фокусе года';

  @override
  String get annualFocusSearchGoals => 'Поиск по цели или сфере';

  @override
  String annualFocusSelectionCount(int count, int limit) {
    return 'Выбрано $count из $limit';
  }

  @override
  String annualFocusMoveUp(String name) {
    return 'Переместить выше: $name';
  }

  @override
  String annualFocusRemoveGoal(String name) {
    return 'Убрать из фокуса: $name';
  }

  @override
  String get annualFocusSaveError =>
      'Не удалось сохранить цели года. Попробуйте ещё раз.';

  @override
  String get chooseNoteSource => 'Выберите способ создания заметки на графе:';

  @override
  String get fromObsidian => 'Из Obsidian';

  @override
  String get fromMarkdownLibrary => 'Из Markdown-хранилища';

  @override
  String get createMarkdown => 'Создать .md';

  @override
  String get edit => 'Редактировать';

  @override
  String get convertToMd => 'Преобразовать в .md';

  @override
  String get saveMdCopyToFolder => 'Сохранить копию .md в папку…';

  @override
  String get loadExternalVersion => 'Загрузить внешнюю версию';

  @override
  String get saveMdCopy => 'Сохранить копию .md';

  @override
  String get convertToMarkdown => 'Преобразовать в Markdown';

  @override
  String get newMarkdownNote => 'Новая Markdown-заметка';

  @override
  String get fileName => 'Название файла';

  @override
  String get noteText => 'Текст заметки';

  @override
  String get saveCopy => 'Сохранить копию';

  @override
  String get convert => 'Преобразовать';

  @override
  String noteSaveError(String details) {
    return 'Не удалось сохранить заметку. $details';
  }

  @override
  String get graphAddChild => 'Добавить элемент';

  @override
  String get graphNodeActions => 'Действия с узлом';

  @override
  String get graphActionUnavailable => 'Действие больше недоступно';

  @override
  String get graphActionUnavailableHelp =>
      'Модуль был отключён. Закройте форму и выберите доступное действие.';

  @override
  String get graphDeleteNodeTitle => 'Удалить узел?';

  @override
  String graphDeleteNodeHelp(String value) {
    return 'Узел «$value» будет удалён. Что сделать с дочерними элементами?';
  }

  @override
  String get graphDeleteNodeError =>
      'Не удалось удалить узел. Повторите попытку.';

  @override
  String get graphLegacyDeleteTitle => 'Удалить ноду?';

  @override
  String graphLegacyDeleteHelp(String value) {
    return 'Нода \"$value\" будет удалена. Выберите, что сделать с дочерними элементами.';
  }

  @override
  String get graphKeepInvisible => 'Сохранить детей (станут невидимыми)';

  @override
  String get graphActionError =>
      'Не удалось выполнить действие. Повторите попытку.';

  @override
  String get graphNameRequired => 'Введите название.';

  @override
  String get graphInvalidColor =>
      'Введите цвет в формате HEX, например #4A90D9.';

  @override
  String get graphCreateNodeError =>
      'Не удалось создать узел. Повторите попытку.';

  @override
  String get graphHexColor => 'Цвет HEX';

  @override
  String graphNamedColor(String value) {
    return 'Цвет $value';
  }

  @override
  String get graphDisconnectNode => 'Отсоединить узел';

  @override
  String get graphDragLink => 'Протянуть связь';

  @override
  String get graphAddOrLink => 'Добавить элемент или протянуть связь';

  @override
  String get graphSubtask => 'Подзадача';

  @override
  String get editSphere => 'Редактировать сферу';

  @override
  String get editGoal => 'Редактировать цель';

  @override
  String get editProject => 'Редактировать проект';

  @override
  String get editSubtask => 'Редактировать подзадачу';

  @override
  String get addGoal => 'Добавить цель';

  @override
  String get createGoal => 'Создать цель';

  @override
  String get addProject => 'Добавить проект';

  @override
  String get addGraphTask => 'Добавить задачу';

  @override
  String get addSubtask => 'Добавить Подзадачу';

  @override
  String get newGraphTaskOption => 'Новую задачу';

  @override
  String get newSubtaskOption => 'Новую подзадачу';

  @override
  String get existingTaskOption => 'Существующую задачу';

  @override
  String get newProjectOption => 'Новый проект';

  @override
  String get newChildProjectOption => 'Новый подпроект';

  @override
  String get newGoalOption => 'Новую цель';

  @override
  String get graphNotePlaceholder => 'Заметка…';

  @override
  String graphSelectedCount(int count) {
    return 'Выбрано: $count';
  }

  @override
  String get graphPan => 'Перемещение холста';

  @override
  String get graphBoxSelectionHint =>
      'Выделение рамкой (Ctrl + перетаскивание)';

  @override
  String get graphFit => 'Fit graph';

  @override
  String get graphNoteNameRequired => 'Укажите название.';

  @override
  String get addTime => 'Добавить время';

  @override
  String get pickDate => 'Выбрать дату';

  @override
  String pickNamedDate(String label) {
    return 'Выбрать дату · $label';
  }

  @override
  String clearNamedDate(String label) {
    return 'Очистить дату · $label';
  }

  @override
  String get invalidTaskSchedule => 'Окончание должно быть не раньше начала.';

  @override
  String get priority => 'Приоритет';

  @override
  String get priorityLow => 'Низкий';

  @override
  String get priorityNormal => 'Обычный';

  @override
  String get priorityHigh => 'Высокий';

  @override
  String get planning => 'Планирование';

  @override
  String get projectLoadError => 'Не удалось загрузить проекты.';

  @override
  String get loadingProjects => 'Загрузка проектов';

  @override
  String get unavailableProject => 'Недоступный проект';

  @override
  String get graphTaskStatusError => 'Не удалось изменить статус задачи.';

  @override
  String get graphMarkTaskDone => 'Отметить выполненной';

  @override
  String graphDurationHours(int count) {
    return '$count ч';
  }

  @override
  String graphDurationMinutes(int count) {
    return '$count мин';
  }

  @override
  String get taskStartEnd => 'Начало — конец:';

  @override
  String get graphTaskDeadline => 'Срок выполнения:';

  @override
  String get projectState => 'Состояние';

  @override
  String get projectActive => 'Активный';

  @override
  String get projectArchived => 'В архиве';

  @override
  String dueBefore(String date) {
    return 'До $date';
  }

  @override
  String get noteNameConflict =>
      'В этой папке уже есть заметка с таким названием.';

  @override
  String graphTaskProgress(int completed, int total) {
    return 'Выполнено задач: $completed из $total';
  }

  @override
  String graphTaskCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count задачи',
      many: '$count задач',
      few: '$count задачи',
      one: '$count задача',
    );
    return '$_temp0';
  }

  @override
  String get activeProjects => 'Активные';

  @override
  String get completedProjects => 'Завершённые';

  @override
  String get archivedProjects => 'Архив';

  @override
  String get projectTasksReadError => 'Не удалось загрузить задачи проектов.';

  @override
  String get noProjectsTitle => 'Здесь будут ваши проекты';

  @override
  String get noProjectsInCategory => 'В этой категории пока нет проектов';

  @override
  String get firstProjectHelp =>
      'Создайте первый проект и соберите в нём задачи.';

  @override
  String get projectCategoryHelp =>
      'Выберите другую категорию или создайте новый проект.';

  @override
  String get projectChangeError =>
      'Не удалось сохранить изменения. Повторите попытку.';

  @override
  String get projectTaskListError => 'Не удалось загрузить задачи проекта.';

  @override
  String get projectCompleted => 'Завершён';

  @override
  String get projectActions => 'Действия с проектом';

  @override
  String get restoreProject => 'Вернуть из архива';

  @override
  String get archiveProject => 'В архив';

  @override
  String get addProjectDescription => 'Добавьте описание проекта';

  @override
  String get noProjectDeadline => 'Без срока';

  @override
  String projectTaskCount(int done, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total задачи',
      many: '$total задач',
      few: '$total задачи',
      one: '$total задача',
    );
    return '$done / $_temp0';
  }

  @override
  String get colorHue => 'Оттенок';

  @override
  String get invalidHex => 'Неверный HEX';

  @override
  String get projectTemplateBlank => 'Пустой';

  @override
  String get projectTemplateStudy => 'Учёба';

  @override
  String get projectTemplateResearch => 'Исследование';

  @override
  String get projectTemplateDevelopment => 'Разработка';

  @override
  String get projectTemplateClinical => 'Клиника';

  @override
  String get projectTemplateStudyText =>
      'Цель обучения\n\nТемы и материалы\n\nПлан занятий';

  @override
  String get projectTemplateResearchText =>
      'Исследовательский вопрос\n\nМетод\n\nРезультаты';

  @override
  String get projectTemplateDevelopmentText =>
      'Цель\n\nТребования\n\nПлан реализации';

  @override
  String get projectTemplateClinicalText =>
      'Цель\n\nНаблюдения\n\nПлан и следующие шаги';

  @override
  String get projectSaveError =>
      'Не удалось сохранить проект. Повторите попытку.';

  @override
  String get projectName => 'Название проекта';

  @override
  String get nameRequired => 'Введите название';

  @override
  String get projectDeadline => 'Срок';

  @override
  String get projectDeadlineUnset => 'Не задан';

  @override
  String get clearProjectDeadline => 'Убрать срок';

  @override
  String get projectDescriptionTemplate => 'Шаблон описания';

  @override
  String get savingInProgress => 'Сохранение…';

  @override
  String get saveChanges => 'Сохранить изменения';

  @override
  String get resourceNotes => 'Ресурсы и заметки';

  @override
  String get librarySearchHint => 'Поиск ресурсов';

  @override
  String get noteEnterFullScreen => 'На весь экран';

  @override
  String get noteExitFullScreen => 'Выйти из полноэкранного режима';

  @override
  String get resourceResizePanel =>
      'Потяните, чтобы изменить ширину панели ресурса. Двойной щелчок — сброс';

  @override
  String get refreshNotes => 'Обновить заметки';

  @override
  String get vaultRefreshError => 'Не удалось обновить хранилище.';

  @override
  String get graphStickersAllSpheres => 'Стикеры графа (все сферы)';

  @override
  String get noGraphStickers => 'Нет локальных стикеров на графах.';

  @override
  String get vaultIntegrationDisabled => 'Интеграция с хранилищем отключена.';

  @override
  String get chooseObsidianVaultHelp =>
      'Укажите путь к Obsidian Vault в настройках Obsidian.';

  @override
  String get noMarkdownInObsidian => 'В Obsidian Vault не найдено .md файлов.';

  @override
  String get emptyVault => 'Хранилище пусто';

  @override
  String get obsidianVault => 'Obsidian Vault';

  @override
  String get showObsidianVaultPanel => 'Показывать Obsidian Vault';

  @override
  String get showObsidianVaultPanelHelp =>
      'Отдельная категория в Library. Заметки загружаются при её открытии и не входят в All.';

  @override
  String get libraryPanelsSaveError => 'Не удалось сохранить видимость панели.';

  @override
  String obsidianReadError(String details) {
    return 'Не удалось прочитать хранилище Obsidian: $details';
  }

  @override
  String noteOpenError(String details) {
    return 'Не удалось открыть заметку: $details';
  }

  @override
  String get deleteNoteQuestion => 'Удалить заметку?';

  @override
  String deleteNoteDescription(String name) {
    return 'Файл «$name» будет удалён с диска. Карточки на графах сохранятся, но файл станет недоступен.';
  }

  @override
  String get deleteFile => 'Удалить файл';

  @override
  String noteDeleteError(String details) {
    return 'Не удалось удалить заметку: $details';
  }

  @override
  String noteCreateError(String details) {
    return 'Не удалось создать заметку: $details';
  }

  @override
  String get graphMarkdownNotes => 'Markdown-заметки графа';

  @override
  String get searchNotesHint => 'Поиск в заметках…';

  @override
  String get clearSearch => 'Очистить поиск';

  @override
  String get chooseNotesFolderHelp => 'Выберите папку Notes в настройках графа';

  @override
  String get notesFolderNotSelected => 'Папка Notes не выбрана';

  @override
  String markdownReadError(String details) {
    return 'Не удалось прочитать папку Notes: $details';
  }

  @override
  String get noMarkdownNotes => 'Пока нет Markdown-заметок';

  @override
  String get noMarkdownNotesHelp =>
      'Создайте заметку кнопкой + или добавьте .md в папку Notes.';

  @override
  String get searchMarkdownAgainHelp =>
      'Попробуйте другое название или слово из текста.';

  @override
  String get noteActions => 'Действия заметки';

  @override
  String get pathCopied => 'Путь скопирован';

  @override
  String get rename => 'Переименовать';

  @override
  String get copyPath => 'Скопировать путь';

  @override
  String get deleteNote => 'Удалить заметку';

  @override
  String get emptyNote => 'Пустая заметка';

  @override
  String noteModifiedDateTime(String date, String time) {
    return '$date, $time';
  }

  @override
  String get noteEditMode => 'Редактирование';

  @override
  String get noteSplitMode => 'Две панели';

  @override
  String get noteOriginalUnavailable =>
      'Исходный файл недоступен. Показана сохранённая версия.';

  @override
  String get noteUnsavedChanges => 'Изменения не сохранены';

  @override
  String get saveNoteChangesQuestion => 'Сохранить изменения в заметке?';

  @override
  String get discardChanges => 'Не сохранять';

  @override
  String get keepEditing => 'Продолжить редактирование';

  @override
  String get renameNote => 'Переименовать заметку';

  @override
  String get markdownSourceHint => 'Текст в формате Markdown';

  @override
  String get noteInvalidFileName => 'Укажите допустимое имя файла без пути.';

  @override
  String get noteUnsupportedRename => 'Переименование доступно только для .md.';

  @override
  String noteRenameError(String details) {
    return 'Не удалось переименовать заметку. $details';
  }

  @override
  String get defaultStorageFolder => 'Папка по умолчанию';

  @override
  String get applicationSupportFolder => 'Папка поддержки приложения';

  @override
  String get externalApplicationStorage => 'Внешнее хранилище приложения';

  @override
  String get databaseFolder => 'Папка базы данных';

  @override
  String get databaseNameInUse => 'Имя tasks.sqlite уже занято';

  @override
  String get overwriteDatabase => 'Перезаписать';

  @override
  String get importDatabase => 'Импортировать';

  @override
  String get copyDatabase => 'Сделать копию';

  @override
  String get sqliteFile => 'Файл SQLite';

  @override
  String get chooseFolder => 'Выбрать папку';

  @override
  String get useDefaultDatabaseFolder => 'Использовать папку по умолчанию';

  @override
  String get databaseLocationAfterRestart => 'Расположение после перезапуска';

  @override
  String get databaseFolderChangeFailed => 'Не удалось изменить папку SQLite';

  @override
  String get overwriteDatabaseHelp =>
      'Перезаписать — заменить tasks.sqlite текущей базой.';

  @override
  String get databaseOverwriteUnavailable =>
      'Сейчас tasks.sqlite нельзя заменить.';

  @override
  String copyDatabaseHelp(String fileName) {
    return 'Сделать копию — сохранить текущую базу как $fileName рядом.';
  }

  @override
  String get importDatabaseHelp =>
      'Импортировать — открыть данные из существующего tasks.sqlite без объединения баз.';

  @override
  String get databaseActionAfterRestart =>
      'Выбранное действие выполнится при следующем запуске.';

  @override
  String get databaseCopyAfterRestart =>
      'Текущая база будет скопирована при следующем запуске.';

  @override
  String get cancelDatabaseMove => 'Отменить перенос';

  @override
  String get vaultFolder => 'Папка внутри vault';

  @override
  String get vaultRoot => 'Корень vault';

  @override
  String vaultFolderListFailed(String details) {
    return 'Не удалось загрузить папки хранилища. $details';
  }

  @override
  String get graphFoldersSaved => 'Папки сохранены';

  @override
  String get graphFileLocation => 'Расположение файлов графа';

  @override
  String get graphFileStorage => 'Где хранить файлы';

  @override
  String get graphStorageObsidian => 'В vault Obsidian';

  @override
  String get graphStorageDesktop => 'В папке Pulse на компьютере';

  @override
  String get graphStorageDevice => 'В хранилище Pulse на устройстве';

  @override
  String get graphStorageShared => 'В выбранной папке';

  @override
  String get graphSharedFolderHelp =>
      'Pulse будет сохранять сюда доски, заметки, экспорты и резервные копии.';

  @override
  String get graphDeviceFolderHelp =>
      'Доски, новые заметки графа, экспорты и копии будут храниться во внутренней папке приложения.';

  @override
  String get graphPulseFolder => 'Единая папка Pulse';

  @override
  String get choosePulseFolder => 'Выбрать папку Pulse';

  @override
  String get graphDesktopFolderHelp =>
      'В этой папке будут доски, новые заметки графа, экспорты и копии: Boards, Notes, Exports и Backups. Заметки подключённого Obsidian доступны без переноса.';

  @override
  String obsidianVaultLocation(String path) {
    return 'Путь к хранилищу: $path';
  }

  @override
  String get graphVaultFoldersHelp =>
      'Выберите папки для досок и новых заметок графа. Пустое поле — корень vault. Существующие заметки остаются на месте и доступны для добавления на канвас.';

  @override
  String get sphereBoards => 'Доски сфер';

  @override
  String get newGraphMarkdownNotes => 'Новые Markdown-заметки графа';

  @override
  String get canvasExports => 'Экспорты Canvas';

  @override
  String get backups => 'Резервные копии';

  @override
  String get archiveTitle => 'Полный архив Pulse';

  @override
  String get archiveHelp =>
      'База, доски, заметки, ссылки, вложения и настройки. ZIP не зашифрован. Внешние файлы, ключи, пароли и токены не копируются.';

  @override
  String get archiveExport => 'Экспорт ZIP';

  @override
  String get archiveImport => 'Импорт ZIP';

  @override
  String get archiveSaved => 'Архив сохранён';

  @override
  String get archivePrompt =>
      'Открывайте только свои архивы. После перезапуска Pulse переключится на данные из ZIP в отдельной папке. Текущие файлы и база останутся на месте. Настройки из архива заменят текущие. Приём синхронизации выключится.';

  @override
  String get archivePending =>
      'Для завершения импорта закройте и снова запустите Pulse.';

  @override
  String get archiveCancel => 'Отменить импорт';

  @override
  String get archiveFailed =>
      'Не удалось импортировать архив. Проверьте файл и свободное место. Предыдущая база сохранена.';

  @override
  String get archiveBusy => 'Подготовка архива…';

  @override
  String get dbMigrationFailed =>
      'Не удалось обновить базу. Сохранена копия до миграции. Повторите запуск или выберите резервную копию. Если ошибка повторится, может понадобиться исправленная версия Pulse.';

  @override
  String get dbMigrationBlocked =>
      'Не удалось сохранить проверенную резервную копию. Обновление базы не началось. Проверьте свободное место или выберите другую папку в разделе «Резервные копии».';

  @override
  String get dbBackupManage => 'Копии базы SQLite';

  @override
  String get dbBackupHelp =>
      'Перед миграцией и восстановлением Pulse сохраняет копию базы. В каждой папке остаются пять последних автоматических копий. Ручные хранятся до удаления.';

  @override
  String get dbBackupScope =>
      'Только данные SQLite. Файлы досок, заметок, вложения и настройки хранятся отдельно.';

  @override
  String get dbBackupCreate => 'Создать копию';

  @override
  String get dbBackupRestore => 'Восстановить';

  @override
  String get dbBackupPrompt =>
      'При следующем запуске Pulse переключится на данные из этой копии. Изменения после её создания останутся в прежней базе. Приём синхронизации будет отключён. Файлы останутся без изменений.';

  @override
  String get dbBackupPending =>
      'Восстановление при следующем запуске. Полностью закройте и снова откройте Pulse.';

  @override
  String get dbBackupCancel => 'Отменить восстановление';

  @override
  String get dbBackupMove => 'Сначала завершите или отмените перенос базы.';

  @override
  String get dbBackupDelete =>
      'Удалить эту резервную копию без возможности восстановления?';

  @override
  String get dbBackupEmpty => 'Резервных копий этой базы пока нет.';

  @override
  String get dbBackupSchema => 'Схема';

  @override
  String get dbBackupMigration => 'Перед миграцией';

  @override
  String get dbBackupManual => 'Вручную';

  @override
  String get dbBackupRecovery => 'Перед восстановлением';

  @override
  String get dbBackupFailed =>
      'Не удалось выполнить операцию. Проверьте копию, доступ к папке и свободное место.';

  @override
  String get dbBackupFolder => 'Папка для новых копий';

  @override
  String get dbBackupHistory => 'История копий';

  @override
  String get dbBackupRetry => 'Восстановить и запустить';

  @override
  String get dbBackupRecoverNow =>
      'Pulse проверит копию и попробует запуститься с ней. Прежняя база останется на месте. Приём синхронизации будет отключён. Файлы останутся без изменений.';

  @override
  String get dbBackupUpdated => 'Копия создана и проверена';

  @override
  String get dbBackupOpen => 'Открыть резервные копии';

  @override
  String get dbBackupProtected => 'Перед миграцией — автоматически';

  @override
  String get saveGraphFolders => 'Сохранить папки';

  @override
  String graphFolderOperationFailed(String details) {
    return 'Не удалось изменить папки графа. $details';
  }

  @override
  String get settingNotSet => 'Не указан';

  @override
  String get settingConfigured => 'Указан';

  @override
  String settingSaveFailed(String details) {
    return 'Не удалось сохранить настройку. $details';
  }

  @override
  String get telegramBotToken => 'Ключ Telegram-бота';

  @override
  String get telegramAllowedUsers => 'Разрешённые Telegram User ID';

  @override
  String get telegramAllowedUsersEmpty => 'Не указаны — бот не запустится';

  @override
  String get telegramAllowedUsersInvalid =>
      'Введите числовые User ID через запятую.';

  @override
  String get startTelegramBot => 'Запустить Telegram-бота';

  @override
  String get stopTelegramBot => 'Остановить Telegram-бота';

  @override
  String get telegramAddToken => 'Добавьте токен в настройках';

  @override
  String get telegramAddAllowedUsers =>
      'Укажите разрешённые Telegram User ID в настройках.';

  @override
  String get telegramInvalidToken => 'Неверный токен Telegram-бота.';

  @override
  String get telegramPollingConflict =>
      'Бот уже получает сообщения в другом экземпляре приложения или сервисе. Остановите его и запустите бота снова.';

  @override
  String get telegramPollingFailed =>
      'Не удалось получать сообщения Telegram. Проверьте подключение к сети и попробуйте снова.';

  @override
  String telegramToggleFailed(String details) {
    return 'Не удалось переключить Telegram-бота: $details';
  }

  @override
  String syncProgressCount(int done, int total) {
    return '$done из $total записей журнала';
  }

  @override
  String syncProgressCountShort(int done, int total) {
    return '$done из $total';
  }

  @override
  String get syncQrNotFound => 'На изображении не найден QR сопряжения Pulse.';

  @override
  String get syncLocalIp => 'IP этого устройства';

  @override
  String get syncLocalIpHelp => 'Адрес Wi-Fi или Ethernet в локальной сети';

  @override
  String get syncChooseLocalIp => 'Выбрать локальный IP';

  @override
  String get syncCompleteReview =>
      'Обмен завершён. Откройте настройки синхронизации, чтобы проверить изменения.';

  @override
  String get syncCompleteNotice => 'Синхронизация завершена успешно.';

  @override
  String get syncConnecting => 'Подключение…';

  @override
  String get syncTransferring => 'Передача изменений…';

  @override
  String get syncSavingFiles => 'Сохранение Canvas и заметок…';

  @override
  String get syncCompleted => 'Обмен завершён';

  @override
  String get syncInterrupted => 'Обмен прерван';

  @override
  String get syncReady => 'Готово к обмену';

  @override
  String get syncNoNewChanges => 'Новых изменений нет';

  @override
  String get syncProgress => 'Прогресс обмена';

  @override
  String get syncNotes => 'Заметки';

  @override
  String get syncChooseNotesFolder => 'Выберите папку Notes';

  @override
  String get syncInProgress => 'В работе';

  @override
  String get syncUnchanged => 'Без изменений';

  @override
  String get syncSectionInterrupted => 'Прервано';

  @override
  String get syncWaitingToSave => 'Ожидает записи';

  @override
  String get syncWaiting => 'Ожидает обмена';

  @override
  String get syncScanOnOtherDevice => 'Отсканируйте QR на втором устройстве';

  @override
  String get syncQrExpiry => 'Одноразовый QR действует 5 минут.';

  @override
  String get syncQrImages => 'Изображения';

  @override
  String get syncQrScanner => 'Сканирование QR Pulse';

  @override
  String get syncCameraUnavailable =>
      'Камера недоступна. Проверьте разрешение на её использование.';

  @override
  String get syncAimAtQr => 'Наведите камеру на QR сопряжения Pulse.';

  @override
  String get syncShowOtherQr => 'Покажите QR со второго устройства.';

  @override
  String syncWaitingForDevice(String name) {
    return 'Ожидаем завершения подключения от «$name».';
  }

  @override
  String syncPendingCount(int count) {
    return 'Ожидающие изменения: $count';
  }

  @override
  String syncConflictCount(int count) {
    return 'Конфликты: $count';
  }

  @override
  String syncLastExchange(String date, String time) {
    return 'Последний обмен: $date, $time';
  }

  @override
  String syncDeviceRequestsPairing(String name) {
    return '$name запрашивает подключение.';
  }

  @override
  String syncConfirmDevice(String name) {
    return 'Подтвердите подключение к «$name»';
  }

  @override
  String syncWaitDeviceConfirmation(String name) {
    return 'Ожидаем подтверждения от «$name»';
  }

  @override
  String get syncThisDevice => 'Это устройство';

  @override
  String get syncSectionReady => 'Готово';

  @override
  String get syncClosePanel => 'Закрыть панель синхронизации';

  @override
  String get syncPairingDevices => 'Идёт сопряжение устройств';

  @override
  String get syncRunning => 'Идёт синхронизация';

  @override
  String get syncError => 'Ошибка синхронизации';

  @override
  String get syncPairRequest => 'Запрос на подключение устройства';

  @override
  String get syncNeedsAttention => 'Есть изменения, требующие внимания';

  @override
  String get syncAddDevice => 'Добавить устройство';

  @override
  String get syncNotesOnBothDevices =>
      'Выберите папку Notes в настройках графа на обоих устройствах для отображения заметок.';

  @override
  String get syncNoExchangeYet => 'В этом сеансе обмена ещё не было.';

  @override
  String get syncRetryExchange => 'Повторить обмен';

  @override
  String get syncNow => 'Синхронизировать';

  @override
  String get syncTitle => 'Синхронизация';

  @override
  String get syncReopenPanel => 'Откройте панель заново.';

  @override
  String get syncLanReceive => 'Приём по локальной сети';

  @override
  String get syncReceiveOn => 'Приём включён';

  @override
  String get syncReceiveOff => 'Приём выключен';

  @override
  String get syncCreateSpaceFirstShort => 'Сначала создайте пространство';

  @override
  String get syncChooseIp => 'Выбрать IP';

  @override
  String get syncReceiveIp => 'IP для приёма';

  @override
  String get syncFinishingPairing => 'Завершаем сопряжение…';

  @override
  String get syncNearbyDevices => 'Устройства рядом';

  @override
  String get syncVerifySavedPairing =>
      'Проверьте сохранённое сопряжение в настройках.';

  @override
  String get syncNoDevices => 'Подключённых устройств пока нет.';

  @override
  String get syncHideQr => 'Скрыть QR';

  @override
  String get syncDeviceVisible => 'Устройство видно в локальной сети';

  @override
  String get syncEnableOtherDevice =>
      'Откройте Pulse и включите приём на другом устройстве.';

  @override
  String get syncCompareCode => 'Сверьте код на обоих экранах';

  @override
  String get syncConfirmPairing => 'Подтвердить подключение';

  @override
  String get syncCodesMatch => 'Коды совпадают';

  @override
  String get syncReject => 'Отклонить';

  @override
  String get syncShowQr => 'Показать QR';

  @override
  String get syncScanQr => 'Сканировать QR';

  @override
  String get syncOpenQrImage => 'Открыть QR с изображения';

  @override
  String get syncOpenSettings => 'Открыть настройки';

  @override
  String get syncPairDevice => 'Подключить устройство';

  @override
  String get syncDevices => 'Устройства';

  @override
  String get syncDirectConnection => 'Прямое соединение · P2P';

  @override
  String get syncVisibleOnLan => 'Видно в локальной сети';

  @override
  String get syncSelectedDevice => 'Выбрано для обмена';

  @override
  String syncPairingWithDevice(String name) {
    return 'Подключается: $name';
  }

  @override
  String syncPendingCountHelp(int count) {
    return 'Ожидают завершения или исправления связей: $count. Повторите обмен, если соединение было прервано.';
  }

  @override
  String get syncPendingChanges => 'Ожидающие изменения';

  @override
  String get syncPendingHelp =>
      'Неполные группы завершатся после повторного обмена. Конфликт имени или связей можно исправить явно.';

  @override
  String get syncPendingDeletionGroup => 'Ожидает завершения группы удаления';

  @override
  String get syncSavedVersion => 'Сохранённый вариант';

  @override
  String get syncRepair => 'Исправить';

  @override
  String get syncRemovePredecessor => 'Убрать предшествующую задачу';

  @override
  String get syncRemovePredecessors => 'Убрать связи с предыдущими задачами';

  @override
  String get syncRemoveParentTask => 'Убрать связь с родительской задачей';

  @override
  String get syncUnlinkProject => 'Отвязать от проекта';

  @override
  String get syncClearTaskTags => 'Снять теги с этой задачи';

  @override
  String get syncRemoveParentProject => 'Убрать связь с родительским проектом';

  @override
  String get syncUnlinkGoal => 'Отвязать от цели';

  @override
  String get syncUnlinkSphere => 'Отвязать от сферы';

  @override
  String get syncRepairSavedVersion => 'Исправить сохранённый вариант';

  @override
  String get syncRepairHelp =>
      'Исходная версия останется в истории. Если не хватает частей группы, сначала повторите обмен.';

  @override
  String get syncNewTagName => 'Новое имя тега';

  @override
  String get syncTagNameLength => 'Введите имя от 1 до 20 символов';

  @override
  String get syncMoveWorkLog => 'Перенести запись времени в задачу';

  @override
  String get syncRetryBeforeRepair =>
      'Для этой записи сначала нужен повторный обмен.';

  @override
  String get syncSaveRepair => 'Сохранить исправление';

  @override
  String get syncSettingsHelp =>
      'Обмен в одной сети передаёт задачи, проекты, сферы, цели, привычки, доски Canvas, Markdown-заметки и файлы ссылок .link.';

  @override
  String get syncConfirmOnOtherDevice =>
      'Завершаем сопряжение. Подтвердите запрос на втором устройстве.';

  @override
  String get syncChooseNotesInGraphSettings =>
      'Выберите папку Notes в настройках графа на устройствах.';

  @override
  String get syncResolveIndependently =>
      'Решать конфликты на каждом устройстве отдельно';

  @override
  String get syncApplyNextTime => 'Применяется со следующей синхронизации.';

  @override
  String get syncCreateSpace => 'Создать пространство на этом устройстве';

  @override
  String get syncInvitationFromDevice => 'Приглашение с другого устройства';

  @override
  String get syncJoinEmptyDatabase => 'Присоединиться с пустой базой';

  @override
  String get syncUseInvitationInThisSpace =>
      'Подключить приглашение в этом пространстве';

  @override
  String get syncInviteDevice => 'Пригласить устройство';

  @override
  String get syncCopyInvitation => 'Скопировать приглашение';

  @override
  String get syncConfirmOwnDevice => 'Подтвердите, если это ваше устройство.';

  @override
  String get syncConfirm => 'Подтвердить';

  @override
  String get syncVerifyPairing => 'Проверить сопряжение';

  @override
  String get syncRevokeAccess => 'Отозвать доступ';

  @override
  String get syncViewPending => 'Просмотреть ожидающие изменения';

  @override
  String get syncNoUnresolvedConflicts =>
      'Нет ожидающих разрешения конфликтов.';

  @override
  String syncCardTitle(String name) {
    return 'Карточка «$name»';
  }

  @override
  String syncEdgeTitle(String from, String to) {
    return 'Связь «$from» → «$to»';
  }

  @override
  String get syncWorkLog => 'Запись времени';

  @override
  String get syncTag => 'Тег';

  @override
  String get syncHabit => 'Привычка';

  @override
  String get syncHabitEntry => 'Отметка привычки';

  @override
  String get syncMarkdownNote => 'Заметка Markdown';

  @override
  String get syncSticker => 'Стикер';

  @override
  String get syncNodePosition => 'Положение узла';

  @override
  String get syncCanvasBoard => 'Доска Canvas';

  @override
  String get syncRecord => 'Запись';

  @override
  String get syncDeletion => 'Удаление';

  @override
  String get syncRecordState => 'Состояние записи';

  @override
  String get syncRecordDeleted => 'Удалена';

  @override
  String get syncRecordSaved => 'Сохранена';

  @override
  String get syncVersionData => 'Данные версий';

  @override
  String get syncFieldLabel => 'Подпись';

  @override
  String get syncFieldText => 'Текст';

  @override
  String get syncFieldCreated => 'Создано';

  @override
  String get syncFieldUpdated => 'Обновлено';

  @override
  String get syncFieldEnd => 'Окончание';

  @override
  String get syncFieldDeadline => 'Срок';

  @override
  String get syncFieldDate => 'Дата';

  @override
  String get syncFieldWorkStarted => 'Начало работы';

  @override
  String get syncFieldWorkEnded => 'Конец работы';

  @override
  String get syncFieldChecked => 'Отмечено';

  @override
  String get syncFieldSpace => 'Пространство';

  @override
  String get syncFieldSpaceId => 'Пространство (ID)';

  @override
  String get syncFieldTimer => 'Время таймера, с';

  @override
  String get syncFieldEffort => 'Вес усилий';

  @override
  String get syncFieldTags => 'Теги';

  @override
  String get syncFieldParentTask => 'Родительская задача';

  @override
  String get syncFieldPredecessors => 'Предыдущие задачи';

  @override
  String get syncFieldParentProject => 'Родительский проект';

  @override
  String get syncFieldType => 'Тип';

  @override
  String get syncFieldTime => 'Время выполнения';

  @override
  String get syncFieldDurationWeeks => 'Длительность, нед.';

  @override
  String get syncFieldIcon => 'Значок';

  @override
  String get syncFieldPath => 'Путь к файлу';

  @override
  String get syncChooseSections => 'Что синхронизировать';

  @override
  String get syncFieldCardFile => 'Файл карточки';

  @override
  String get syncFieldFileSection => 'Раздел файла';

  @override
  String get syncFieldMarkdown => 'Файл Markdown';

  @override
  String get syncFieldUrl => 'Адрес ссылки';

  @override
  String get syncFieldX => 'Положение по X';

  @override
  String get syncFieldY => 'Положение по Y';

  @override
  String get syncFieldWidth => 'Ширина';

  @override
  String get syncFieldHeight => 'Высота';

  @override
  String get syncFieldFromNode => 'Начальная карточка';

  @override
  String get syncFieldToNode => 'Конечная карточка';

  @override
  String get syncFieldFromSide => 'Сторона начала';

  @override
  String get syncFieldToSide => 'Сторона конца';

  @override
  String get syncFieldFromEnd => 'Маркер начала';

  @override
  String get syncFieldToEnd => 'Маркер конца';

  @override
  String get syncFieldBackground => 'Фон';

  @override
  String get syncFieldBackgroundStyle => 'Расположение фона';

  @override
  String get syncFieldPulse => 'Свойства Pulse';

  @override
  String get syncStatusOpen => 'Открыта';

  @override
  String get syncStatusDone => 'Выполнена';

  @override
  String get syncStatusNotStarted => 'Не начата';

  @override
  String get syncStatusPending => 'Ожидает';

  @override
  String get syncStatusSkipped => 'Пропущено';

  @override
  String get syncTypeMorning => 'Утром';

  @override
  String get syncTypeAfternoon => 'Днём';

  @override
  String get syncTypeEvening => 'Вечером';

  @override
  String get syncTypeTimed => 'По времени';

  @override
  String get syncTypeFile => 'Файл';

  @override
  String get syncTypeLink => 'Ссылка';

  @override
  String get syncTypeGroup => 'Группа';

  @override
  String get syncYes => 'Да';

  @override
  String get syncNo => 'Нет';

  @override
  String get syncBoardProperties => 'Свойства доски';

  @override
  String get syncOnBoard => 'Наличие на доске';

  @override
  String get syncAbsent => 'Отсутствует';

  @override
  String get syncPresent => 'Есть';

  @override
  String get syncCardOrder => 'Порядок карточек';

  @override
  String get syncEdgeOrder => 'Порядок связей';

  @override
  String syncOwnerDeviceDecides(String name) {
    return 'Конфликты решает «$name».';
  }

  @override
  String syncConflictingRecordCount(int count) {
    return 'Записей с конфликтом: $count';
  }

  @override
  String syncChangedFieldCount(int count) {
    return 'Изменённых полей: $count';
  }

  @override
  String syncChooseVersion(String name) {
    return 'Выбрать версию: $name';
  }

  @override
  String get syncOtherDevice => 'Другое устройство';

  @override
  String get syncOwnerDecides => 'Конфликты решает устройство, начавшее обмен.';

  @override
  String get syncResolutionPendingDelivery => 'Решение ожидает передачи';

  @override
  String get syncNoConflicts => 'Конфликтов нет.';

  @override
  String get syncVersionsMatch => 'Содержимое версий совпадает.';

  @override
  String get syncBackToSync => 'Назад к синхронизации';

  @override
  String get syncConflictResolution => 'Разрешение конфликтов синхронизации';

  @override
  String get syncChanged => 'Изменено';

  @override
  String get syncRefreshConflicts => 'Обновить список конфликтов';

  @override
  String get syncOnlyDifferences => 'Только различия';

  @override
  String get syncChooseChangedValues =>
      'Выберите значение в каждой изменённой строке.';

  @override
  String get syncConflictingRecords => 'Записи с конфликтами';

  @override
  String get syncChangedFieldsPrefix => 'Изменены поля: ';

  @override
  String get syncOnlyConfirmDeletion =>
      'Для этой записи доступно подтверждение удаления.';

  @override
  String get syncSaveMerge => 'Сохранить объединение';

  @override
  String get syncMergeManually => 'Объединить вручную';

  @override
  String get syncNoteMergeHelp =>
      'Выберите строки с каждого устройства. Можно оставить строки обеих версий, убрать фрагмент или отредактировать результат перед сохранением.';

  @override
  String get syncMergeCommonLines => 'Общие строки сохраняются автоматически.';

  @override
  String get syncMergeResult => 'Итоговая заметка';

  @override
  String get syncMergeEmptyLine => 'Пустая строка';

  @override
  String syncMergeFragment(int number) {
    return 'Фрагмент $number';
  }

  @override
  String syncMergeUseFragment(String name) {
    return 'Взять из «$name»';
  }

  @override
  String get syncMergeSkipFragment => 'Убрать фрагмент';

  @override
  String get syncMergeEditedHelp =>
      'В итоговом тексте есть ручные правки. Сбросьте их, чтобы вернуться к выбору строк.';

  @override
  String get syncMergeResetEdits => 'Сбросить правки результата';

  @override
  String get syncMergeAcceptLeft => 'Принять всё слева';

  @override
  String get syncMergeAcceptRight => 'Принять всё справа';

  @override
  String get syncMergeAutomatic => 'Автообъединение';

  @override
  String get syncMergeAutoHelp =>
      'Применить независимые правки относительно общей версии. Пересекающиеся изменения выберите вручную.';

  @override
  String get syncMergeNoBase =>
      'Для автообъединения нужна общая версия в истории синхронизации.';

  @override
  String get syncMergeSearch => 'Найти в заметке…';

  @override
  String get syncMergeDisplay => 'Вид сравнения';

  @override
  String get syncMergeLineNumbers => 'Номера строк';

  @override
  String get syncMergeBoth => 'Оставить обе строки';

  @override
  String get syncMergeChooseLine => 'Выбрать версию строки';

  @override
  String syncMergeFromVersion(String name) {
    return 'из $name';
  }

  @override
  String get syncMergeCombined => 'Объединено';

  @override
  String syncMergeVersion(String name) {
    return 'Версия $name';
  }

  @override
  String syncMergeLineCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count строки',
      many: '$count строк',
      few: '$count строки',
      one: '$count строка',
      zero: '0 строк',
    );
    return '$_temp0';
  }

  @override
  String get syncMergeReady => 'Готово к сохранению';

  @override
  String get syncMergePreview => 'Предпросмотр';

  @override
  String get syncMergeEditResult => 'Редактировать итоговую заметку';

  @override
  String get syncDiffTitle => 'Конфликт синхронизации';

  @override
  String get syncDiffAllLeft => 'Всё слева';

  @override
  String get syncDiffAllRight => 'Всё справа';

  @override
  String get syncDiffConflicts => 'Конфликты';

  @override
  String get syncDiffSearch => 'Поиск по тексту';

  @override
  String syncDiffRemaining(int pending, int total) {
    return '$pending из $total осталось';
  }

  @override
  String syncDiffResolved(int resolved, int total) {
    return 'Решено $resolved из $total конфликтов';
  }

  @override
  String get syncDiffAllResolved => 'Все конфликты решены';

  @override
  String get syncDiffUnresolved => 'Решение не выбрано';

  @override
  String get syncDiffUnresolvedRow => 'Не выбрана версия';

  @override
  String syncDiffCycleHint(int number, String state) {
    return 'Строка $number: $state. Нажмите, чтобы сменить решение';
  }

  @override
  String get syncDiffClickHint => 'Нажмите на значок, чтобы сменить решение';

  @override
  String get syncDiffNoResults => 'Нет подходящих строк';

  @override
  String get syncDiffDraft => 'Черновик';

  @override
  String get syncDiffApply => 'Применить';

  @override
  String get syncDiffDraftSaved =>
      'Черновик слияния сохранён на этом устройстве';

  @override
  String get syncDiffDraftFailed =>
      'Не удалось сохранить или открыть черновик слияния';

  @override
  String get syncDiffDiscardTitle => 'Сбросить правки результата?';

  @override
  String get syncDiffDiscardBody =>
      'Изменение решения для строки заменит текст, который вы отредактировали вручную.';

  @override
  String get syncConfirmDeletion => 'Подтвердить удаление';

  @override
  String get syncConfirmVersion => 'Подтвердить версию';

  @override
  String get syncLocalVersion => 'Локальная версия';

  @override
  String get syncRemoteVersion => 'Удалённая версия';

  @override
  String get syncEmptyValue => 'Пусто';

  @override
  String get syncShowFullText => 'Показать целиком';

  @override
  String get syncFailureMissingLocalIp =>
      'Укажите IP этого устройства. Выберите адрес Wi-Fi или Ethernet.';

  @override
  String get syncFailureInvalidLocalIp =>
      'Выберите локальный IP-адрес этого устройства.';

  @override
  String get syncFailureMissingPeerIp =>
      'Не указан IP второго устройства. Укажите его в Pulse и создайте новое приглашение.';

  @override
  String get syncFailureInvalidEndpoint =>
      'Нужен HTTPS-адрес устройства в локальной сети.';

  @override
  String get syncFailureStopped => 'Синхронизация остановлена.';

  @override
  String get syncFailureBusy => 'Дождитесь завершения текущего обмена.';

  @override
  String get syncFailureExchangeFailed =>
      'Обмен не завершён. Проверьте адрес, соединение и доверие устройства.';

  @override
  String get syncFailureSecretStorageUnavailable =>
      'Не удалось открыть защищённое хранилище. Сетевой обмен отключён.';

  @override
  String get syncFailureRestoreReceiveFailed =>
      'Не удалось восстановить приём по локальной сети.';

  @override
  String get syncFailureDeviceKeyMismatch =>
      'Ключ устройства не соответствует базе. Требуется повторная настройка.';

  @override
  String get syncFailureAcceptFailed => 'Не удалось принять соединение.';

  @override
  String get syncFailureInvitationClosed => 'Приглашение закрыто.';

  @override
  String get syncFailureCreateSpaceFirst =>
      'Сначала создайте пространство синхронизации.';

  @override
  String get syncFailureDecidePendingPairing =>
      'Сначала подтвердите или отклоните запрос устройства.';

  @override
  String get syncFailureAlreadyPaired => 'Это устройство уже подключено.';

  @override
  String get syncFailureNearbyDeviceGone =>
      'Устройство исчезло с радара. Откройте на нём окно синхронизации или используйте QR.';

  @override
  String get syncFailureInvalidInvitation =>
      'Приглашение истекло или не поддерживается.';

  @override
  String get syncFailureUpdateBothDevices =>
      'Обновите Pulse на обоих устройствах для сопряжения.';

  @override
  String get syncFailureBelongsToAnotherSpace =>
      'Устройство уже принадлежит другому пространству. Данные не изменены.';

  @override
  String get syncFailureRequiresEmptyDatabase =>
      'Для подключения нужна пустая база. Существующие данные не изменены.';

  @override
  String get syncFailureCannotPairWithSelf =>
      'Нельзя подключить устройство к самому себе.';

  @override
  String get syncFailureConfirmationExpired =>
      'Подтверждение истекло. Создайте новое приглашение.';

  @override
  String get syncFailurePairingCancelled => 'Сопряжение отменено.';

  @override
  String get syncFailureRequestClosed => 'Запрос уже закрыт.';

  @override
  String get syncFailurePairingDidNotComplete =>
      'Второе устройство не завершило подключение. Создайте новое приглашение.';

  @override
  String get syncFailurePairingDeclined => 'Подключение отклонено.';

  @override
  String get syncFailureAccessRevoked => 'Доступ устройства отозван.';

  @override
  String get syncFailureDeviceNotPaired => 'Устройство не подключено.';

  @override
  String get syncFailureFinishSpaceSetup =>
      'Сначала завершите подключение пространства.';

  @override
  String get syncFailureAccessNotConfirmed =>
      'Второе устройство не подтвердило доступ. Выполните сопряжение заново.';

  @override
  String get syncFailureConflictOwnerOnly =>
      'Этот конфликт решает устройство, начавшее обмен.';

  @override
  String get syncFailureCertificateChanged =>
      'Сертификат устройства изменился.';

  @override
  String get syncFailurePeerBusy => 'На втором устройстве уже идёт обмен.';

  @override
  String get syncFailurePeerStorageFailed =>
      'Не удалось прочитать или сохранить заметки или Canvas на втором устройстве.';

  @override
  String get syncFailureRequestDenied =>
      'Устройство отклонило запрос. Проверьте приглашение и доступ.';

  @override
  String get syncFailureSpaceNotSet => 'Пространство не настроено.';

  @override
  String get syncFailureInvitationUsed =>
      'Приглашение истекло или уже использовано.';

  @override
  String get syncFailureNotAuthorized => 'Устройство не авторизовано.';

  @override
  String get syncFailureDifferentSpaces =>
      'Устройства принадлежат разным пространствам.';

  @override
  String get syncFailureMatchVersions =>
      'Установите одинаковую версию Pulse на обоих устройствах.';

  @override
  String get syncFailureNoUniqueCanvasIds =>
      'Canvas содержит карточки или связи без уникальных ID.';

  @override
  String get syncFailureMissingLinkedCard =>
      'На доске есть связь с отсутствующей карточкой. Включите карточку или уберите связь.';

  @override
  String get syncFailureRecordIdChanged =>
      'Выбранные поля меняют идентификатор записи.';

  @override
  String get syncFailureSaveReceiveFailed =>
      'Не удалось сохранить настройки приёма.';

  @override
  String syncFailureUnreachable(String endpoint) {
    return 'Не удалось подключиться к $endpoint. Проверьте адрес, приём в Pulse и доступ к локальной сети в VPN.';
  }

  @override
  String syncFailureTimeout(String endpoint) {
    return 'Устройство $endpoint не ответило вовремя. Проверьте приём в Pulse и доступ к локальной сети в VPN.';
  }

  @override
  String get syncFailureConflictChanged =>
      'Запись изменилась. Откройте конфликт заново.';

  @override
  String get syncFailureNoteTooLarge =>
      'Одна из Markdown-заметок превышает лимит синхронизации в 1 МБ.';

  @override
  String get syncFailureNotesDifferOnlyByCase =>
      'В папке Notes есть имена, различающиеся только регистром.';

  @override
  String get syncFailureNotesFolderChanged =>
      'Папка Notes недоступна или её содержимое изменилось. Повторите обмен.';

  @override
  String get syncFailureCannotMergeVersions =>
      'Эти версии нельзя объединить. Обновите список конфликтов.';

  @override
  String get syncFailureBoardChanged =>
      'Canvas изменился во время обмена. Повторите синхронизацию.';

  @override
  String get syncFailureCanvasTooLarge =>
      'Файл Canvas превышает лимит синхронизации в 1 МиБ.';

  @override
  String get syncFailureCanvasLinkFailed =>
      'Не удалось создать ссылку Canvas на файл в папке Notes.';

  @override
  String get syncFailureCanvasFileUnavailable =>
      'Путь к файлу карточки Canvas недоступен на этом устройстве.';

  @override
  String get syncActionFailed =>
      'Не удалось завершить действие. Данные сохранены локально.';

  @override
  String get syncExchangeActionFailed => 'Не удалось завершить обмен.';

  @override
  String get syncReceiveChangeFailed =>
      'Не удалось изменить приём по локальной сети.';

  @override
  String get syncPairRequestFailed => 'Не удалось запросить сопряжение.';

  @override
  String get syncCreateQrFailed => 'Не удалось создать QR сопряжения.';

  @override
  String get syncPairQrFailed => 'Не удалось подключиться по QR.';

  @override
  String get syncReceiveIpChangeFailed => 'Не удалось изменить IP для приёма.';

  @override
  String get syncConfirmPairingFailed => 'Не удалось подтвердить сопряжение.';

  @override
  String get syncLoadConflictsFailed => 'Не удалось загрузить конфликты.';

  @override
  String get syncApplyVersionFailed => 'Не удалось применить версию.';

  @override
  String get syncSaveChoicesFailed =>
      'Не удалось сохранить выбранные значения. Проверьте связи и даты или обновите список конфликтов.';

  @override
  String get syncChoicesInvalid =>
      'Выбранные значения несовместимы. Проверьте даты, связи и типы карточек.';

  @override
  String get workLogRemove => 'Удалить ворклог';

  @override
  String get workLogUnderMinute => '< 1 мин';

  @override
  String workLogCount(int count) {
    return 'Ворклоги · $count';
  }

  @override
  String workLogToday(String duration) {
    return 'Сегодня: $duration';
  }

  @override
  String workLogShowMore(int count) {
    return 'Показать ещё ($count)';
  }

  @override
  String workLogDateLabel(String date, String time) {
    return 'Дата: $date, $time';
  }

  @override
  String workLogStartTime(String time) {
    return 'Начало: $time';
  }

  @override
  String workLogEndTime(String time) {
    return 'Конец: $time';
  }

  @override
  String get workLogTimePair => 'Укажите начало и конец или уберите время.';

  @override
  String get workLogSaveFailed =>
      'Не удалось сохранить запись. Попробуйте ещё раз.';

  @override
  String get taskAttachExistingFailed =>
      'Не удалось привязать задачу. Проверьте связь и повторите попытку.';

  @override
  String get workLogsLoadFailed => 'Не удалось загрузить ворклоги';

  @override
  String get yesterday => 'Вчера';

  @override
  String get workLogNoDescription => 'Без описания';

  @override
  String get workLogs => 'Ворклоги';

  @override
  String get workLogNoTime => 'Время не указано';

  @override
  String get workLogUpdateFailed => 'Не удалось сохранить изменения.';

  @override
  String get workLogsHeading => 'Ворклоги (Этапы выполнения)';

  @override
  String get workLogAdd => 'Добавить ворклог';

  @override
  String get workLogEdit => 'Редактировать ворклог';

  @override
  String get workLogsEmpty => 'Нет ворклогов для этой задачи';

  @override
  String get workLogDescription => 'Описание этапа';

  @override
  String get workLogDescriptionHint => 'Что было сделано...';

  @override
  String get workLogEnd => 'Конец';

  @override
  String get workLogWithoutTime => 'Без времени';

  @override
  String get taskPrevious => 'Предыдущая задача';

  @override
  String get taskNext => 'Следующая задача';

  @override
  String get taskLinks => 'Связанные задачи';

  @override
  String get taskSequence => 'Последовательность выполнения';

  @override
  String get taskAddPrevious => 'Добавить предыдущую задачу';

  @override
  String get taskCurrent => 'Текущая задача';

  @override
  String get taskNoLink => 'Без связи';

  @override
  String get taskUnlink => 'Убрать связь';

  @override
  String get taskUnlinkFailed => 'Не удалось убрать связь.';

  @override
  String get taskNoLinkCandidates => 'Нет доступных задач';

  @override
  String get taskLinkChangeFailed =>
      'Не удалось изменить связь. Откройте список задач заново.';

  @override
  String get taskPickerSearch => 'Поиск по названию…';

  @override
  String get taskPickerLinkExisting => 'Связать с существующей задачей';

  @override
  String get taskPickerSearchOrCreate => 'Найти или создать задачу…';

  @override
  String taskPickerCreate(String title) {
    return 'Создать «$title»';
  }

  @override
  String get taskAttachExistingSubtask => 'Добавить существующую подзадачу';

  @override
  String get taskAttachExisting => 'Добавить существующую задачу';

  @override
  String get taskNoSubtaskCandidates => 'Нет доступных задач для подзадачи';

  @override
  String get taskNoUnassignedToAttach => 'Нет задач без проекта';

  @override
  String quickTaskSavedMany(int count) {
    return 'Добавлено задач: $count';
  }

  @override
  String quickTaskPartialSave(int count) {
    return 'Сохранено: $count. В заметке остались задачи для повторной попытки.';
  }

  @override
  String quickTaskDraftCount(int count) {
    return 'Черновики задач · $count';
  }

  @override
  String quickTaskUnknownProject(String name) {
    return 'Проект «$name» не найден. Выберите проект.';
  }

  @override
  String quickTaskDuplicateProject(String name) {
    return 'У нескольких проектов название «$name». Выберите нужный.';
  }

  @override
  String quickTaskDeadlineOn(String date) {
    return 'Дедлайн $date';
  }

  @override
  String quickTaskStartAt(String time) {
    return 'Начало · $time';
  }

  @override
  String quickTaskEndAt(String time) {
    return 'Конец · $time';
  }

  @override
  String get quickTaskDuplicateField =>
      'Для задачи указан один и тот же параметр несколько раз.';

  @override
  String get quickTaskInvalidDate => 'Уточните дату задачи.';

  @override
  String get quickTaskInvalidDeadline => 'Уточните дату дедлайна.';

  @override
  String get quickTaskInvalidTime => 'Уточните время задачи.';

  @override
  String get quickTaskMissingProjectName => 'Укажите название проекта.';

  @override
  String get quickTaskMissingTitle => 'Добавьте название задачи.';

  @override
  String get quickTaskSaveFailed =>
      'Не удалось сохранить задачи. Попробуйте ещё раз.';

  @override
  String get quickTaskTitle => 'Быстрый ввод';

  @override
  String get quickTaskSavedOne => 'Задача создана';

  @override
  String get quickTaskDate => 'Дата задачи';

  @override
  String get quickTaskLoadingProjects => 'Загружаем проекты…';

  @override
  String get quickTaskNoProjects => 'Пока нет проектов.';

  @override
  String get quickTaskExample => 'Завтра в 7 утра сделать дз, проект: Учёба';

  @override
  String get quickTaskInputHelp =>
      'Плашки появляются после пробела. Новая строка — новая задача.';

  @override
  String get quickTaskAddOne => 'Добавить задачу';

  @override
  String get quickTaskAddMany => 'Добавить задачи';

  @override
  String get quickTaskEditTitle => 'Изменить название';

  @override
  String get quickTaskEditDate => 'Изменить дату';

  @override
  String get quickTaskEditTime => 'Изменить время';

  @override
  String get quickTaskEditDeadline => 'Изменить дедлайн';

  @override
  String get quickTaskEditPriority => 'Изменить приоритет';

  @override
  String get quickTaskEditProject => 'Изменить проект';

  @override
  String get quickTaskUntitled => 'Без названия';

  @override
  String get quickTaskTimeLabel => 'Время';

  @override
  String get quickTaskTime => 'Время задачи';

  @override
  String get quickTaskAddEnd => 'Добавить окончание';

  @override
  String get quickTaskClearEnd => 'Убрать окончание';

  @override
  String get quickTaskTimeOrder => 'Окончание должно быть позже начала.';

  @override
  String get clearTime => 'Убрать время';

  @override
  String get canvasPngFailed => 'Не удалось сформировать PNG.';

  @override
  String get syncCancel => 'Прервать синхронизацию';

  @override
  String get syncCancelling => 'Прерываем синхронизацию…';

  @override
  String get syncCancelled => 'Синхронизация отменена';

  @override
  String get syncCancelFailed =>
      'Не удалось прервать синхронизацию. Повторите попытку.';

  @override
  String get projectStructure => 'Структура';

  @override
  String get projectTypeLabel => 'Проект';

  @override
  String get projectProgressTitle => 'Прогресс проекта';

  @override
  String get projectTasksTotal => 'Всего задач';

  @override
  String get projectSubprojectsTotal => 'Подпроектов';

  @override
  String get projectDeadlines => 'Дедлайны';

  @override
  String get projectFilters => 'Фильтры';

  @override
  String get projectSort => 'Сортировка';

  @override
  String get projectFilterCompletion => 'Выполнение';

  @override
  String get projectFilterOpen => 'Незавершённые';

  @override
  String get projectFilterDeadline => 'Дедлайн';

  @override
  String get projectFilterScheduled => 'С дедлайном';

  @override
  String get projectFilterOverdue => 'Просроченные';

  @override
  String get projectFilterNoDeadline => 'Без дедлайна';

  @override
  String get projectSortOriginal => 'По умолчанию';

  @override
  String get projectSortDeadline => 'По дедлайну';

  @override
  String get projectSortProgress => 'По прогрессу';

  @override
  String get newNotesFolder => 'Новая папка';

  @override
  String get folderName => 'Название папки';

  @override
  String get folderNameConflict =>
      'В этой папке уже есть файл или папка с таким названием.';

  @override
  String get folderInvalidName =>
      'Укажите допустимое имя папки без пути и специальных символов.';

  @override
  String folderCreateError(String details) {
    return 'Не удалось создать папку: $details';
  }

  @override
  String get moveNoteToFolder => 'Переместить в папку…';

  @override
  String noteMoveError(String details) {
    return 'Не удалось переместить заметку: $details';
  }

  @override
  String get notesRootFolder => 'Заметки';

  @override
  String get emptyNotesFolder => 'Пустая папка';

  @override
  String folderNoteCount(int count) {
    return 'Заметок: $count';
  }

  @override
  String folderChildCount(int count) {
    return 'Папок: $count';
  }

  @override
  String get projectResources => 'Ресурсы';

  @override
  String get projectNoResources =>
      'Добавьте файлы, заметки или канвасы проекта';

  @override
  String get resourceAddFile => 'Добавить файл';

  @override
  String get resourceLinkExisting => 'Привязать ресурс';

  @override
  String get resourceCreateCanvas => 'Создать канвас проекта';

  @override
  String get resourceExtendCanvas => 'Дополнить из проекта';

  @override
  String get resourceDetach => 'Отвязать от проекта';

  @override
  String get resourceCopy => 'Создать копию';

  @override
  String get resourceUnavailable => 'Источник недоступен';

  @override
  String get resourceOpenExternal => 'Открыть файл';

  @override
  String get resourceSearch => 'Поиск ресурсов...';

  @override
  String get resourceAll => 'Все ресурсы';

  @override
  String get resourceCategoryNotes => 'Заметки';

  @override
  String get resourceCategoryCanvases => 'Канвасы / Графы';

  @override
  String get resourceCategoryImages => 'Изображения';

  @override
  String get resourceCategoryTables => 'Таблицы';

  @override
  String get resourceCategoryDocuments => 'Документы (PDF)';

  @override
  String get resourceCategoryOther => 'Другое';

  @override
  String get resourceSortUpdated => 'Изменено ↓';

  @override
  String get resourceSortName => 'Название';

  @override
  String get resourceSortType => 'Тип';

  @override
  String get resourceSort => 'Сортировка ресурсов';

  @override
  String get resourceGridView => 'Сетка';

  @override
  String get resourceListView => 'Список';

  @override
  String get resourceNewNote => 'Новая заметка';

  @override
  String get resourceNoteTitle => 'Название заметки';

  @override
  String get resourceNewCanvas => 'Новый канвас';

  @override
  String get resourceAddImage => 'Добавить фото';

  @override
  String get resourceAddTable => 'Добавить таблицу';

  @override
  String get resourceUpload => 'Загрузить файл';

  @override
  String get resourcePinned => 'Закреплённые';

  @override
  String get resourcePin => 'Закрепить';

  @override
  String get resourceUnpin => 'Открепить';

  @override
  String get resourceNoMatches => 'По выбранным фильтрам ничего не найдено';

  @override
  String get resourceHideSidebar => 'Скрыть категории ресурсов';

  @override
  String get resourceShowSidebar => 'Показать категории ресурсов';

  @override
  String get projectResizePanel =>
      'Потяните, чтобы изменить ширину панели. Двойной клик — сброс';

  @override
  String get resourceSyncLimit =>
      'Файл сохранён локально. Синхронизация поддерживает вложения до 32 МиБ.';

  @override
  String get projectExpand => 'Развернуть ветку';

  @override
  String get projectCollapse => 'Свернуть ветку';

  @override
  String get projectNoDeadlines => 'В этой ветке нет дедлайнов';

  @override
  String projectOverdueDate(String date) {
    return 'Просрочено · $date';
  }

  @override
  String projectSubprojectCount(int count) {
    return 'Подпроектов: $count';
  }

  @override
  String get libraryLinks => 'Ссылки';

  @override
  String get linksSubtitle => 'Ресурсы из интернета в папке Pulse/Links';

  @override
  String get newLink => 'Новая ссылка';

  @override
  String get linkTitle => 'Название';

  @override
  String get linkUrl => 'URL';

  @override
  String get linkDescription => 'Описание';

  @override
  String get linkPreviewUrl => 'URL изображения превью (необязательно)';

  @override
  String get linkOpen => 'Открыть ссылку';

  @override
  String get linkCopy => 'Скопировать ссылку';

  @override
  String get linkCopied => 'Ссылка скопирована';

  @override
  String get linkRelatedNotes => 'Связанные заметки';

  @override
  String get linkChooseNotes => 'Выбрать связанные заметки';

  @override
  String get linkInvalid => 'Недопустимые данные ссылки';

  @override
  String get linkEmpty => 'В этой папке пока нет ссылок';

  @override
  String get linkSearch => 'Поиск ссылок…';

  @override
  String get linkDeleteTitle => 'Удалить ссылку?';

  @override
  String get linkDeleteBody =>
      'Файл .link будет удалён. Сам ресурс и связанные заметки сохранятся.';

  @override
  String get linkValidation => 'Укажите название и допустимый HTTP(S) URL.';

  @override
  String get linkAdded => 'Добавлено';

  @override
  String get linkFavorite => 'Избранное';

  @override
  String get linkFolder => 'Новая папка';

  @override
  String get linkMove => 'Переместить в папку';

  @override
  String get linkGallery => 'Галерея';

  @override
  String get linkList => 'Список';

  @override
  String get linkEdit => 'Редактировать ссылку';

  @override
  String get linkUnavailableNote => 'Заметка недоступна';

  @override
  String get linkSaveError =>
      'Не удалось сохранить ссылку. Обновите список и повторите.';

  @override
  String get canvasFilterGroups => 'Фильтрационные группы';

  @override
  String get createCanvasFilterGroup => 'Создать фильтрационную группу';

  @override
  String get canvasFilterGroupName => 'Название группы';

  @override
  String get canvasFilterGroupHelp =>
      'Скрывайте и показывайте выбранные карточки вместе.';

  @override
  String get hideCanvasFilterGroup => 'Скрыть группу';

  @override
  String get showCanvasFilterGroup => 'Показать группу';

  @override
  String get removeCanvasFilterGroup => 'Удалить группу';

  @override
  String get addToCanvasFilterGroup => 'Добавить в фильтрационную группу…';

  @override
  String get canvasNoFilterGroupMembership => 'Не входит в группы';

  @override
  String removeFromNamedCanvasFilterGroup(String group) {
    return 'Убрать из группы «$group»';
  }

  @override
  String get libraryForward => 'Вперёд';

  @override
  String get librarySubtitle => 'Заметки, ссылки и файлы в одном месте';

  @override
  String get libraryAddResource => 'Добавить ресурс';

  @override
  String get libraryUp => 'На уровень выше';

  @override
  String libraryItemCount(int count) {
    return 'Материалов: $count';
  }

  @override
  String get resourceRenameFolder => 'Переименовать папку';

  @override
  String get resourceDeleteFolder => 'Удалить папку';

  @override
  String resourceDeleteFilePrompt(String name) {
    return 'Файл «$name» будет перемещён в корзину. Его можно восстановить из меню «Ресурсы».';
  }

  @override
  String get resourceTrash => 'Корзина';

  @override
  String get resourceTrashEmpty => 'Корзина пуста';

  @override
  String get resourceTrashClear => 'Очистить корзину';

  @override
  String get resourceTrashClearPrompt =>
      'Удалить все вложения и записи о ссылках из корзины навсегда?';

  @override
  String get resourceTrashRestore => 'Восстановить';

  @override
  String get resourceTrashPurge => 'Удалить навсегда';

  @override
  String resourceTrashPurgePrompt(String name) {
    return 'Удалить «$name» с диска без возможности восстановления из корзины?';
  }

  @override
  String resourceTrashPurgeLinkPrompt(String name) {
    return 'Удалить ссылку на «$name» из корзины навсегда? Будет удалена только запись о ссылке.';
  }

  @override
  String get resourceTrashUnknownFolder =>
      'Исходная папка неизвестна. Восстановление в корень вложений.';

  @override
  String get resourceTrashConflict =>
      'В папке уже есть файл с таким именем. Переименуйте его перед восстановлением.';

  @override
  String resourceTrashError(String details) {
    return 'Не удалось выполнить операцию с корзиной: $details';
  }

  @override
  String get resourceDeleteFileLink => 'Удалить ссылку на файл';

  @override
  String resourceDeleteFileLinkPrompt(String name) {
    return 'Убрать ссылку на «$name» из библиотеки?';
  }

  @override
  String resourceDeleteFileError(String details) {
    return 'Не удалось удалить файл: $details';
  }

  @override
  String resourceDeleteFolderPrompt(String name) {
    return 'Удалить папку «$name» и всё содержимое из библиотеки? Резервная копия сохранится в Backups/ResourceFolders.';
  }

  @override
  String resourceFolderError(String details) {
    return 'Не удалось изменить папку: $details';
  }

  @override
  String get updatesShutdownError =>
      'Pulse не удалось завершить работу. Установщик будет ждать. Проверьте данные и закройте Pulse вручную.';

  @override
  String get updatesAutomatic => 'Автоматически проверять обновления';

  @override
  String get updatesAutomaticHelp =>
      'Раз в сутки. Установка — после вашего подтверждения.';

  @override
  String get updatesWindow => 'Обновления Pulse';

  @override
  String get updatesChecking => 'Проверяем обновления…';

  @override
  String get updatesCheckingHelp =>
      'Ищем последнюю стабильную версию на GitHub.';

  @override
  String get updatesCurrent => 'У вас последняя версия';

  @override
  String get updatesCurrentHelp =>
      'Более новых стабильных версий Pulse пока нет.';

  @override
  String get updatesAvailable => 'Доступно обновление';

  @override
  String get updatesAvailableHelp =>
      'Pulse проверит подпись установщика и попросит подтверждение перед закрытием.';

  @override
  String get updatesManualHelp =>
      'Эту версию можно скачать на GitHub. Автоматическая установка для неё пока недоступна.';

  @override
  String get updatesAndroidHelp =>
      'Откройте выпуск на GitHub и скачайте файл с окончанием -android.apk. Подтвердите установку в Android.';

  @override
  String get updatesAndroidTestHelp =>
      'У вас тестовая подпись. Перед переходом на основной APK сохраните полный ZIP вне приложения и проверьте восстановление. Не удаляйте Pulse до проверки.';

  @override
  String get updatesAndroidPending => 'APK ещё не опубликован';

  @override
  String get updatesAndroidPendingHelp =>
      'Вышла новая версия Pulse, но основной APK для Android пока недоступен. Проверьте позже.';

  @override
  String get updatesConnection => 'Нет связи с GitHub';

  @override
  String get updatesOfflineHelp =>
      'Проверьте подключение к интернету и попробуйте снова.';

  @override
  String get updatesUnavailable => 'Не удалось проверить обновления';

  @override
  String get updatesUnavailableHelp =>
      'GitHub не вернул сведения о выпуске. Попробуйте позже.';

  @override
  String get updatesInvalidHelp =>
      'Данные обновления неполные или повреждены. Проверьте выпуск на GitHub.';

  @override
  String get updatesOpen => 'Открыть на GitHub';

  @override
  String get updatesDownload => 'Скачать обновление';

  @override
  String get updatesLater => 'Позже';

  @override
  String get updatesDone => 'Готово';

  @override
  String get updatesDownloadError =>
      'Не удалось начать загрузку. Попробуйте ещё раз.';

  @override
  String get updatesCheck => 'Проверить обновления';

  @override
  String get updatesCurrentVersion => 'Текущая версия';

  @override
  String get updatesError =>
      'Не удалось проверить обновления. Попробуйте позже.';

  @override
  String get updatesInstallTitle => 'Установить обновление Pulse';

  @override
  String get updatesCloseEditors =>
      'Сохраните изменения и закройте открытые диалоги и редакторы, затем повторите установку.';

  @override
  String get updatesInstallPrompt =>
      'Сохраните незавершённые правки перед продолжением. Pulse завершит отложенные записи, закроется и запустит установщик обновления.';

  @override
  String get updatesInstall => 'Установить обновление';

  @override
  String get updatesSaveError =>
      'Не удалось завершить сохранение данных. Обновление отменено.';
}
