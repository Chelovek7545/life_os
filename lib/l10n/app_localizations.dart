import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ru'),
    Locale('en'),
  ];

  /// No description provided for @themeSaveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить тему. Восстановлен предыдущий сохранённый вариант.'**
  String get themeSaveError;

  /// No description provided for @appTheme.
  ///
  /// In ru, this message translates to:
  /// **'Тема оформления'**
  String get appTheme;

  /// No description provided for @themeSystem.
  ///
  /// In ru, this message translates to:
  /// **'Системная'**
  String get themeSystem;

  /// No description provided for @themeSystemHelp.
  ///
  /// In ru, this message translates to:
  /// **'Следовать настройкам устройства'**
  String get themeSystemHelp;

  /// No description provided for @themeLight.
  ///
  /// In ru, this message translates to:
  /// **'Светлая'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In ru, this message translates to:
  /// **'Тёмная'**
  String get themeDark;

  /// No description provided for @accentColor.
  ///
  /// In ru, this message translates to:
  /// **'Акцентный цвет'**
  String get accentColor;

  /// No description provided for @accentColorHelp.
  ///
  /// In ru, this message translates to:
  /// **'Цвет применяется сразу и сохраняется. Оттенки интерфейса подстраиваются для читаемости.'**
  String get accentColorHelp;

  /// No description provided for @accentCustomColor.
  ///
  /// In ru, this message translates to:
  /// **'Свой цвет'**
  String get accentCustomColor;

  /// No description provided for @accentPreview.
  ///
  /// In ru, this message translates to:
  /// **'Предпросмотр'**
  String get accentPreview;

  /// No description provided for @accentReset.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть оранжевый'**
  String get accentReset;

  /// No description provided for @accentSaveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить цвет. Восстановлен предыдущий сохранённый вариант.'**
  String get accentSaveError;

  /// No description provided for @accentOrange.
  ///
  /// In ru, this message translates to:
  /// **'Оранжевый'**
  String get accentOrange;

  /// No description provided for @accentBlue.
  ///
  /// In ru, this message translates to:
  /// **'Синий'**
  String get accentBlue;

  /// No description provided for @accentViolet.
  ///
  /// In ru, this message translates to:
  /// **'Фиолетовый'**
  String get accentViolet;

  /// No description provided for @accentGreen.
  ///
  /// In ru, this message translates to:
  /// **'Зелёный'**
  String get accentGreen;

  /// No description provided for @accentCyan.
  ///
  /// In ru, this message translates to:
  /// **'Голубой'**
  String get accentCyan;

  /// No description provided for @accentRose.
  ///
  /// In ru, this message translates to:
  /// **'Розовый'**
  String get accentRose;

  /// No description provided for @accentAmber.
  ///
  /// In ru, this message translates to:
  /// **'Янтарный'**
  String get accentAmber;

  /// No description provided for @noteChooseNoteLink.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка на заметку'**
  String get noteChooseNoteLink;

  /// No description provided for @noteChooseFileLink.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка на файл'**
  String get noteChooseFileLink;

  /// No description provided for @notePickDeviceFile.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать с устройства'**
  String get notePickDeviceFile;

  /// No description provided for @noteLocalLinksEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Ничего не найдено'**
  String get noteLocalLinksEmpty;

  /// No description provided for @noteLinkSavedTab.
  ///
  /// In ru, this message translates to:
  /// **'Saved'**
  String get noteLinkSavedTab;

  /// No description provided for @noteLinkQuick.
  ///
  /// In ru, this message translates to:
  /// **'Quick'**
  String get noteLinkQuick;

  /// No description provided for @noteLinkOpenError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть ссылку'**
  String get noteLinkOpenError;

  /// No description provided for @noteSavedLinkUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Сохранённая ссылка недоступна'**
  String get noteSavedLinkUnavailable;

  /// No description provided for @noteSharedLinkHint.
  ///
  /// In ru, this message translates to:
  /// **'Название и адрес общие. Изменения появятся во всех заметках с этой ссылкой.'**
  String get noteSharedLinkHint;

  /// No description provided for @noteSavedLinks.
  ///
  /// In ru, this message translates to:
  /// **'Сохранённые ссылки'**
  String get noteSavedLinks;

  /// No description provided for @noteSaveLinkToLibrary.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить в Links'**
  String get noteSaveLinkToLibrary;

  /// No description provided for @noteLinkAlreadySaved.
  ///
  /// In ru, this message translates to:
  /// **'Уже в сохранённых ссылках'**
  String get noteLinkAlreadySaved;

  /// No description provided for @noteLinkSaved.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка сохранена в Links'**
  String get noteLinkSaved;

  /// No description provided for @noteNoMatchingLinks.
  ///
  /// In ru, this message translates to:
  /// **'Подходящих ссылок нет'**
  String get noteNoMatchingLinks;

  /// No description provided for @noteInvalidAddress.
  ///
  /// In ru, this message translates to:
  /// **'Введите адрес ссылки или путь к файлу'**
  String get noteInvalidAddress;

  /// No description provided for @noteTextStyle.
  ///
  /// In ru, this message translates to:
  /// **'Стиль текста'**
  String get noteTextStyle;

  /// No description provided for @noteParagraph.
  ///
  /// In ru, this message translates to:
  /// **'Текст'**
  String get noteParagraph;

  /// No description provided for @noteHeading.
  ///
  /// In ru, this message translates to:
  /// **'Заголовок {level}'**
  String noteHeading(int level);

  /// No description provided for @noteBold.
  ///
  /// In ru, this message translates to:
  /// **'Полужирный'**
  String get noteBold;

  /// No description provided for @noteItalic.
  ///
  /// In ru, this message translates to:
  /// **'Курсив'**
  String get noteItalic;

  /// No description provided for @noteUnderline.
  ///
  /// In ru, this message translates to:
  /// **'Подчёркнутый'**
  String get noteUnderline;

  /// No description provided for @noteStrike.
  ///
  /// In ru, this message translates to:
  /// **'Зачёркнутый'**
  String get noteStrike;

  /// No description provided for @noteInlineCode.
  ///
  /// In ru, this message translates to:
  /// **'Код в строке'**
  String get noteInlineCode;

  /// No description provided for @noteCodeBlock.
  ///
  /// In ru, this message translates to:
  /// **'Блок кода'**
  String get noteCodeBlock;

  /// No description provided for @noteBulletList.
  ///
  /// In ru, this message translates to:
  /// **'Маркированный список'**
  String get noteBulletList;

  /// No description provided for @noteNumberedList.
  ///
  /// In ru, this message translates to:
  /// **'Нумерованный список'**
  String get noteNumberedList;

  /// No description provided for @noteTaskList.
  ///
  /// In ru, this message translates to:
  /// **'Список задач'**
  String get noteTaskList;

  /// No description provided for @noteQuote.
  ///
  /// In ru, this message translates to:
  /// **'Цитата'**
  String get noteQuote;

  /// No description provided for @noteInsertLink.
  ///
  /// In ru, this message translates to:
  /// **'Вставить ссылку'**
  String get noteInsertLink;

  /// No description provided for @noteInsertImage.
  ///
  /// In ru, this message translates to:
  /// **'Вставить изображение'**
  String get noteInsertImage;

  /// No description provided for @noteInsertTable.
  ///
  /// In ru, this message translates to:
  /// **'Вставить таблицу'**
  String get noteInsertTable;

  /// No description provided for @noteInsertWidget.
  ///
  /// In ru, this message translates to:
  /// **'Вставить виджет'**
  String get noteInsertWidget;

  /// No description provided for @noteWidgetCounter.
  ///
  /// In ru, this message translates to:
  /// **'Счётчик'**
  String get noteWidgetCounter;

  /// No description provided for @noteWidgetCard.
  ///
  /// In ru, this message translates to:
  /// **'Трекер воды'**
  String get noteWidgetCard;

  /// No description provided for @noteWidgetExpenses.
  ///
  /// In ru, this message translates to:
  /// **'Журнал расходов'**
  String get noteWidgetExpenses;

  /// No description provided for @noteWidgetLinked.
  ///
  /// In ru, this message translates to:
  /// **'Связанные виджеты'**
  String get noteWidgetLinked;

  /// No description provided for @noteWidgetSource.
  ///
  /// In ru, this message translates to:
  /// **'Источник'**
  String get noteWidgetSource;

  /// No description provided for @noteWidgetUses.
  ///
  /// In ru, this message translates to:
  /// **'Общие данные'**
  String get noteWidgetUses;

  /// No description provided for @noteWidgetExportLinks.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить .widget со ссылками на источники'**
  String get noteWidgetExportLinks;

  /// No description provided for @noteWidgetCopyLinks.
  ///
  /// In ru, this message translates to:
  /// **'Копировать YAML со ссылками на источники'**
  String get noteWidgetCopyLinks;

  /// No description provided for @noteWidgetNoEntries.
  ///
  /// In ru, this message translates to:
  /// **'Пока нет записей'**
  String get noteWidgetNoEntries;

  /// No description provided for @noteWidgetSearch.
  ///
  /// In ru, this message translates to:
  /// **'Поиск в списке'**
  String get noteWidgetSearch;

  /// No description provided for @noteWidgetPreviousPoint.
  ///
  /// In ru, this message translates to:
  /// **'Предыдущая точка'**
  String get noteWidgetPreviousPoint;

  /// No description provided for @noteWidgetNextPoint.
  ///
  /// In ru, this message translates to:
  /// **'Следующая точка'**
  String get noteWidgetNextPoint;

  /// No description provided for @noteWidgetSort.
  ///
  /// In ru, this message translates to:
  /// **'Сортировка списка'**
  String get noteWidgetSort;

  /// No description provided for @noteWidgetDefaultOrder.
  ///
  /// In ru, this message translates to:
  /// **'По умолчанию'**
  String get noteWidgetDefaultOrder;

  /// No description provided for @noteWidgetAsc.
  ///
  /// In ru, this message translates to:
  /// **'По возрастанию'**
  String get noteWidgetAsc;

  /// No description provided for @noteWidgetDesc.
  ///
  /// In ru, this message translates to:
  /// **'По убыванию'**
  String get noteWidgetDesc;

  /// No description provided for @noteWidgetNoMatches.
  ///
  /// In ru, this message translates to:
  /// **'Нет совпадений'**
  String get noteWidgetNoMatches;

  /// No description provided for @noteWidgetNoData.
  ///
  /// In ru, this message translates to:
  /// **'Нет данных'**
  String get noteWidgetNoData;

  /// No description provided for @noteWidgetBlank.
  ///
  /// In ru, this message translates to:
  /// **'Без значения'**
  String get noteWidgetBlank;

  /// No description provided for @noteWidgetOtherGroups.
  ///
  /// In ru, this message translates to:
  /// **'Другие группы'**
  String get noteWidgetOtherGroups;

  /// No description provided for @noteWidgetInvalidShares.
  ///
  /// In ru, this message translates to:
  /// **'Для долей нужны неотрицательные значения с суммой больше нуля.'**
  String get noteWidgetInvalidShares;

  /// No description provided for @noteWidgetMore.
  ///
  /// In ru, this message translates to:
  /// **'Показать ещё'**
  String get noteWidgetMore;

  /// No description provided for @noteWidgetDeleteEntry.
  ///
  /// In ru, this message translates to:
  /// **'Удалить эту запись?'**
  String get noteWidgetDeleteEntry;

  /// No description provided for @noteWidgetRequired.
  ///
  /// In ru, this message translates to:
  /// **'Заполните поле'**
  String get noteWidgetRequired;

  /// No description provided for @noteWidgetNumber.
  ///
  /// In ru, this message translates to:
  /// **'Введите число'**
  String get noteWidgetNumber;

  /// No description provided for @noteWidgetInteger.
  ///
  /// In ru, this message translates to:
  /// **'Введите целое число'**
  String get noteWidgetInteger;

  /// No description provided for @noteWidgetDate.
  ///
  /// In ru, this message translates to:
  /// **'Введите дату в формате ГГГГ-ММ-ДД'**
  String get noteWidgetDate;

  /// No description provided for @noteWidgetFull.
  ///
  /// In ru, this message translates to:
  /// **'Достигнут лимит записей'**
  String get noteWidgetFull;

  /// No description provided for @noteWidgetStale.
  ///
  /// In ru, this message translates to:
  /// **'Карточка изменилась. Откройте форму заново.'**
  String get noteWidgetStale;

  /// No description provided for @noteWidgetTooLarge.
  ///
  /// In ru, this message translates to:
  /// **'Виджет не помещается в блок. Сократите текст или перенесите часть записей.'**
  String get noteWidgetTooLarge;

  /// No description provided for @noteWidgetImport.
  ///
  /// In ru, this message translates to:
  /// **'Из файла .widget'**
  String get noteWidgetImport;

  /// No description provided for @noteWidgetInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Проверьте виджет в исходнике. {field}'**
  String noteWidgetInvalid(String field);

  /// No description provided for @noteWidgetFileError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось прочитать файл .widget в UTF-8.'**
  String get noteWidgetFileError;

  /// No description provided for @noteWidgetCopy.
  ///
  /// In ru, this message translates to:
  /// **'Копировать YAML с текущими значениями'**
  String get noteWidgetCopy;

  /// No description provided for @noteWidgetCopied.
  ///
  /// In ru, this message translates to:
  /// **'YAML виджета скопирован'**
  String get noteWidgetCopied;

  /// No description provided for @noteWidgetExport.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить .widget с текущими значениями'**
  String get noteWidgetExport;

  /// No description provided for @noteWidgetExported.
  ///
  /// In ru, this message translates to:
  /// **'Файл .widget сохранён'**
  String get noteWidgetExported;

  /// No description provided for @noteWidgetShareError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось скопировать или сохранить виджет.'**
  String get noteWidgetShareError;

  /// No description provided for @noteUndo.
  ///
  /// In ru, this message translates to:
  /// **'Отменить'**
  String get noteUndo;

  /// No description provided for @noteRedo.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get noteRedo;

  /// No description provided for @noteLinkAddress.
  ///
  /// In ru, this message translates to:
  /// **'Адрес ссылки'**
  String get noteLinkAddress;

  /// No description provided for @noteImageAddress.
  ///
  /// In ru, this message translates to:
  /// **'Адрес или путь к изображению'**
  String get noteImageAddress;

  /// No description provided for @noteLinkLabel.
  ///
  /// In ru, this message translates to:
  /// **'Подпись'**
  String get noteLinkLabel;

  /// No description provided for @noteColumn.
  ///
  /// In ru, this message translates to:
  /// **'Столбец {number}'**
  String noteColumn(int number);

  /// No description provided for @noteFormatBodyOnly.
  ///
  /// In ru, this message translates to:
  /// **'Форматирование доступно для основного текста заметки.'**
  String get noteFormatBodyOnly;

  /// No description provided for @noteTagsLabel.
  ///
  /// In ru, this message translates to:
  /// **'Теги'**
  String get noteTagsLabel;

  /// No description provided for @noteAllTags.
  ///
  /// In ru, this message translates to:
  /// **'Все теги'**
  String get noteAllTags;

  /// No description provided for @notePropertiesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Свойства'**
  String get notePropertiesTitle;

  /// No description provided for @noteCreatedLabel.
  ///
  /// In ru, this message translates to:
  /// **'Создано'**
  String get noteCreatedLabel;

  /// No description provided for @noteModifiedLabel.
  ///
  /// In ru, this message translates to:
  /// **'Изменено'**
  String get noteModifiedLabel;

  /// No description provided for @noteProjectLoading.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка…'**
  String get noteProjectLoading;

  /// No description provided for @noteProjectUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Проект недоступен'**
  String get noteProjectUnavailable;

  /// No description provided for @removeFromNote.
  ///
  /// In ru, this message translates to:
  /// **'Убрать из заметки'**
  String get removeFromNote;

  /// No description provided for @noteAddTags.
  ///
  /// In ru, this message translates to:
  /// **'Добавить теги'**
  String get noteAddTags;

  /// No description provided for @noteLinkProject.
  ///
  /// In ru, this message translates to:
  /// **'Связать с проектом'**
  String get noteLinkProject;

  /// No description provided for @noteMissingProject.
  ///
  /// In ru, this message translates to:
  /// **'Недоступный проект ({id})'**
  String noteMissingProject(String id);

  /// No description provided for @noteProjectsLoadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить проекты'**
  String get noteProjectsLoadError;

  /// No description provided for @noteYamlError.
  ///
  /// In ru, this message translates to:
  /// **'Ошибка в свойствах YAML. Исправьте исходник: {details}'**
  String noteYamlError(String details);

  /// No description provided for @projectNoLinkedNotes.
  ///
  /// In ru, this message translates to:
  /// **'Связанных заметок пока нет. Добавьте этот проект в свойствах заметки в Library.'**
  String get projectNoLinkedNotes;

  /// No description provided for @navPulse.
  ///
  /// In ru, this message translates to:
  /// **'ПУЛЬС'**
  String get navPulse;

  /// No description provided for @navWorkspace.
  ///
  /// In ru, this message translates to:
  /// **'ПРОСТРАНСТВО'**
  String get navWorkspace;

  /// No description provided for @navTasks.
  ///
  /// In ru, this message translates to:
  /// **'ЗАДАЧИ'**
  String get navTasks;

  /// No description provided for @navProjects.
  ///
  /// In ru, this message translates to:
  /// **'ПРОЕКТЫ'**
  String get navProjects;

  /// No description provided for @navLibrary.
  ///
  /// In ru, this message translates to:
  /// **'БИБЛИОТЕКА'**
  String get navLibrary;

  /// No description provided for @settings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get settings;

  /// No description provided for @generalSettings.
  ///
  /// In ru, this message translates to:
  /// **'Основные'**
  String get generalSettings;

  /// No description provided for @darkTheme.
  ///
  /// In ru, this message translates to:
  /// **'Тёмная тема'**
  String get darkTheme;

  /// No description provided for @darkThemeHelp.
  ///
  /// In ru, this message translates to:
  /// **'Включить ночное оформление'**
  String get darkThemeHelp;

  /// No description provided for @notifications.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления'**
  String get notifications;

  /// No description provided for @notificationsHelp.
  ///
  /// In ru, this message translates to:
  /// **'Получать push-уведомления'**
  String get notificationsHelp;

  /// No description provided for @preferences.
  ///
  /// In ru, this message translates to:
  /// **'Предпочтения'**
  String get preferences;

  /// No description provided for @appLanguage.
  ///
  /// In ru, this message translates to:
  /// **'Язык приложения'**
  String get appLanguage;

  /// No description provided for @systemLanguage.
  ///
  /// In ru, this message translates to:
  /// **'Как в системе'**
  String get systemLanguage;

  /// No description provided for @languageSaveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить язык приложения. Попробуйте ещё раз.'**
  String get languageSaveError;

  /// No description provided for @blurEffect.
  ///
  /// In ru, this message translates to:
  /// **'Эффект размытия (Blur)'**
  String get blurEffect;

  /// No description provided for @blurEffectHelp.
  ///
  /// In ru, this message translates to:
  /// **'Включить размытие стеклянных панелей'**
  String get blurEffectHelp;

  /// No description provided for @aboutSystem.
  ///
  /// In ru, this message translates to:
  /// **'О системе'**
  String get aboutSystem;

  /// No description provided for @aboutApp.
  ///
  /// In ru, this message translates to:
  /// **'О программе'**
  String get aboutApp;

  /// No description provided for @githubRepository.
  ///
  /// In ru, this message translates to:
  /// **'Исходный код на GitHub'**
  String get githubRepository;

  /// No description provided for @githubOpenError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть GitHub. Скопируйте ссылку и откройте её в браузере.'**
  String get githubOpenError;

  /// No description provided for @graphSettings.
  ///
  /// In ru, this message translates to:
  /// **'Граф'**
  String get graphSettings;

  /// No description provided for @databaseSettings.
  ///
  /// In ru, this message translates to:
  /// **'База данных'**
  String get databaseSettings;

  /// No description provided for @obsidianSettings.
  ///
  /// In ru, this message translates to:
  /// **'Интеграция с Obsidian'**
  String get obsidianSettings;

  /// No description provided for @obsidianVaultPath.
  ///
  /// In ru, this message translates to:
  /// **'Путь к хранилищу Obsidian (Vault)'**
  String get obsidianVaultPath;

  /// No description provided for @syncSettings.
  ///
  /// In ru, this message translates to:
  /// **'Локальная синхронизация'**
  String get syncSettings;

  /// No description provided for @startupFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось запустить Pulse'**
  String get startupFailed;

  /// No description provided for @startupDatabaseUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть базу данных Pulse.'**
  String get startupDatabaseUnavailable;

  /// No description provided for @databaseInaccessible.
  ///
  /// In ru, this message translates to:
  /// **'Файл базы данных недоступен'**
  String get databaseInaccessible;

  /// No description provided for @databaseInvalidPath.
  ///
  /// In ru, this message translates to:
  /// **'Выберите локальный файл SQLite'**
  String get databaseInvalidPath;

  /// No description provided for @databaseNewerVersion.
  ///
  /// In ru, this message translates to:
  /// **'Для этой базы нужна более новая версия Pulse'**
  String get databaseNewerVersion;

  /// No description provided for @databaseInvalidFile.
  ///
  /// In ru, this message translates to:
  /// **'Выбранный файл не содержит базу данных Pulse'**
  String get databaseInvalidFile;

  /// No description provided for @selectDatabaseFile.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать файл базы данных'**
  String get selectDatabaseFile;

  /// No description provided for @openFile.
  ///
  /// In ru, this message translates to:
  /// **'Открыть'**
  String get openFile;

  /// No description provided for @retry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get retry;

  /// No description provided for @startingApp.
  ///
  /// In ru, this message translates to:
  /// **'Запускаем…'**
  String get startingApp;

  /// No description provided for @newTask.
  ///
  /// In ru, this message translates to:
  /// **'Новая задача'**
  String get newTask;

  /// No description provided for @createSubtask.
  ///
  /// In ru, this message translates to:
  /// **'Создать подзадачу'**
  String get createSubtask;

  /// No description provided for @editTask.
  ///
  /// In ru, this message translates to:
  /// **'Редактирование задачи'**
  String get editTask;

  /// No description provided for @taskTitle.
  ///
  /// In ru, this message translates to:
  /// **'Название задачи'**
  String get taskTitle;

  /// No description provided for @save.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить'**
  String get save;

  /// No description provided for @taskDescription.
  ///
  /// In ru, this message translates to:
  /// **'Описание'**
  String get taskDescription;

  /// No description provided for @taskSetDay.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать день'**
  String get taskSetDay;

  /// No description provided for @taskSetStartTime.
  ///
  /// In ru, this message translates to:
  /// **'Время начала'**
  String get taskSetStartTime;

  /// No description provided for @taskSetEndTime.
  ///
  /// In ru, this message translates to:
  /// **'Время окончания'**
  String get taskSetEndTime;

  /// No description provided for @taskStartsAt.
  ///
  /// In ru, this message translates to:
  /// **'Начало'**
  String get taskStartsAt;

  /// No description provided for @taskEndsAt.
  ///
  /// In ru, this message translates to:
  /// **'Окончание'**
  String get taskEndsAt;

  /// No description provided for @taskNoDate.
  ///
  /// In ru, this message translates to:
  /// **'Без даты'**
  String get taskNoDate;

  /// No description provided for @time.
  ///
  /// In ru, this message translates to:
  /// **'Время'**
  String get time;

  /// No description provided for @taskStatus.
  ///
  /// In ru, this message translates to:
  /// **'Статус'**
  String get taskStatus;

  /// No description provided for @taskStatusInbox.
  ///
  /// In ru, this message translates to:
  /// **'Входящие'**
  String get taskStatusInbox;

  /// No description provided for @taskStatusToDo.
  ///
  /// In ru, this message translates to:
  /// **'К выполнению'**
  String get taskStatusToDo;

  /// No description provided for @taskStatusInProgress.
  ///
  /// In ru, this message translates to:
  /// **'В работе'**
  String get taskStatusInProgress;

  /// No description provided for @taskStatusDone.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get taskStatusDone;

  /// No description provided for @projects.
  ///
  /// In ru, this message translates to:
  /// **'Проекты'**
  String get projects;

  /// No description provided for @chooseProject.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать проект'**
  String get chooseProject;

  /// No description provided for @noProject.
  ///
  /// In ru, this message translates to:
  /// **'Без проекта'**
  String get noProject;

  /// No description provided for @taskDueDate.
  ///
  /// In ru, this message translates to:
  /// **'Дедлайн'**
  String get taskDueDate;

  /// No description provided for @choose.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать'**
  String get choose;

  /// No description provided for @deleteTask.
  ///
  /// In ru, this message translates to:
  /// **'Удалить задачу'**
  String get deleteTask;

  /// No description provided for @taskSaveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить изменения. Попробуйте ещё раз.'**
  String get taskSaveError;

  /// No description provided for @taskMoveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось перенести задачу'**
  String get taskMoveError;

  /// No description provided for @taskStatusError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось изменить статус задачи'**
  String get taskStatusError;

  /// No description provided for @taskLoadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить задачи'**
  String get taskLoadError;

  /// No description provided for @refreshTasks.
  ///
  /// In ru, this message translates to:
  /// **'Обновить список задач'**
  String get refreshTasks;

  /// No description provided for @unscheduledTasks.
  ///
  /// In ru, this message translates to:
  /// **'Задачи без дня'**
  String get unscheduledTasks;

  /// No description provided for @hideUnscheduledTasks.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть задачи без дня'**
  String get hideUnscheduledTasks;

  /// No description provided for @dropToUnschedule.
  ///
  /// In ru, this message translates to:
  /// **'Перетащите, чтобы убрать дату'**
  String get dropToUnschedule;

  /// No description provided for @hideTasksWithoutTime.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть задачи без времени'**
  String get hideTasksWithoutTime;

  /// No description provided for @showTasksWithoutTime.
  ///
  /// In ru, this message translates to:
  /// **'Показать задачи без времени'**
  String get showTasksWithoutTime;

  /// No description provided for @verticalWeekDays.
  ///
  /// In ru, this message translates to:
  /// **'Дни по вертикали'**
  String get verticalWeekDays;

  /// No description provided for @horizontalWeekDays.
  ///
  /// In ru, this message translates to:
  /// **'Дни по горизонтали'**
  String get horizontalWeekDays;

  /// No description provided for @taskListView.
  ///
  /// In ru, this message translates to:
  /// **'Список'**
  String get taskListView;

  /// No description provided for @taskCalendarView.
  ///
  /// In ru, this message translates to:
  /// **'Календарь'**
  String get taskCalendarView;

  /// No description provided for @taskTimeBlock.
  ///
  /// In ru, this message translates to:
  /// **'Таймблок'**
  String get taskTimeBlock;

  /// No description provided for @taskDurationDragHint.
  ///
  /// In ru, this message translates to:
  /// **'Протяните по дням, чтобы создать задачу'**
  String get taskDurationDragHint;

  /// No description provided for @taskNoDuration.
  ///
  /// In ru, this message translates to:
  /// **'Длительных задач нет'**
  String get taskNoDuration;

  /// No description provided for @taskTypeAll.
  ///
  /// In ru, this message translates to:
  /// **'Все'**
  String get taskTypeAll;

  /// No description provided for @taskTypeOnce.
  ///
  /// In ru, this message translates to:
  /// **'Разовые'**
  String get taskTypeOnce;

  /// No description provided for @taskTypeFixed.
  ///
  /// In ru, this message translates to:
  /// **'Жёсткое время'**
  String get taskTypeFixed;

  /// No description provided for @taskTypeDuration.
  ///
  /// In ru, this message translates to:
  /// **'Длительные'**
  String get taskTypeDuration;

  /// No description provided for @taskTypeMulti.
  ///
  /// In ru, this message translates to:
  /// **'Многодневные'**
  String get taskTypeMulti;

  /// No description provided for @taskMoreOnDay.
  ///
  /// In ru, this message translates to:
  /// **'+{count} ещё'**
  String taskMoreOnDay(Object count);

  /// No description provided for @taskMinutesLabel.
  ///
  /// In ru, this message translates to:
  /// **'Длительность в минутах'**
  String get taskMinutesLabel;

  /// No description provided for @taskProgressLabel.
  ///
  /// In ru, this message translates to:
  /// **'Выполнено {done} из {total}'**
  String taskProgressLabel(Object done, Object total);

  /// No description provided for @taskPlanned.
  ///
  /// In ru, this message translates to:
  /// **'Запланировано {time}'**
  String taskPlanned(Object time);

  /// No description provided for @taskKanbanView.
  ///
  /// In ru, this message translates to:
  /// **'Канбан'**
  String get taskKanbanView;

  /// No description provided for @kanbanFilters.
  ///
  /// In ru, this message translates to:
  /// **'Фильтры канбана'**
  String get kanbanFilters;

  /// No description provided for @kanbanShowUndatedTasks.
  ///
  /// In ru, this message translates to:
  /// **'Показывать задачи без даты'**
  String get kanbanShowUndatedTasks;

  /// No description provided for @addTask.
  ///
  /// In ru, this message translates to:
  /// **'Создать задачу'**
  String get addTask;

  /// No description provided for @noTasks.
  ///
  /// In ru, this message translates to:
  /// **'Нет задач'**
  String get noTasks;

  /// No description provided for @dayView.
  ///
  /// In ru, this message translates to:
  /// **'День'**
  String get dayView;

  /// No description provided for @weekView.
  ///
  /// In ru, this message translates to:
  /// **'Неделя'**
  String get weekView;

  /// No description provided for @monthView.
  ///
  /// In ru, this message translates to:
  /// **'Месяц'**
  String get monthView;

  /// No description provided for @previousDay.
  ///
  /// In ru, this message translates to:
  /// **'Предыдущий день'**
  String get previousDay;

  /// No description provided for @nextDay.
  ///
  /// In ru, this message translates to:
  /// **'Следующий день'**
  String get nextDay;

  /// No description provided for @today.
  ///
  /// In ru, this message translates to:
  /// **'Сегодня'**
  String get today;

  /// No description provided for @hierarchy.
  ///
  /// In ru, this message translates to:
  /// **'Иерархия'**
  String get hierarchy;

  /// No description provided for @clearSelection.
  ///
  /// In ru, this message translates to:
  /// **'Снять выделение'**
  String get clearSelection;

  /// No description provided for @delete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get delete;

  /// No description provided for @markDone.
  ///
  /// In ru, this message translates to:
  /// **'Завершить'**
  String get markDone;

  /// No description provided for @taskDateRange.
  ///
  /// In ru, this message translates to:
  /// **'Период: {start} — {end}'**
  String taskDateRange(String start, String end);

  /// No description provided for @workspaceArea.
  ///
  /// In ru, this message translates to:
  /// **'Область {number} · {label}'**
  String workspaceArea(int number, String label);

  /// No description provided for @layoutEdit.
  ///
  /// In ru, this message translates to:
  /// **'Изменить'**
  String get layoutEdit;

  /// No description provided for @layoutDone.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get layoutDone;

  /// No description provided for @pulseWidgetLibrary.
  ///
  /// In ru, this message translates to:
  /// **'Библиотека виджетов'**
  String get pulseWidgetLibrary;

  /// No description provided for @pulseBoardLayouts.
  ///
  /// In ru, this message translates to:
  /// **'Макеты Pulse'**
  String get pulseBoardLayouts;

  /// No description provided for @pulseBoardOverview.
  ///
  /// In ru, this message translates to:
  /// **'Обзор'**
  String get pulseBoardOverview;

  /// No description provided for @pulseBoardDaily.
  ///
  /// In ru, this message translates to:
  /// **'Дела на день'**
  String get pulseBoardDaily;

  /// No description provided for @pulseBoardSaveCopy.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить макет как…'**
  String get pulseBoardSaveCopy;

  /// No description provided for @pulseBoardLayoutName.
  ///
  /// In ru, this message translates to:
  /// **'Название макета'**
  String get pulseBoardLayoutName;

  /// No description provided for @pulseBoardDuplicateName.
  ///
  /// In ru, this message translates to:
  /// **'Макет с таким названием уже есть'**
  String get pulseBoardDuplicateName;

  /// No description provided for @pulseBoardSaveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить макет Pulse'**
  String get pulseBoardSaveError;

  /// No description provided for @pulseBoardHelp.
  ///
  /// In ru, this message translates to:
  /// **'Тяните за заголовок, чтобы переместить виджет, за край — чтобы изменить размер.'**
  String get pulseBoardHelp;

  /// No description provided for @pulseBoardAlreadyAdded.
  ///
  /// In ru, this message translates to:
  /// **'Уже на доске'**
  String get pulseBoardAlreadyAdded;

  /// No description provided for @pulseBoardNoSpace.
  ///
  /// In ru, this message translates to:
  /// **'На доске нет места'**
  String get pulseBoardNoSpace;

  /// No description provided for @pulseBoardAddWidget.
  ///
  /// In ru, this message translates to:
  /// **'Добавить виджет'**
  String get pulseBoardAddWidget;

  /// No description provided for @pulseBoardRemoveWidget.
  ///
  /// In ru, this message translates to:
  /// **'Убрать виджет с доски'**
  String get pulseBoardRemoveWidget;

  /// No description provided for @pulseBoardSwap.
  ///
  /// In ru, this message translates to:
  /// **'Обмен местами'**
  String get pulseBoardSwap;

  /// No description provided for @pulseBoardBlocked.
  ///
  /// In ru, this message translates to:
  /// **'Пересечение запрещено'**
  String get pulseBoardBlocked;

  /// No description provided for @pulseMorning.
  ///
  /// In ru, this message translates to:
  /// **'Доброе утро!'**
  String get pulseMorning;

  /// No description provided for @pulseMorningWithName.
  ///
  /// In ru, this message translates to:
  /// **'Доброе утро, {name}!'**
  String pulseMorningWithName(String name);

  /// No description provided for @pulseGreeting.
  ///
  /// In ru, this message translates to:
  /// **'Добрый день!'**
  String get pulseGreeting;

  /// No description provided for @pulseGreetingWithName.
  ///
  /// In ru, this message translates to:
  /// **'Добрый день, {name}!'**
  String pulseGreetingWithName(String name);

  /// No description provided for @pulseEvening.
  ///
  /// In ru, this message translates to:
  /// **'Добрый вечер!'**
  String get pulseEvening;

  /// No description provided for @pulseEveningWithName.
  ///
  /// In ru, this message translates to:
  /// **'Добрый вечер, {name}!'**
  String pulseEveningWithName(String name);

  /// No description provided for @pulseNight.
  ///
  /// In ru, this message translates to:
  /// **'Доброй ночи!'**
  String get pulseNight;

  /// No description provided for @pulseNightWithName.
  ///
  /// In ru, this message translates to:
  /// **'Доброй ночи, {name}!'**
  String pulseNightWithName(String name);

  /// No description provided for @personalization.
  ///
  /// In ru, this message translates to:
  /// **'Персонализация'**
  String get personalization;

  /// No description provided for @welcomeSkip.
  ///
  /// In ru, this message translates to:
  /// **'Пропустить'**
  String get welcomeSkip;

  /// No description provided for @welcomeStart.
  ///
  /// In ru, this message translates to:
  /// **'Начать'**
  String get welcomeStart;

  /// No description provided for @welcomeName.
  ///
  /// In ru, this message translates to:
  /// **'Как к вам обращаться?'**
  String get welcomeName;

  /// No description provided for @welcomeNameHint.
  ///
  /// In ru, this message translates to:
  /// **'Имя или псевдоним'**
  String get welcomeNameHint;

  /// No description provided for @welcomeHelp.
  ///
  /// In ru, this message translates to:
  /// **'Всё можно изменить в настройках'**
  String get welcomeHelp;

  /// No description provided for @welcomeLayout.
  ///
  /// In ru, this message translates to:
  /// **'Макет Pulse'**
  String get welcomeLayout;

  /// No description provided for @welcomeCurrent.
  ///
  /// In ru, this message translates to:
  /// **'Текущий'**
  String get welcomeCurrent;

  /// No description provided for @welcomeReplace.
  ///
  /// In ru, this message translates to:
  /// **'Заменить текущий макет?'**
  String get welcomeReplace;

  /// No description provided for @welcomeReplaceHelp.
  ///
  /// In ru, this message translates to:
  /// **'Расположение виджетов изменится на всех размерах экрана. Сохранённые копии останутся доступны.'**
  String get welcomeReplaceHelp;

  /// No description provided for @welcomeReplaceAction.
  ///
  /// In ru, this message translates to:
  /// **'Заменить'**
  String get welcomeReplaceAction;

  /// No description provided for @welcomeSaveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить настройки. Попробуйте ещё раз.'**
  String get welcomeSaveError;

  /// No description provided for @pulseFocusNow.
  ///
  /// In ru, this message translates to:
  /// **'Фокус сейчас'**
  String get pulseFocusNow;

  /// No description provided for @pulseFocusEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Нет задачи в фокусе'**
  String get pulseFocusEmpty;

  /// No description provided for @pulseWeek.
  ///
  /// In ru, this message translates to:
  /// **'7 дней'**
  String get pulseWeek;

  /// No description provided for @pulseMonth.
  ///
  /// In ru, this message translates to:
  /// **'30 дней'**
  String get pulseMonth;

  /// No description provided for @pulseYear.
  ///
  /// In ru, this message translates to:
  /// **'Год'**
  String get pulseYear;

  /// No description provided for @pulseTasksDone.
  ///
  /// In ru, this message translates to:
  /// **'Выполнено задач'**
  String get pulseTasksDone;

  /// No description provided for @pulseAverageRate.
  ///
  /// In ru, this message translates to:
  /// **'Средний темп'**
  String get pulseAverageRate;

  /// No description provided for @pulsePerDay.
  ///
  /// In ru, this message translates to:
  /// **'{value} / день'**
  String pulsePerDay(String value);

  /// No description provided for @pulseMinutes.
  ///
  /// In ru, this message translates to:
  /// **'{minutes} мин'**
  String pulseMinutes(int minutes);

  /// No description provided for @workspaceEditHelp.
  ///
  /// In ru, this message translates to:
  /// **'Выберите содержимое в заголовке области. В меню ⋮ можно разделить область или закрыть её. Границы можно перетаскивать.'**
  String get workspaceEditHelp;

  /// No description provided for @workspacePaneSize.
  ///
  /// In ru, this message translates to:
  /// **'Размер областей'**
  String get workspacePaneSize;

  /// No description provided for @workspacePaneActions.
  ///
  /// In ru, this message translates to:
  /// **'Действия области'**
  String get workspacePaneActions;

  /// No description provided for @workspaceSplitHorizontal.
  ///
  /// In ru, this message translates to:
  /// **'Разделить горизонтально'**
  String get workspaceSplitHorizontal;

  /// No description provided for @workspaceSplitVertical.
  ///
  /// In ru, this message translates to:
  /// **'Разделить вертикально'**
  String get workspaceSplitVertical;

  /// No description provided for @workspaceRestoreLayout.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть раскладку'**
  String get workspaceRestoreLayout;

  /// No description provided for @workspaceMaximizePane.
  ///
  /// In ru, this message translates to:
  /// **'Развернуть область'**
  String get workspaceMaximizePane;

  /// No description provided for @workspaceClosePane.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть область'**
  String get workspaceClosePane;

  /// No description provided for @workspaceProjectTasks.
  ///
  /// In ru, this message translates to:
  /// **'Задачи по проектам'**
  String get workspaceProjectTasks;

  /// No description provided for @tasks.
  ///
  /// In ru, this message translates to:
  /// **'Задачи'**
  String get tasks;

  /// No description provided for @habits.
  ///
  /// In ru, this message translates to:
  /// **'Привычки'**
  String get habits;

  /// No description provided for @statistics.
  ///
  /// In ru, this message translates to:
  /// **'Статистика'**
  String get statistics;

  /// No description provided for @spheres.
  ///
  /// In ru, this message translates to:
  /// **'Сферы'**
  String get spheres;

  /// No description provided for @workspaceDayCalendar.
  ///
  /// In ru, this message translates to:
  /// **'Календарь на день'**
  String get workspaceDayCalendar;

  /// No description provided for @taskUpdateError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось обновить задачу'**
  String get taskUpdateError;

  /// No description provided for @workspaceSaveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить раскладку рабочего пространства'**
  String get workspaceSaveError;

  /// No description provided for @workspaceRestoreError.
  ///
  /// In ru, this message translates to:
  /// **'Сохранённая раскладка недоступна. Открыта стандартная раскладка.'**
  String get workspaceRestoreError;

  /// No description provided for @workspaceCloseError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось закрыть ресурсы области'**
  String get workspaceCloseError;

  /// No description provided for @apply.
  ///
  /// In ru, this message translates to:
  /// **'Применить'**
  String get apply;

  /// No description provided for @cancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get cancel;

  /// No description provided for @projectTaskDateRange.
  ///
  /// In ru, this message translates to:
  /// **'Период задач'**
  String get projectTaskDateRange;

  /// No description provided for @dateRangeStart.
  ///
  /// In ru, this message translates to:
  /// **'Начало периода'**
  String get dateRangeStart;

  /// No description provided for @dateRangeEnd.
  ///
  /// In ru, this message translates to:
  /// **'Конец периода'**
  String get dateRangeEnd;

  /// No description provided for @projectTasksLoadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить задачи проектов'**
  String get projectTasksLoadError;

  /// No description provided for @chooseProjects.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать проекты ({count})'**
  String chooseProjects(int count);

  /// No description provided for @allDates.
  ///
  /// In ru, this message translates to:
  /// **'Все даты'**
  String get allDates;

  /// No description provided for @clearDateRange.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить период'**
  String get clearDateRange;

  /// No description provided for @selectProjectsPrompt.
  ///
  /// In ru, this message translates to:
  /// **'Выберите проекты для отображения'**
  String get selectProjectsPrompt;

  /// No description provided for @panelProjects.
  ///
  /// In ru, this message translates to:
  /// **'Проекты в панели'**
  String get panelProjects;

  /// No description provided for @searchProjects.
  ///
  /// In ru, this message translates to:
  /// **'Поиск проектов'**
  String get searchProjects;

  /// No description provided for @allProjects.
  ///
  /// In ru, this message translates to:
  /// **'Все проекты'**
  String get allProjects;

  /// No description provided for @includeNewProjects.
  ///
  /// In ru, this message translates to:
  /// **'Включая новые проекты'**
  String get includeNewProjects;

  /// No description provided for @noProjects.
  ///
  /// In ru, this message translates to:
  /// **'Проектов пока нет'**
  String get noProjects;

  /// No description provided for @hierarchyLoadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить иерархию'**
  String get hierarchyLoadError;

  /// No description provided for @taskParentError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось изменить родителя задачи'**
  String get taskParentError;

  /// No description provided for @calendarLoadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить календарь'**
  String get calendarLoadError;

  /// No description provided for @incompleteTasks.
  ///
  /// In ru, this message translates to:
  /// **'Невыполненные'**
  String get incompleteTasks;

  /// No description provided for @all.
  ///
  /// In ru, this message translates to:
  /// **'Все'**
  String get all;

  /// No description provided for @completedTasks.
  ///
  /// In ru, this message translates to:
  /// **'Выполненные'**
  String get completedTasks;

  /// No description provided for @noTasksOnSelectedDay.
  ///
  /// In ru, this message translates to:
  /// **'На выбранный день задач нет'**
  String get noTasksOnSelectedDay;

  /// No description provided for @unscheduled.
  ///
  /// In ru, this message translates to:
  /// **'Без расписания'**
  String get unscheduled;

  /// No description provided for @tasksForDay.
  ///
  /// In ru, this message translates to:
  /// **'Задачи на день'**
  String get tasksForDay;

  /// No description provided for @reopenTask.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть в работу'**
  String get reopenTask;

  /// No description provided for @noUnscheduledTasks.
  ///
  /// In ru, this message translates to:
  /// **'Нет задач без дня'**
  String get noUnscheduledTasks;

  /// No description provided for @previousWeek.
  ///
  /// In ru, this message translates to:
  /// **'Предыдущая неделя'**
  String get previousWeek;

  /// No description provided for @nextWeek.
  ///
  /// In ru, this message translates to:
  /// **'Следующая неделя'**
  String get nextWeek;

  /// No description provided for @thisWeek.
  ///
  /// In ru, this message translates to:
  /// **'Эта неделя'**
  String get thisWeek;

  /// No description provided for @zoomIn.
  ///
  /// In ru, this message translates to:
  /// **'Увеличить масштаб'**
  String get zoomIn;

  /// No description provided for @zoomOut.
  ///
  /// In ru, this message translates to:
  /// **'Уменьшить масштаб'**
  String get zoomOut;

  /// No description provided for @hideUnscheduledPanel.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть панель задач без дня'**
  String get hideUnscheduledPanel;

  /// No description provided for @showUnscheduledTasks.
  ///
  /// In ru, this message translates to:
  /// **'Показать задачи без дня'**
  String get showUnscheduledTasks;

  /// No description provided for @habitsLoadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить привычки'**
  String get habitsLoadError;

  /// No description provided for @noHabitsToday.
  ///
  /// In ru, this message translates to:
  /// **'На сегодня привычек нет'**
  String get noHabitsToday;

  /// No description provided for @editHabits.
  ///
  /// In ru, this message translates to:
  /// **'Редактировать привычки'**
  String get editHabits;

  /// No description provided for @habitMap.
  ///
  /// In ru, this message translates to:
  /// **'Карта выполненных дней'**
  String get habitMap;

  /// No description provided for @noHabits.
  ///
  /// In ru, this message translates to:
  /// **'Привычек пока нет'**
  String get noHabits;

  /// No description provided for @habitMapHelp.
  ///
  /// In ru, this message translates to:
  /// **'Тап по дню — отметить или снять выполнение'**
  String get habitMapHelp;

  /// No description provided for @closeHabitMap.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть карту привычек'**
  String get closeHabitMap;

  /// No description provided for @habitCompletedDays.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} день} few{{count} дня} many{{count} дней} other{{count} дня}}'**
  String habitCompletedDays(int count);

  /// No description provided for @habitTodayDate.
  ///
  /// In ru, this message translates to:
  /// **'Сегодня, {date}'**
  String habitTodayDate(String date);

  /// No description provided for @habitEveryDay.
  ///
  /// In ru, this message translates to:
  /// **'Каждый день'**
  String get habitEveryDay;

  /// No description provided for @habitWeekdays.
  ///
  /// In ru, this message translates to:
  /// **'По будням'**
  String get habitWeekdays;

  /// No description provided for @habitWeekends.
  ///
  /// In ru, this message translates to:
  /// **'По выходным'**
  String get habitWeekends;

  /// No description provided for @habitUnlimited.
  ///
  /// In ru, this message translates to:
  /// **'Без ограничения'**
  String get habitUnlimited;

  /// No description provided for @habitWeeks.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} неделя} few{{count} недели} many{{count} недель} other{{count} недели}}'**
  String habitWeeks(int count);

  /// No description provided for @habitMorning.
  ///
  /// In ru, this message translates to:
  /// **'Утро'**
  String get habitMorning;

  /// No description provided for @habitAfternoon.
  ///
  /// In ru, this message translates to:
  /// **'День'**
  String get habitAfternoon;

  /// No description provided for @habitEvening.
  ///
  /// In ru, this message translates to:
  /// **'Вечер'**
  String get habitEvening;

  /// No description provided for @habitAnytime.
  ///
  /// In ru, this message translates to:
  /// **'В любое время'**
  String get habitAnytime;

  /// No description provided for @habitExactTime.
  ///
  /// In ru, this message translates to:
  /// **'Точное время'**
  String get habitExactTime;

  /// No description provided for @habitSkip.
  ///
  /// In ru, this message translates to:
  /// **'Пропустить'**
  String get habitSkip;

  /// No description provided for @habitUndoSkip.
  ///
  /// In ru, this message translates to:
  /// **'Отменить пропуск'**
  String get habitUndoSkip;

  /// No description provided for @habitDone.
  ///
  /// In ru, this message translates to:
  /// **'Отметить выполнение'**
  String get habitDone;

  /// No description provided for @habitUndoDone.
  ///
  /// In ru, this message translates to:
  /// **'Снять отметку'**
  String get habitUndoDone;

  /// No description provided for @newHabit.
  ///
  /// In ru, this message translates to:
  /// **'Новая привычка'**
  String get newHabit;

  /// No description provided for @editHabit.
  ///
  /// In ru, this message translates to:
  /// **'Редактировать привычку'**
  String get editHabit;

  /// No description provided for @deleteHabit.
  ///
  /// In ru, this message translates to:
  /// **'Удалить привычку'**
  String get deleteHabit;

  /// No description provided for @habitTitle.
  ///
  /// In ru, this message translates to:
  /// **'Название привычки'**
  String get habitTitle;

  /// No description provided for @habitWhen.
  ///
  /// In ru, this message translates to:
  /// **'Когда'**
  String get habitWhen;

  /// No description provided for @habitCustomDays.
  ///
  /// In ru, this message translates to:
  /// **'Выбор дней'**
  String get habitCustomDays;

  /// No description provided for @habitDaysOfWeek.
  ///
  /// In ru, this message translates to:
  /// **'Дни недели'**
  String get habitDaysOfWeek;

  /// No description provided for @habitDaySchedule.
  ///
  /// In ru, this message translates to:
  /// **'Расписание по дням'**
  String get habitDaySchedule;

  /// No description provided for @habitDuration.
  ///
  /// In ru, this message translates to:
  /// **'Длительность'**
  String get habitDuration;

  /// No description provided for @habitReminder.
  ///
  /// In ru, this message translates to:
  /// **'Напоминание'**
  String get habitReminder;

  /// No description provided for @habitIcon.
  ///
  /// In ru, this message translates to:
  /// **'Иконка'**
  String get habitIcon;

  /// No description provided for @habitColor.
  ///
  /// In ru, this message translates to:
  /// **'Цвет'**
  String get habitColor;

  /// No description provided for @habitIconCheck.
  ///
  /// In ru, this message translates to:
  /// **'Галочка'**
  String get habitIconCheck;

  /// No description provided for @habitIconWorkout.
  ///
  /// In ru, this message translates to:
  /// **'Тренировка'**
  String get habitIconWorkout;

  /// No description provided for @habitIconRun.
  ///
  /// In ru, this message translates to:
  /// **'Бег'**
  String get habitIconRun;

  /// No description provided for @habitIconMedicine.
  ///
  /// In ru, this message translates to:
  /// **'Лекарство'**
  String get habitIconMedicine;

  /// No description provided for @habitIconFood.
  ///
  /// In ru, this message translates to:
  /// **'Питание'**
  String get habitIconFood;

  /// No description provided for @habitIconReading.
  ///
  /// In ru, this message translates to:
  /// **'Чтение'**
  String get habitIconReading;

  /// No description provided for @habitIconMeditation.
  ///
  /// In ru, this message translates to:
  /// **'Медитация'**
  String get habitIconMeditation;

  /// No description provided for @habitIconPlant.
  ///
  /// In ru, this message translates to:
  /// **'Растение'**
  String get habitIconPlant;

  /// No description provided for @habitIconSleep.
  ///
  /// In ru, this message translates to:
  /// **'Сон'**
  String get habitIconSleep;

  /// No description provided for @habitIconWater.
  ///
  /// In ru, this message translates to:
  /// **'Вода'**
  String get habitIconWater;

  /// No description provided for @habitIconMood.
  ///
  /// In ru, this message translates to:
  /// **'Настроение'**
  String get habitIconMood;

  /// No description provided for @habitIconStudy.
  ///
  /// In ru, this message translates to:
  /// **'Учёба'**
  String get habitIconStudy;

  /// No description provided for @habitIconComputer.
  ///
  /// In ru, this message translates to:
  /// **'Компьютер'**
  String get habitIconComputer;

  /// No description provided for @habitIconDrink.
  ///
  /// In ru, this message translates to:
  /// **'Напиток'**
  String get habitIconDrink;

  /// No description provided for @habitIconFinance.
  ///
  /// In ru, this message translates to:
  /// **'Финансы'**
  String get habitIconFinance;

  /// No description provided for @habitColorOrange.
  ///
  /// In ru, this message translates to:
  /// **'Оранжевый'**
  String get habitColorOrange;

  /// No description provided for @habitColorLavender.
  ///
  /// In ru, this message translates to:
  /// **'Сиреневый'**
  String get habitColorLavender;

  /// No description provided for @habitColorLightBlue.
  ///
  /// In ru, this message translates to:
  /// **'Голубой'**
  String get habitColorLightBlue;

  /// No description provided for @habitColorGreen.
  ///
  /// In ru, this message translates to:
  /// **'Зелёный'**
  String get habitColorGreen;

  /// No description provided for @habitColorPink.
  ///
  /// In ru, this message translates to:
  /// **'Розовый'**
  String get habitColorPink;

  /// No description provided for @habitColorYellow.
  ///
  /// In ru, this message translates to:
  /// **'Жёлтый'**
  String get habitColorYellow;

  /// No description provided for @habitColorCoral.
  ///
  /// In ru, this message translates to:
  /// **'Коралловый'**
  String get habitColorCoral;

  /// No description provided for @habitColorTurquoise.
  ///
  /// In ru, this message translates to:
  /// **'Бирюзовый'**
  String get habitColorTurquoise;

  /// No description provided for @statsNow.
  ///
  /// In ru, this message translates to:
  /// **'Сейчас'**
  String get statsNow;

  /// No description provided for @noTasksToday.
  ///
  /// In ru, this message translates to:
  /// **'На сегодня задач нет'**
  String get noTasksToday;

  /// No description provided for @statsWeeklyCompleted.
  ///
  /// In ru, this message translates to:
  /// **'Выполнено за 7 дней'**
  String get statsWeeklyCompleted;

  /// No description provided for @statsDailyAverage.
  ///
  /// In ru, this message translates to:
  /// **'В среднем {average}/день'**
  String statsDailyAverage(num average);

  /// No description provided for @newSphere.
  ///
  /// In ru, this message translates to:
  /// **'Новая сфера'**
  String get newSphere;

  /// No description provided for @sphereCreated.
  ///
  /// In ru, this message translates to:
  /// **'{date} · создана'**
  String sphereCreated(String date);

  /// No description provided for @sphereActions.
  ///
  /// In ru, this message translates to:
  /// **'Действия сферы'**
  String get sphereActions;

  /// No description provided for @deleteSphereTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить сферу «{name}»?'**
  String deleteSphereTitle(String name);

  /// No description provided for @deleteSphereDescription.
  ///
  /// In ru, this message translates to:
  /// **'Цели будут отвязаны от сферы. Цели, проекты, задачи и канвасы сохранятся.'**
  String get deleteSphereDescription;

  /// No description provided for @deleteSphereError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось удалить сферу.'**
  String get deleteSphereError;

  /// No description provided for @deleteSphere.
  ///
  /// In ru, this message translates to:
  /// **'Удалить сферу'**
  String get deleteSphere;

  /// No description provided for @noSpheres.
  ///
  /// In ru, this message translates to:
  /// **'Нет сфер жизни'**
  String get noSpheres;

  /// No description provided for @createFirstSphere.
  ///
  /// In ru, this message translates to:
  /// **'Создайте первую сферу'**
  String get createFirstSphere;

  /// No description provided for @createSphere.
  ///
  /// In ru, this message translates to:
  /// **'Создать сферу'**
  String get createSphere;

  /// No description provided for @sphereNameHint.
  ///
  /// In ru, this message translates to:
  /// **'Название (например: Работа, Семья, Здоровье)'**
  String get sphereNameHint;

  /// No description provided for @create.
  ///
  /// In ru, this message translates to:
  /// **'Создать'**
  String get create;

  /// No description provided for @sphereNodeCount.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, =0{пусто} one{{count} узел} few{{count} узла} many{{count} узлов} other{{count} узла}}'**
  String sphereNodeCount(int count);

  /// No description provided for @graphSphere.
  ///
  /// In ru, this message translates to:
  /// **'Сфера'**
  String get graphSphere;

  /// No description provided for @graphGoal.
  ///
  /// In ru, this message translates to:
  /// **'Цель'**
  String get graphGoal;

  /// No description provided for @graphProject.
  ///
  /// In ru, this message translates to:
  /// **'Проект'**
  String get graphProject;

  /// No description provided for @graphTask.
  ///
  /// In ru, this message translates to:
  /// **'Задача'**
  String get graphTask;

  /// No description provided for @graphNote.
  ///
  /// In ru, this message translates to:
  /// **'Заметка'**
  String get graphNote;

  /// No description provided for @graphCard.
  ///
  /// In ru, this message translates to:
  /// **'Карточка'**
  String get graphCard;

  /// No description provided for @graphGroup.
  ///
  /// In ru, this message translates to:
  /// **'Группа'**
  String get graphGroup;

  /// No description provided for @canvasCardCount.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} карточка} few{{count} карточки} many{{count} карточек} other{{count} карточки}}'**
  String canvasCardCount(int count);

  /// No description provided for @addCard.
  ///
  /// In ru, this message translates to:
  /// **'Добавить карточку'**
  String get addCard;

  /// No description provided for @searchByName.
  ///
  /// In ru, this message translates to:
  /// **'Поиск по названию'**
  String get searchByName;

  /// No description provided for @noAvailableCards.
  ///
  /// In ru, this message translates to:
  /// **'Нет доступных карточек'**
  String get noAvailableCards;

  /// No description provided for @close.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get close;

  /// No description provided for @canvases.
  ///
  /// In ru, this message translates to:
  /// **'Канвасы'**
  String get canvases;

  /// No description provided for @allCanvases.
  ///
  /// In ru, this message translates to:
  /// **'Все канвасы'**
  String get allCanvases;

  /// No description provided for @canvasFromStructure.
  ///
  /// In ru, this message translates to:
  /// **'Из структуры'**
  String get canvasFromStructure;

  /// No description provided for @freeCanvases.
  ///
  /// In ru, this message translates to:
  /// **'Свободные'**
  String get freeCanvases;

  /// No description provided for @recentCanvasesFirst.
  ///
  /// In ru, this message translates to:
  /// **'Сначала недавние'**
  String get recentCanvasesFirst;

  /// No description provided for @sortCanvasesByName.
  ///
  /// In ru, this message translates to:
  /// **'По названию'**
  String get sortCanvasesByName;

  /// No description provided for @retryCanvases.
  ///
  /// In ru, this message translates to:
  /// **'Повторить загрузку канвасов'**
  String get retryCanvases;

  /// No description provided for @noCanvases.
  ///
  /// In ru, this message translates to:
  /// **'Пока нет канвасов'**
  String get noCanvases;

  /// No description provided for @noMatchingCanvases.
  ///
  /// In ru, this message translates to:
  /// **'Канвасы не найдены'**
  String get noMatchingCanvases;

  /// No description provided for @noCanvasesHelp.
  ///
  /// In ru, this message translates to:
  /// **'Начните с пустой доски или выберите структуру.'**
  String get noCanvasesHelp;

  /// No description provided for @noMatchingCanvasesHelp.
  ///
  /// In ru, this message translates to:
  /// **'Измените запрос или фильтр.'**
  String get noMatchingCanvasesHelp;

  /// No description provided for @canvasActions.
  ///
  /// In ru, this message translates to:
  /// **'Действия канваса'**
  String get canvasActions;

  /// No description provided for @openCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Открыть канвас'**
  String get openCanvas;

  /// No description provided for @deleteCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Удалить канвас'**
  String get deleteCanvas;

  /// No description provided for @newCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Новый канвас'**
  String get newCanvas;

  /// No description provided for @currentCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Текущий канвас'**
  String get currentCanvas;

  /// No description provided for @deleteCanvasTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить канвас «{name}»?'**
  String deleteCanvasTitle(String name);

  /// No description provided for @deleteCanvasDescription.
  ///
  /// In ru, this message translates to:
  /// **'Будет удалена доска с её раскладкой и стикерами. Задачи, проекты, цели, сферы и файлы Markdown сохранятся.'**
  String get deleteCanvasDescription;

  /// No description provided for @deleteCanvasError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось удалить канвас.'**
  String get deleteCanvasError;

  /// No description provided for @openCanvasError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть канвас. {details}'**
  String openCanvasError(String details);

  /// No description provided for @searchCanvases.
  ///
  /// In ru, this message translates to:
  /// **'Поиск канвасов'**
  String get searchCanvases;

  /// No description provided for @canvasFilterTooltip.
  ///
  /// In ru, this message translates to:
  /// **'Фильтр: {label}'**
  String canvasFilterTooltip(String label);

  /// No description provided for @canvasSortTooltip.
  ///
  /// In ru, this message translates to:
  /// **'Сортировка: {label}'**
  String canvasSortTooltip(String label);

  /// No description provided for @relatedCanvasesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Канвасы · {name}'**
  String relatedCanvasesTitle(String name);

  /// No description provided for @appearsInTasks.
  ///
  /// In ru, this message translates to:
  /// **'Появится в задачах'**
  String get appearsInTasks;

  /// No description provided for @appearsInProjects.
  ///
  /// In ru, this message translates to:
  /// **'Появится в проектах'**
  String get appearsInProjects;

  /// No description provided for @addFromList.
  ///
  /// In ru, this message translates to:
  /// **'Добавить из списка'**
  String get addFromList;

  /// No description provided for @existingCanvasKinds.
  ///
  /// In ru, this message translates to:
  /// **'Сфера, цель, проект или задача'**
  String get existingCanvasKinds;

  /// No description provided for @addGraphNote.
  ///
  /// In ru, this message translates to:
  /// **'Добавить заметку'**
  String get addGraphNote;

  /// No description provided for @stickerOrMarkdown.
  ///
  /// In ru, this message translates to:
  /// **'Стикер или Markdown'**
  String get stickerOrMarkdown;

  /// No description provided for @createFrame.
  ///
  /// In ru, this message translates to:
  /// **'Создать рамку'**
  String get createFrame;

  /// No description provided for @addToCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Добавить на канвас'**
  String get addToCanvas;

  /// No description provided for @createProject.
  ///
  /// In ru, this message translates to:
  /// **'Создать проект'**
  String get createProject;

  /// No description provided for @canvasStructureLoadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить структуру.'**
  String get canvasStructureLoadError;

  /// No description provided for @canvasChooseStart.
  ///
  /// In ru, this message translates to:
  /// **'Выберите, с чего начать'**
  String get canvasChooseStart;

  /// No description provided for @name.
  ///
  /// In ru, this message translates to:
  /// **'Название'**
  String get name;

  /// No description provided for @canvasNameExample.
  ///
  /// In ru, this message translates to:
  /// **'Например, Идеи на месяц'**
  String get canvasNameExample;

  /// No description provided for @createCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Создать канвас'**
  String get createCanvas;

  /// No description provided for @blankCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Пустой канвас'**
  String get blankCanvas;

  /// No description provided for @blankCanvasHelp.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте карточки вручную'**
  String get blankCanvasHelp;

  /// No description provided for @canvasImportHelp.
  ///
  /// In ru, this message translates to:
  /// **'Выберите ветки для импорта'**
  String get canvasImportHelp;

  /// No description provided for @source.
  ///
  /// In ru, this message translates to:
  /// **'Источник'**
  String get source;

  /// No description provided for @canvasEmptySourceHelp.
  ///
  /// In ru, this message translates to:
  /// **'Создайте сферу, цель или проект, чтобы импортировать структуру.'**
  String get canvasEmptySourceHelp;

  /// No description provided for @canvasSourceKinds.
  ///
  /// In ru, this message translates to:
  /// **'Сфера, цель или проект'**
  String get canvasSourceKinds;

  /// No description provided for @canvasItemsToAdd.
  ///
  /// In ru, this message translates to:
  /// **'Что добавить'**
  String get canvasItemsToAdd;

  /// No description provided for @expand.
  ///
  /// In ru, this message translates to:
  /// **'Развернуть'**
  String get expand;

  /// No description provided for @collapse.
  ///
  /// In ru, this message translates to:
  /// **'Свернуть'**
  String get collapse;

  /// No description provided for @preview.
  ///
  /// In ru, this message translates to:
  /// **'Предпросмотр'**
  String get preview;

  /// No description provided for @createCanvasError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось создать канвас. {details}'**
  String createCanvasError(String details);

  /// No description provided for @canvasWillAdd.
  ///
  /// In ru, this message translates to:
  /// **'Будет добавлено: {cards}'**
  String canvasWillAdd(String cards);

  /// No description provided for @switchCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Переключить канвас'**
  String get switchCanvas;

  /// No description provided for @graphTaskOpen.
  ///
  /// In ru, this message translates to:
  /// **'Открыто'**
  String get graphTaskOpen;

  /// No description provided for @graphTaskNotStarted.
  ///
  /// In ru, this message translates to:
  /// **'Не начато'**
  String get graphTaskNotStarted;

  /// No description provided for @graphTaskDone.
  ///
  /// In ru, this message translates to:
  /// **'Выполнено'**
  String get graphTaskDone;

  /// No description provided for @canvasNotes.
  ///
  /// In ru, this message translates to:
  /// **'Заметки канваса'**
  String get canvasNotes;

  /// No description provided for @searchCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Поиск по канвасу'**
  String get searchCanvas;

  /// No description provided for @searchNotes.
  ///
  /// In ru, this message translates to:
  /// **'Поиск заметок'**
  String get searchNotes;

  /// No description provided for @titleOrText.
  ///
  /// In ru, this message translates to:
  /// **'Название или текст'**
  String get titleOrText;

  /// No description provided for @nothingFound.
  ///
  /// In ru, this message translates to:
  /// **'Ничего не найдено'**
  String get nothingFound;

  /// No description provided for @canvasFilters.
  ///
  /// In ru, this message translates to:
  /// **'Фильтры канваса'**
  String get canvasFilters;

  /// No description provided for @addCanvasImage.
  ///
  /// In ru, this message translates to:
  /// **'Добавить фото'**
  String get addCanvasImage;

  /// No description provided for @addCanvasSpreadsheet.
  ///
  /// In ru, this message translates to:
  /// **'Добавить таблицу'**
  String get addCanvasSpreadsheet;

  /// No description provided for @invalidCanvasData.
  ///
  /// In ru, this message translates to:
  /// **'Недопустимые данные'**
  String get invalidCanvasData;

  /// No description provided for @unsupportedCanvasCard.
  ///
  /// In ru, this message translates to:
  /// **'Неподдерживаемая карточка'**
  String get unsupportedCanvasCard;

  /// No description provided for @otherCanvasFiles.
  ///
  /// In ru, this message translates to:
  /// **'Другие файлы'**
  String get otherCanvasFiles;

  /// No description provided for @dropFilesOnCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Отпустите файлы, чтобы добавить их на канвас'**
  String get dropFilesOnCanvas;

  /// No description provided for @filesFromLibrary.
  ///
  /// In ru, this message translates to:
  /// **'Файлы из Library'**
  String get filesFromLibrary;

  /// No description provided for @canvasFiles.
  ///
  /// In ru, this message translates to:
  /// **'Файлы канвасов'**
  String get canvasFiles;

  /// No description provided for @canvasImages.
  ///
  /// In ru, this message translates to:
  /// **'Фото'**
  String get canvasImages;

  /// No description provided for @canvasSpreadsheets.
  ///
  /// In ru, this message translates to:
  /// **'Таблицы'**
  String get canvasSpreadsheets;

  /// No description provided for @allFiles.
  ///
  /// In ru, this message translates to:
  /// **'Все файлы'**
  String get allFiles;

  /// No description provided for @searchFiles.
  ///
  /// In ru, this message translates to:
  /// **'Найти файл'**
  String get searchFiles;

  /// No description provided for @noCanvasFiles.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте фото или Excel на канвас — копии появятся здесь.'**
  String get noCanvasFiles;

  /// No description provided for @noFilesFound.
  ///
  /// In ru, this message translates to:
  /// **'Файлы не найдены'**
  String get noFilesFound;

  /// No description provided for @openCanvasFile.
  ///
  /// In ru, this message translates to:
  /// **'Открыть файл'**
  String get openCanvasFile;

  /// No description provided for @attachmentPreviewError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось показать файл. Проверьте, что он доступен и не повреждён.'**
  String get attachmentPreviewError;

  /// No description provided for @emptySpreadsheet.
  ///
  /// In ru, this message translates to:
  /// **'В книге нет листов'**
  String get emptySpreadsheet;

  /// No description provided for @cardTypes.
  ///
  /// In ru, this message translates to:
  /// **'Типы карточек'**
  String get cardTypes;

  /// No description provided for @taskStatuses.
  ///
  /// In ru, this message translates to:
  /// **'Статусы задач'**
  String get taskStatuses;

  /// No description provided for @taskTags.
  ///
  /// In ru, this message translates to:
  /// **'Теги задач'**
  String get taskTags;

  /// No description provided for @reset.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить'**
  String get reset;

  /// No description provided for @displaySettings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки отображения'**
  String get displaySettings;

  /// No description provided for @canvasFocusZoomPercent.
  ///
  /// In ru, this message translates to:
  /// **'Приближение к ноде · {percent}%'**
  String canvasFocusZoomPercent(int percent);

  /// No description provided for @canvasFocusZoomHelp.
  ///
  /// In ru, this message translates to:
  /// **'При поиске и создании. Большие карточки вписываются в экран.'**
  String get canvasFocusZoomHelp;

  /// No description provided for @saveCanvasDisplaySettings.
  ///
  /// In ru, this message translates to:
  /// **'Сохранять настройки в .canvas'**
  String get saveCanvasDisplaySettings;

  /// No description provided for @saveCanvasDisplaySettingsHelp.
  ///
  /// In ru, this message translates to:
  /// **'Восстанавливать вид, фильтры, положение камеры и масштаб при открытии и синхронизировать вместе с файлом. При отключении настройки удаляются из файла, текущий вид остаётся.'**
  String get saveCanvasDisplaySettingsHelp;

  /// No description provided for @straightConnections.
  ///
  /// In ru, this message translates to:
  /// **'Прямые связи'**
  String get straightConnections;

  /// No description provided for @grid.
  ///
  /// In ru, this message translates to:
  /// **'Сетка'**
  String get grid;

  /// No description provided for @animations.
  ///
  /// In ru, this message translates to:
  /// **'Анимации'**
  String get animations;

  /// No description provided for @cardLabels.
  ///
  /// In ru, this message translates to:
  /// **'Подписи карточек'**
  String get cardLabels;

  /// No description provided for @cardDetails.
  ///
  /// In ru, this message translates to:
  /// **'Подробности карточек'**
  String get cardDetails;

  /// No description provided for @canvasPassiveCards.
  ///
  /// In ru, this message translates to:
  /// **'Оптимизация · пассивные карточки'**
  String get canvasPassiveCards;

  /// No description provided for @canvasExperimentalEngine.
  ///
  /// In ru, this message translates to:
  /// **'Движок 2 · экспериментальный'**
  String get canvasExperimentalEngine;

  /// No description provided for @canvasExperimentalEngineHelp.
  ///
  /// In ru, this message translates to:
  /// **'Рисует карточки вместе, включая выделенные. При отключении вернётся прежний режим карточек.'**
  String get canvasExperimentalEngineHelp;

  /// No description provided for @canvasPassiveCardsHelp.
  ///
  /// In ru, this message translates to:
  /// **'Упрощённое оформление невыделенных карточек для больших досок. При выделении возвращается обычный вид. Текст и детали сохраняются.'**
  String get canvasPassiveCardsHelp;

  /// No description provided for @projectTaskProgress.
  ///
  /// In ru, this message translates to:
  /// **'Прогресс задач в проектах'**
  String get projectTaskProgress;

  /// No description provided for @goalTaskProgress.
  ///
  /// In ru, this message translates to:
  /// **'Прогресс задач в целях'**
  String get goalTaskProgress;

  /// No description provided for @centerTaskWhenEditing.
  ///
  /// In ru, this message translates to:
  /// **'Центрировать задачу при редактировании'**
  String get centerTaskWhenEditing;

  /// No description provided for @resetSavedSizes.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить сохранённые размеры'**
  String get resetSavedSizes;

  /// No description provided for @nodeSizePercent.
  ///
  /// In ru, this message translates to:
  /// **'Размер узлов · {percent}%'**
  String nodeSizePercent(int percent);

  /// No description provided for @closeEditor.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть редактор'**
  String get closeEditor;

  /// No description provided for @saving.
  ///
  /// In ru, this message translates to:
  /// **'Сохранение'**
  String get saving;

  /// No description provided for @graphArrangeError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось разложить граф.'**
  String get graphArrangeError;

  /// No description provided for @graphResetSizesError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сбросить размеры узлов.'**
  String get graphResetSizesError;

  /// No description provided for @reloadCanvasTitle.
  ///
  /// In ru, this message translates to:
  /// **'Перечитать Canvas?'**
  String get reloadCanvasTitle;

  /// No description provided for @reloadCanvasBody.
  ///
  /// In ru, this message translates to:
  /// **'При конфликте правки Pulse останутся в отдельной копии, а граф загрузится из основного файла.'**
  String get reloadCanvasBody;

  /// No description provided for @reload.
  ///
  /// In ru, this message translates to:
  /// **'Перечитать'**
  String get reload;

  /// No description provided for @graphExitSaveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить граф. Повторите выход.'**
  String get graphExitSaveError;

  /// No description provided for @canvasDeletedDuringSync.
  ///
  /// In ru, this message translates to:
  /// **'Канвас удалён при синхронизации.'**
  String get canvasDeletedDuringSync;

  /// No description provided for @canvasClipboardRestart.
  ///
  /// In ru, this message translates to:
  /// **'Чтобы вставлять файлы, перезапустите Pulse из свежей сборки Windows.'**
  String get canvasClipboardRestart;

  /// No description provided for @goBack.
  ///
  /// In ru, this message translates to:
  /// **'Вернуться'**
  String get goBack;

  /// No description provided for @back.
  ///
  /// In ru, this message translates to:
  /// **'Назад'**
  String get back;

  /// No description provided for @arrangeBranches.
  ///
  /// In ru, this message translates to:
  /// **'Разложить по веткам'**
  String get arrangeBranches;

  /// No description provided for @resetNodeSizes.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить размеры узлов'**
  String get resetNodeSizes;

  /// No description provided for @exportCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Экспорт канваса'**
  String get exportCanvas;

  /// No description provided for @fitCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Вписать канвас'**
  String get fitCanvas;

  /// No description provided for @handTool.
  ///
  /// In ru, this message translates to:
  /// **'Рука'**
  String get handTool;

  /// No description provided for @boxSelection.
  ///
  /// In ru, this message translates to:
  /// **'Выделение рамкой'**
  String get boxSelection;

  /// No description provided for @blankSticker.
  ///
  /// In ru, this message translates to:
  /// **'Пустой стикер'**
  String get blankSticker;

  /// No description provided for @moveSubtask.
  ///
  /// In ru, this message translates to:
  /// **'Перенести подзадачу'**
  String get moveSubtask;

  /// No description provided for @makeSubtask.
  ///
  /// In ru, this message translates to:
  /// **'Сделать подзадачей'**
  String get makeSubtask;

  /// No description provided for @makeNextTask.
  ///
  /// In ru, this message translates to:
  /// **'Сделать следующей задачей'**
  String get makeNextTask;

  /// No description provided for @addToBoard.
  ///
  /// In ru, this message translates to:
  /// **'Добавить на доску'**
  String get addToBoard;

  /// No description provided for @addExistingObject.
  ///
  /// In ru, this message translates to:
  /// **'Добавить существующий объект'**
  String get addExistingObject;

  /// No description provided for @addExistingTask.
  ///
  /// In ru, this message translates to:
  /// **'Добавить существующую задачу'**
  String get addExistingTask;

  /// No description provided for @cardActions.
  ///
  /// In ru, this message translates to:
  /// **'Действия с карточкой'**
  String get cardActions;

  /// No description provided for @groupIntoFrame.
  ///
  /// In ru, this message translates to:
  /// **'Объединить в рамку'**
  String get groupIntoFrame;

  /// No description provided for @detach.
  ///
  /// In ru, this message translates to:
  /// **'Отсоединить…'**
  String get detach;

  /// No description provided for @removeFromCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Убрать с канваса'**
  String get removeFromCanvas;

  /// No description provided for @deleteObject.
  ///
  /// In ru, this message translates to:
  /// **'Удалить объект'**
  String get deleteObject;

  /// No description provided for @renameFrame.
  ///
  /// In ru, this message translates to:
  /// **'Переименовать рамку'**
  String get renameFrame;

  /// No description provided for @deleteFrame.
  ///
  /// In ru, this message translates to:
  /// **'Удалить рамку'**
  String get deleteFrame;

  /// No description provided for @linkCard.
  ///
  /// In ru, this message translates to:
  /// **'Связать с карточкой'**
  String get linkCard;

  /// No description provided for @centerCard.
  ///
  /// In ru, this message translates to:
  /// **'Показать в центре'**
  String get centerCard;

  /// No description provided for @buildCanvasBranch.
  ///
  /// In ru, this message translates to:
  /// **'Достроить дерево'**
  String get buildCanvasBranch;

  /// No description provided for @canvasConnectionType.
  ///
  /// In ru, this message translates to:
  /// **'Тип связи'**
  String get canvasConnectionType;

  /// No description provided for @canvasHierarchyLink.
  ///
  /// In ru, this message translates to:
  /// **'Обычная · иерархия'**
  String get canvasHierarchyLink;

  /// No description provided for @canvasSequenceLink.
  ///
  /// In ru, this message translates to:
  /// **'Пунктирная · последовательность'**
  String get canvasSequenceLink;

  /// No description provided for @canvasExtendBoth.
  ///
  /// In ru, this message translates to:
  /// **'Обычные и пунктирные'**
  String get canvasExtendBoth;

  /// No description provided for @canvasExtendHierarchyOnly.
  ///
  /// In ru, this message translates to:
  /// **'Только обычные'**
  String get canvasExtendHierarchyOnly;

  /// No description provided for @canvasExtendSequenceOnly.
  ///
  /// In ru, this message translates to:
  /// **'Только пунктирные'**
  String get canvasExtendSequenceOnly;

  /// No description provided for @canvasBranchUpToDate.
  ///
  /// In ru, this message translates to:
  /// **'В этой ветке нет новых карточек или связей'**
  String get canvasBranchUpToDate;

  /// No description provided for @expandBranch.
  ///
  /// In ru, this message translates to:
  /// **'Развернуть ветку'**
  String get expandBranch;

  /// No description provided for @collapseBranch.
  ///
  /// In ru, this message translates to:
  /// **'Свернуть ветку'**
  String get collapseBranch;

  /// No description provided for @copyName.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать название'**
  String get copyName;

  /// No description provided for @addTaskToBoard.
  ///
  /// In ru, this message translates to:
  /// **'Добавить задачу на доску'**
  String get addTaskToBoard;

  /// No description provided for @chooseLinkToRemove.
  ///
  /// In ru, this message translates to:
  /// **'Какую связь убрать?'**
  String get chooseLinkToRemove;

  /// No description provided for @sequence.
  ///
  /// In ru, this message translates to:
  /// **'Последовательность'**
  String get sequence;

  /// No description provided for @noNotesInFolder.
  ///
  /// In ru, this message translates to:
  /// **'В выбранной папке Notes нет заметок.'**
  String get noNotesInFolder;

  /// No description provided for @noObsidianNotes.
  ///
  /// In ru, this message translates to:
  /// **'В подключённом Obsidian нет заметок.'**
  String get noObsidianNotes;

  /// No description provided for @markdownLibrary.
  ///
  /// In ru, this message translates to:
  /// **'Markdown-хранилище'**
  String get markdownLibrary;

  /// No description provided for @noNotesFound.
  ///
  /// In ru, this message translates to:
  /// **'Заметки не найдены'**
  String get noNotesFound;

  /// No description provided for @emptySphere.
  ///
  /// In ru, this message translates to:
  /// **'Сфера пуста'**
  String get emptySphere;

  /// No description provided for @restoringGraph.
  ///
  /// In ru, this message translates to:
  /// **'Восстанавливаем граф…'**
  String get restoringGraph;

  /// No description provided for @graphSaveFailed.
  ///
  /// In ru, this message translates to:
  /// **'ошибка сохранения'**
  String get graphSaveFailed;

  /// No description provided for @graphDraft.
  ///
  /// In ru, this message translates to:
  /// **'черновик'**
  String get graphDraft;

  /// No description provided for @graphSaving.
  ///
  /// In ru, this message translates to:
  /// **'сохраняем…'**
  String get graphSaving;

  /// No description provided for @graphSaved.
  ///
  /// In ru, this message translates to:
  /// **'сохранено'**
  String get graphSaved;

  /// No description provided for @taskRemovalQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Что сделать с задачей?'**
  String get taskRemovalQuestion;

  /// No description provided for @taskRemovalHelp.
  ///
  /// In ru, this message translates to:
  /// **'«Убрать с графа» удалит карточку с доски и сохранит задачу в приложении.'**
  String get taskRemovalHelp;

  /// No description provided for @graphObjectsDeleteHelp.
  ///
  /// In ru, this message translates to:
  /// **'Выбранные сущности будут удалены из приложения. Что сделать с дочерними объектами? Стикеры удаляются только с доски, файлы .md сохраняются.'**
  String get graphObjectsDeleteHelp;

  /// No description provided for @stickersDeleteHelp.
  ///
  /// In ru, this message translates to:
  /// **'Стикеры будут удалены с доски. Связанные файлы .md сохраняются.'**
  String get stickersDeleteHelp;

  /// No description provided for @removeFromGraph.
  ///
  /// In ru, this message translates to:
  /// **'Убрать с графа'**
  String get removeFromGraph;

  /// No description provided for @deleteSubtree.
  ///
  /// In ru, this message translates to:
  /// **'Удалить всё поддерево'**
  String get deleteSubtree;

  /// No description provided for @keepChildren.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить детей (скрыть)'**
  String get keepChildren;

  /// No description provided for @removeFromBoard.
  ///
  /// In ru, this message translates to:
  /// **'Удалить с доски'**
  String get removeFromBoard;

  /// No description provided for @canvasLoaded.
  ///
  /// In ru, this message translates to:
  /// **'Canvas загружен: {path}'**
  String canvasLoaded(String path);

  /// No description provided for @canvasExported.
  ///
  /// In ru, this message translates to:
  /// **'Canvas сохранён: {path}'**
  String canvasExported(String path);

  /// No description provided for @canvasSavedAs.
  ///
  /// In ru, this message translates to:
  /// **'Канвас сохранён: {path}'**
  String canvasSavedAs(String path);

  /// No description provided for @canvasExportError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось экспортировать Canvas: {details}'**
  String canvasExportError(String details);

  /// No description provided for @exportBoardError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось экспортировать канвас: {details}'**
  String exportBoardError(String details);

  /// No description provided for @canvasSelected.
  ///
  /// In ru, this message translates to:
  /// **'Выбрано {cards}'**
  String canvasSelected(String cards);

  /// No description provided for @deleteSelected.
  ///
  /// In ru, this message translates to:
  /// **'Удалить выбранные ({count})'**
  String deleteSelected(int count);

  /// No description provided for @linkTasksQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Как связать «{task}» с задачей «{source}»?'**
  String linkTasksQuestion(String task, String source);

  /// No description provided for @linkError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось создать связь: {details}'**
  String linkError(String details);

  /// No description provided for @removeLinkError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось убрать связь: {details}'**
  String removeLinkError(String details);

  /// No description provided for @editPlacementError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось изменить размещение: {details}'**
  String editPlacementError(String details);

  /// No description provided for @graphNoteCreated.
  ///
  /// In ru, this message translates to:
  /// **'Заметка создана: {path}'**
  String graphNoteCreated(String path);

  /// No description provided for @graphNoteSaved.
  ///
  /// In ru, this message translates to:
  /// **'Заметка сохранена: {path}'**
  String graphNoteSaved(String path);

  /// No description provided for @graphNoteCopySaved.
  ///
  /// In ru, this message translates to:
  /// **'Копия заметки сохранена: {path}'**
  String graphNoteCopySaved(String path);

  /// No description provided for @graphDeletionError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось завершить удаление: {details}'**
  String graphDeletionError(String details);

  /// No description provided for @deleteObjectsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить объекты ({count})?'**
  String deleteObjectsTitle(int count);

  /// No description provided for @canvasCardCountWithHint.
  ///
  /// In ru, this message translates to:
  /// **'{cards} · ПКМ — действия'**
  String canvasCardCountWithHint(String cards);

  /// No description provided for @graphNoteAdded.
  ///
  /// In ru, this message translates to:
  /// **'Заметка «{title}» добавлена на граф!'**
  String graphNoteAdded(String title);

  /// No description provided for @graphNoteAddError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось добавить заметку: {details}'**
  String graphNoteAddError(String details);

  /// No description provided for @graphCountHint.
  ///
  /// In ru, this message translates to:
  /// **'{nodes} · тап — изменить, «+» — добавить'**
  String graphCountHint(String nodes);

  /// No description provided for @closeCardMenu.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть меню карточки'**
  String get closeCardMenu;

  /// No description provided for @editCard.
  ///
  /// In ru, this message translates to:
  /// **'Редактировать карточку'**
  String get editCard;

  /// No description provided for @duplicateSticker.
  ///
  /// In ru, this message translates to:
  /// **'Дублировать как стикер'**
  String get duplicateSticker;

  /// No description provided for @moreActions.
  ///
  /// In ru, this message translates to:
  /// **'Другие действия'**
  String get moreActions;

  /// No description provided for @noSphere.
  ///
  /// In ru, this message translates to:
  /// **'Без сферы'**
  String get noSphere;

  /// No description provided for @noGoals.
  ///
  /// In ru, this message translates to:
  /// **'Нет целей'**
  String get noGoals;

  /// No description provided for @goals.
  ///
  /// In ru, this message translates to:
  /// **'Цели'**
  String get goals;

  /// No description provided for @allGoals.
  ///
  /// In ru, this message translates to:
  /// **'Все цели'**
  String get allGoals;

  /// No description provided for @goalChains.
  ///
  /// In ru, this message translates to:
  /// **'Цепочки'**
  String get goalChains;

  /// No description provided for @noGoalChains.
  ///
  /// In ru, this message translates to:
  /// **'Соедините цели пунктирными связями на канвасе, чтобы увидеть цепочку здесь.'**
  String get noGoalChains;

  /// No description provided for @sharedGoal.
  ///
  /// In ru, this message translates to:
  /// **'Общая цель'**
  String get sharedGoal;

  /// No description provided for @showSharedGoalChains.
  ///
  /// In ru, this message translates to:
  /// **'Показать все цепочки этой цели'**
  String get showSharedGoalChains;

  /// No description provided for @goalChainsReload.
  ///
  /// In ru, this message translates to:
  /// **'Обновить список канвасов'**
  String get goalChainsReload;

  /// No description provided for @renameGoalChain.
  ///
  /// In ru, this message translates to:
  /// **'Переименовать цепочку'**
  String get renameGoalChain;

  /// No description provided for @goalChainName.
  ///
  /// In ru, this message translates to:
  /// **'Название цепочки'**
  String get goalChainName;

  /// No description provided for @automaticGoalChainName.
  ///
  /// In ru, this message translates to:
  /// **'Автоматически'**
  String get automaticGoalChainName;

  /// No description provided for @goalChainRenameError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось изменить название цепочки'**
  String get goalChainRenameError;

  /// No description provided for @goalChainSource.
  ///
  /// In ru, this message translates to:
  /// **'Канвас «{title}» ↗'**
  String goalChainSource(String title);

  /// No description provided for @goalChainStage.
  ///
  /// In ru, this message translates to:
  /// **'Этап {step} из {total}'**
  String goalChainStage(int step, int total);

  /// No description provided for @goalChainCompleted.
  ///
  /// In ru, this message translates to:
  /// **'{completed} из {total} целей'**
  String goalChainCompleted(int completed, int total);

  /// No description provided for @goalChainAfter.
  ///
  /// In ru, this message translates to:
  /// **'После: {goals}'**
  String goalChainAfter(String goals);

  /// No description provided for @goalChainCanvasCount.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} канвас} few{{count} канваса} many{{count} канвасов} other{{count} канваса}}'**
  String goalChainCanvasCount(int count);

  /// No description provided for @annualFocus.
  ///
  /// In ru, this message translates to:
  /// **'Цели года'**
  String get annualFocus;

  /// No description provided for @annualFocusSummary.
  ///
  /// In ru, this message translates to:
  /// **'{year} · {count, plural, one{{count} главный приоритет} few{{count} главных приоритета} many{{count} главных приоритетов} other{{count} главного приоритета}}'**
  String annualFocusSummary(int year, int count);

  /// No description provided for @annualFocusSelectYear.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать год'**
  String get annualFocusSelectYear;

  /// No description provided for @annualFocusChooseGoals.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать цели'**
  String get annualFocusChooseGoals;

  /// No description provided for @annualFocusPriorities.
  ///
  /// In ru, this message translates to:
  /// **'В фокусе года'**
  String get annualFocusPriorities;

  /// No description provided for @annualFocusAvailableGoals.
  ///
  /// In ru, this message translates to:
  /// **'Доступные цели'**
  String get annualFocusAvailableGoals;

  /// No description provided for @annualFocusSelectionHint.
  ///
  /// In ru, this message translates to:
  /// **'Выберите до {limit} целей, которым хотите уделить главное внимание в этом году.'**
  String annualFocusSelectionHint(int limit);

  /// No description provided for @annualFocusAllSelected.
  ///
  /// In ru, this message translates to:
  /// **'Все цели уже в фокусе года'**
  String get annualFocusAllSelected;

  /// No description provided for @annualFocusSearchGoals.
  ///
  /// In ru, this message translates to:
  /// **'Поиск по цели или сфере'**
  String get annualFocusSearchGoals;

  /// No description provided for @annualFocusSelectionCount.
  ///
  /// In ru, this message translates to:
  /// **'Выбрано {count} из {limit}'**
  String annualFocusSelectionCount(int count, int limit);

  /// No description provided for @annualFocusMoveUp.
  ///
  /// In ru, this message translates to:
  /// **'Переместить выше: {name}'**
  String annualFocusMoveUp(String name);

  /// No description provided for @annualFocusRemoveGoal.
  ///
  /// In ru, this message translates to:
  /// **'Убрать из фокуса: {name}'**
  String annualFocusRemoveGoal(String name);

  /// No description provided for @annualFocusSaveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить цели года. Попробуйте ещё раз.'**
  String get annualFocusSaveError;

  /// No description provided for @chooseNoteSource.
  ///
  /// In ru, this message translates to:
  /// **'Выберите способ создания заметки на графе:'**
  String get chooseNoteSource;

  /// No description provided for @fromObsidian.
  ///
  /// In ru, this message translates to:
  /// **'Из Obsidian'**
  String get fromObsidian;

  /// No description provided for @fromMarkdownLibrary.
  ///
  /// In ru, this message translates to:
  /// **'Из Markdown-хранилища'**
  String get fromMarkdownLibrary;

  /// No description provided for @createMarkdown.
  ///
  /// In ru, this message translates to:
  /// **'Создать .md'**
  String get createMarkdown;

  /// No description provided for @edit.
  ///
  /// In ru, this message translates to:
  /// **'Редактировать'**
  String get edit;

  /// No description provided for @convertToMd.
  ///
  /// In ru, this message translates to:
  /// **'Преобразовать в .md'**
  String get convertToMd;

  /// No description provided for @saveMdCopyToFolder.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить копию .md в папку…'**
  String get saveMdCopyToFolder;

  /// No description provided for @loadExternalVersion.
  ///
  /// In ru, this message translates to:
  /// **'Загрузить внешнюю версию'**
  String get loadExternalVersion;

  /// No description provided for @saveMdCopy.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить копию .md'**
  String get saveMdCopy;

  /// No description provided for @convertToMarkdown.
  ///
  /// In ru, this message translates to:
  /// **'Преобразовать в Markdown'**
  String get convertToMarkdown;

  /// No description provided for @newMarkdownNote.
  ///
  /// In ru, this message translates to:
  /// **'Новая Markdown-заметка'**
  String get newMarkdownNote;

  /// No description provided for @fileName.
  ///
  /// In ru, this message translates to:
  /// **'Название файла'**
  String get fileName;

  /// No description provided for @noteText.
  ///
  /// In ru, this message translates to:
  /// **'Текст заметки'**
  String get noteText;

  /// No description provided for @saveCopy.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить копию'**
  String get saveCopy;

  /// No description provided for @convert.
  ///
  /// In ru, this message translates to:
  /// **'Преобразовать'**
  String get convert;

  /// No description provided for @noteSaveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить заметку. {details}'**
  String noteSaveError(String details);

  /// No description provided for @graphAddChild.
  ///
  /// In ru, this message translates to:
  /// **'Добавить элемент'**
  String get graphAddChild;

  /// No description provided for @graphNodeActions.
  ///
  /// In ru, this message translates to:
  /// **'Действия с узлом'**
  String get graphNodeActions;

  /// No description provided for @graphActionUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Действие больше недоступно'**
  String get graphActionUnavailable;

  /// No description provided for @graphActionUnavailableHelp.
  ///
  /// In ru, this message translates to:
  /// **'Модуль был отключён. Закройте форму и выберите доступное действие.'**
  String get graphActionUnavailableHelp;

  /// No description provided for @graphDeleteNodeTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить узел?'**
  String get graphDeleteNodeTitle;

  /// No description provided for @graphDeleteNodeHelp.
  ///
  /// In ru, this message translates to:
  /// **'Узел «{value}» будет удалён. Что сделать с дочерними элементами?'**
  String graphDeleteNodeHelp(String value);

  /// No description provided for @graphDeleteNodeError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось удалить узел. Повторите попытку.'**
  String get graphDeleteNodeError;

  /// No description provided for @graphLegacyDeleteTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить ноду?'**
  String get graphLegacyDeleteTitle;

  /// No description provided for @graphLegacyDeleteHelp.
  ///
  /// In ru, this message translates to:
  /// **'Нода \"{value}\" будет удалена. Выберите, что сделать с дочерними элементами.'**
  String graphLegacyDeleteHelp(String value);

  /// No description provided for @graphKeepInvisible.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить детей (станут невидимыми)'**
  String get graphKeepInvisible;

  /// No description provided for @graphActionError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось выполнить действие. Повторите попытку.'**
  String get graphActionError;

  /// No description provided for @graphNameRequired.
  ///
  /// In ru, this message translates to:
  /// **'Введите название.'**
  String get graphNameRequired;

  /// No description provided for @graphInvalidColor.
  ///
  /// In ru, this message translates to:
  /// **'Введите цвет в формате HEX, например #4A90D9.'**
  String get graphInvalidColor;

  /// No description provided for @graphCreateNodeError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось создать узел. Повторите попытку.'**
  String get graphCreateNodeError;

  /// No description provided for @graphHexColor.
  ///
  /// In ru, this message translates to:
  /// **'Цвет HEX'**
  String get graphHexColor;

  /// No description provided for @graphNamedColor.
  ///
  /// In ru, this message translates to:
  /// **'Цвет {value}'**
  String graphNamedColor(String value);

  /// No description provided for @graphDisconnectNode.
  ///
  /// In ru, this message translates to:
  /// **'Отсоединить узел'**
  String get graphDisconnectNode;

  /// No description provided for @graphDragLink.
  ///
  /// In ru, this message translates to:
  /// **'Протянуть связь'**
  String get graphDragLink;

  /// No description provided for @graphAddOrLink.
  ///
  /// In ru, this message translates to:
  /// **'Добавить элемент или протянуть связь'**
  String get graphAddOrLink;

  /// No description provided for @graphSubtask.
  ///
  /// In ru, this message translates to:
  /// **'Подзадача'**
  String get graphSubtask;

  /// No description provided for @editSphere.
  ///
  /// In ru, this message translates to:
  /// **'Редактировать сферу'**
  String get editSphere;

  /// No description provided for @editGoal.
  ///
  /// In ru, this message translates to:
  /// **'Редактировать цель'**
  String get editGoal;

  /// No description provided for @editProject.
  ///
  /// In ru, this message translates to:
  /// **'Редактировать проект'**
  String get editProject;

  /// No description provided for @editSubtask.
  ///
  /// In ru, this message translates to:
  /// **'Редактировать подзадачу'**
  String get editSubtask;

  /// No description provided for @addGoal.
  ///
  /// In ru, this message translates to:
  /// **'Добавить цель'**
  String get addGoal;

  /// No description provided for @createGoal.
  ///
  /// In ru, this message translates to:
  /// **'Создать цель'**
  String get createGoal;

  /// No description provided for @addProject.
  ///
  /// In ru, this message translates to:
  /// **'Добавить проект'**
  String get addProject;

  /// No description provided for @addGraphTask.
  ///
  /// In ru, this message translates to:
  /// **'Добавить задачу'**
  String get addGraphTask;

  /// No description provided for @addSubtask.
  ///
  /// In ru, this message translates to:
  /// **'Добавить Подзадачу'**
  String get addSubtask;

  /// No description provided for @newGraphTaskOption.
  ///
  /// In ru, this message translates to:
  /// **'Новую задачу'**
  String get newGraphTaskOption;

  /// No description provided for @newSubtaskOption.
  ///
  /// In ru, this message translates to:
  /// **'Новую подзадачу'**
  String get newSubtaskOption;

  /// No description provided for @existingTaskOption.
  ///
  /// In ru, this message translates to:
  /// **'Существующую задачу'**
  String get existingTaskOption;

  /// No description provided for @newProjectOption.
  ///
  /// In ru, this message translates to:
  /// **'Новый проект'**
  String get newProjectOption;

  /// No description provided for @newChildProjectOption.
  ///
  /// In ru, this message translates to:
  /// **'Новый подпроект'**
  String get newChildProjectOption;

  /// No description provided for @newGoalOption.
  ///
  /// In ru, this message translates to:
  /// **'Новую цель'**
  String get newGoalOption;

  /// No description provided for @graphNotePlaceholder.
  ///
  /// In ru, this message translates to:
  /// **'Заметка…'**
  String get graphNotePlaceholder;

  /// No description provided for @graphSelectedCount.
  ///
  /// In ru, this message translates to:
  /// **'Выбрано: {count}'**
  String graphSelectedCount(int count);

  /// No description provided for @graphPan.
  ///
  /// In ru, this message translates to:
  /// **'Перемещение холста'**
  String get graphPan;

  /// No description provided for @graphBoxSelectionHint.
  ///
  /// In ru, this message translates to:
  /// **'Выделение рамкой (Ctrl + перетаскивание)'**
  String get graphBoxSelectionHint;

  /// No description provided for @graphFit.
  ///
  /// In ru, this message translates to:
  /// **'Fit graph'**
  String get graphFit;

  /// No description provided for @graphNoteNameRequired.
  ///
  /// In ru, this message translates to:
  /// **'Укажите название.'**
  String get graphNoteNameRequired;

  /// No description provided for @addTime.
  ///
  /// In ru, this message translates to:
  /// **'Добавить время'**
  String get addTime;

  /// No description provided for @pickDate.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать дату'**
  String get pickDate;

  /// No description provided for @pickNamedDate.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать дату · {label}'**
  String pickNamedDate(String label);

  /// No description provided for @clearNamedDate.
  ///
  /// In ru, this message translates to:
  /// **'Очистить дату · {label}'**
  String clearNamedDate(String label);

  /// No description provided for @invalidTaskSchedule.
  ///
  /// In ru, this message translates to:
  /// **'Окончание должно быть не раньше начала.'**
  String get invalidTaskSchedule;

  /// No description provided for @priority.
  ///
  /// In ru, this message translates to:
  /// **'Приоритет'**
  String get priority;

  /// No description provided for @priorityLow.
  ///
  /// In ru, this message translates to:
  /// **'Низкий'**
  String get priorityLow;

  /// No description provided for @priorityNormal.
  ///
  /// In ru, this message translates to:
  /// **'Обычный'**
  String get priorityNormal;

  /// No description provided for @priorityHigh.
  ///
  /// In ru, this message translates to:
  /// **'Высокий'**
  String get priorityHigh;

  /// No description provided for @planning.
  ///
  /// In ru, this message translates to:
  /// **'Планирование'**
  String get planning;

  /// No description provided for @projectLoadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить проекты.'**
  String get projectLoadError;

  /// No description provided for @loadingProjects.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка проектов'**
  String get loadingProjects;

  /// No description provided for @unavailableProject.
  ///
  /// In ru, this message translates to:
  /// **'Недоступный проект'**
  String get unavailableProject;

  /// No description provided for @graphTaskStatusError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось изменить статус задачи.'**
  String get graphTaskStatusError;

  /// No description provided for @graphMarkTaskDone.
  ///
  /// In ru, this message translates to:
  /// **'Отметить выполненной'**
  String get graphMarkTaskDone;

  /// No description provided for @graphDurationHours.
  ///
  /// In ru, this message translates to:
  /// **'{count} ч'**
  String graphDurationHours(int count);

  /// No description provided for @graphDurationMinutes.
  ///
  /// In ru, this message translates to:
  /// **'{count} мин'**
  String graphDurationMinutes(int count);

  /// No description provided for @taskStartEnd.
  ///
  /// In ru, this message translates to:
  /// **'Начало — конец:'**
  String get taskStartEnd;

  /// No description provided for @graphTaskDeadline.
  ///
  /// In ru, this message translates to:
  /// **'Срок выполнения:'**
  String get graphTaskDeadline;

  /// No description provided for @projectState.
  ///
  /// In ru, this message translates to:
  /// **'Состояние'**
  String get projectState;

  /// No description provided for @projectActive.
  ///
  /// In ru, this message translates to:
  /// **'Активный'**
  String get projectActive;

  /// No description provided for @projectArchived.
  ///
  /// In ru, this message translates to:
  /// **'В архиве'**
  String get projectArchived;

  /// No description provided for @dueBefore.
  ///
  /// In ru, this message translates to:
  /// **'До {date}'**
  String dueBefore(String date);

  /// No description provided for @noteNameConflict.
  ///
  /// In ru, this message translates to:
  /// **'В этой папке уже есть заметка с таким названием.'**
  String get noteNameConflict;

  /// No description provided for @graphTaskProgress.
  ///
  /// In ru, this message translates to:
  /// **'Выполнено задач: {completed} из {total}'**
  String graphTaskProgress(int completed, int total);

  /// No description provided for @graphTaskCount.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} задача} few{{count} задачи} many{{count} задач} other{{count} задачи}}'**
  String graphTaskCount(int count);

  /// No description provided for @activeProjects.
  ///
  /// In ru, this message translates to:
  /// **'Активные'**
  String get activeProjects;

  /// No description provided for @completedProjects.
  ///
  /// In ru, this message translates to:
  /// **'Завершённые'**
  String get completedProjects;

  /// No description provided for @archivedProjects.
  ///
  /// In ru, this message translates to:
  /// **'Архив'**
  String get archivedProjects;

  /// No description provided for @projectTasksReadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить задачи проектов.'**
  String get projectTasksReadError;

  /// No description provided for @noProjectsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Здесь будут ваши проекты'**
  String get noProjectsTitle;

  /// No description provided for @noProjectsInCategory.
  ///
  /// In ru, this message translates to:
  /// **'В этой категории пока нет проектов'**
  String get noProjectsInCategory;

  /// No description provided for @firstProjectHelp.
  ///
  /// In ru, this message translates to:
  /// **'Создайте первый проект и соберите в нём задачи.'**
  String get firstProjectHelp;

  /// No description provided for @projectCategoryHelp.
  ///
  /// In ru, this message translates to:
  /// **'Выберите другую категорию или создайте новый проект.'**
  String get projectCategoryHelp;

  /// No description provided for @projectChangeError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить изменения. Повторите попытку.'**
  String get projectChangeError;

  /// No description provided for @projectTaskListError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить задачи проекта.'**
  String get projectTaskListError;

  /// No description provided for @projectCompleted.
  ///
  /// In ru, this message translates to:
  /// **'Завершён'**
  String get projectCompleted;

  /// No description provided for @projectActions.
  ///
  /// In ru, this message translates to:
  /// **'Действия с проектом'**
  String get projectActions;

  /// No description provided for @restoreProject.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть из архива'**
  String get restoreProject;

  /// No description provided for @archiveProject.
  ///
  /// In ru, this message translates to:
  /// **'В архив'**
  String get archiveProject;

  /// No description provided for @addProjectDescription.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте описание проекта'**
  String get addProjectDescription;

  /// No description provided for @noProjectDeadline.
  ///
  /// In ru, this message translates to:
  /// **'Без срока'**
  String get noProjectDeadline;

  /// No description provided for @projectTaskCount.
  ///
  /// In ru, this message translates to:
  /// **'{done} / {total, plural, one{{total} задача} few{{total} задачи} many{{total} задач} other{{total} задачи}}'**
  String projectTaskCount(int done, int total);

  /// No description provided for @colorHue.
  ///
  /// In ru, this message translates to:
  /// **'Оттенок'**
  String get colorHue;

  /// No description provided for @invalidHex.
  ///
  /// In ru, this message translates to:
  /// **'Неверный HEX'**
  String get invalidHex;

  /// No description provided for @projectTemplateBlank.
  ///
  /// In ru, this message translates to:
  /// **'Пустой'**
  String get projectTemplateBlank;

  /// No description provided for @projectTemplateStudy.
  ///
  /// In ru, this message translates to:
  /// **'Учёба'**
  String get projectTemplateStudy;

  /// No description provided for @projectTemplateResearch.
  ///
  /// In ru, this message translates to:
  /// **'Исследование'**
  String get projectTemplateResearch;

  /// No description provided for @projectTemplateDevelopment.
  ///
  /// In ru, this message translates to:
  /// **'Разработка'**
  String get projectTemplateDevelopment;

  /// No description provided for @projectTemplateClinical.
  ///
  /// In ru, this message translates to:
  /// **'Клиника'**
  String get projectTemplateClinical;

  /// No description provided for @projectTemplateStudyText.
  ///
  /// In ru, this message translates to:
  /// **'Цель обучения\n\nТемы и материалы\n\nПлан занятий'**
  String get projectTemplateStudyText;

  /// No description provided for @projectTemplateResearchText.
  ///
  /// In ru, this message translates to:
  /// **'Исследовательский вопрос\n\nМетод\n\nРезультаты'**
  String get projectTemplateResearchText;

  /// No description provided for @projectTemplateDevelopmentText.
  ///
  /// In ru, this message translates to:
  /// **'Цель\n\nТребования\n\nПлан реализации'**
  String get projectTemplateDevelopmentText;

  /// No description provided for @projectTemplateClinicalText.
  ///
  /// In ru, this message translates to:
  /// **'Цель\n\nНаблюдения\n\nПлан и следующие шаги'**
  String get projectTemplateClinicalText;

  /// No description provided for @projectSaveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить проект. Повторите попытку.'**
  String get projectSaveError;

  /// No description provided for @projectName.
  ///
  /// In ru, this message translates to:
  /// **'Название проекта'**
  String get projectName;

  /// No description provided for @nameRequired.
  ///
  /// In ru, this message translates to:
  /// **'Введите название'**
  String get nameRequired;

  /// No description provided for @projectDeadline.
  ///
  /// In ru, this message translates to:
  /// **'Срок'**
  String get projectDeadline;

  /// No description provided for @projectDeadlineUnset.
  ///
  /// In ru, this message translates to:
  /// **'Не задан'**
  String get projectDeadlineUnset;

  /// No description provided for @clearProjectDeadline.
  ///
  /// In ru, this message translates to:
  /// **'Убрать срок'**
  String get clearProjectDeadline;

  /// No description provided for @projectDescriptionTemplate.
  ///
  /// In ru, this message translates to:
  /// **'Шаблон описания'**
  String get projectDescriptionTemplate;

  /// No description provided for @savingInProgress.
  ///
  /// In ru, this message translates to:
  /// **'Сохранение…'**
  String get savingInProgress;

  /// No description provided for @saveChanges.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить изменения'**
  String get saveChanges;

  /// No description provided for @resourceNotes.
  ///
  /// In ru, this message translates to:
  /// **'Ресурсы и заметки'**
  String get resourceNotes;

  /// No description provided for @librarySearchHint.
  ///
  /// In ru, this message translates to:
  /// **'Поиск ресурсов'**
  String get librarySearchHint;

  /// No description provided for @noteEnterFullScreen.
  ///
  /// In ru, this message translates to:
  /// **'На весь экран'**
  String get noteEnterFullScreen;

  /// No description provided for @noteExitFullScreen.
  ///
  /// In ru, this message translates to:
  /// **'Выйти из полноэкранного режима'**
  String get noteExitFullScreen;

  /// No description provided for @resourceResizePanel.
  ///
  /// In ru, this message translates to:
  /// **'Потяните, чтобы изменить ширину панели ресурса. Двойной щелчок — сброс'**
  String get resourceResizePanel;

  /// No description provided for @refreshNotes.
  ///
  /// In ru, this message translates to:
  /// **'Обновить заметки'**
  String get refreshNotes;

  /// No description provided for @vaultRefreshError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось обновить хранилище.'**
  String get vaultRefreshError;

  /// No description provided for @graphStickersAllSpheres.
  ///
  /// In ru, this message translates to:
  /// **'Стикеры графа (все сферы)'**
  String get graphStickersAllSpheres;

  /// No description provided for @noGraphStickers.
  ///
  /// In ru, this message translates to:
  /// **'Нет локальных стикеров на графах.'**
  String get noGraphStickers;

  /// No description provided for @vaultIntegrationDisabled.
  ///
  /// In ru, this message translates to:
  /// **'Интеграция с хранилищем отключена.'**
  String get vaultIntegrationDisabled;

  /// No description provided for @chooseObsidianVaultHelp.
  ///
  /// In ru, this message translates to:
  /// **'Укажите путь к Obsidian Vault в настройках Obsidian.'**
  String get chooseObsidianVaultHelp;

  /// No description provided for @noMarkdownInObsidian.
  ///
  /// In ru, this message translates to:
  /// **'В Obsidian Vault не найдено .md файлов.'**
  String get noMarkdownInObsidian;

  /// No description provided for @emptyVault.
  ///
  /// In ru, this message translates to:
  /// **'Хранилище пусто'**
  String get emptyVault;

  /// No description provided for @obsidianVault.
  ///
  /// In ru, this message translates to:
  /// **'Obsidian Vault'**
  String get obsidianVault;

  /// No description provided for @showObsidianVaultPanel.
  ///
  /// In ru, this message translates to:
  /// **'Показывать Obsidian Vault'**
  String get showObsidianVaultPanel;

  /// No description provided for @showObsidianVaultPanelHelp.
  ///
  /// In ru, this message translates to:
  /// **'Отдельная категория в Library. Заметки загружаются при её открытии и не входят в All.'**
  String get showObsidianVaultPanelHelp;

  /// No description provided for @libraryPanelsSaveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить видимость панели.'**
  String get libraryPanelsSaveError;

  /// No description provided for @obsidianReadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось прочитать хранилище Obsidian: {details}'**
  String obsidianReadError(String details);

  /// No description provided for @noteOpenError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть заметку: {details}'**
  String noteOpenError(String details);

  /// No description provided for @deleteNoteQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Удалить заметку?'**
  String get deleteNoteQuestion;

  /// No description provided for @deleteNoteDescription.
  ///
  /// In ru, this message translates to:
  /// **'Файл «{name}» будет удалён с диска. Карточки на графах сохранятся, но файл станет недоступен.'**
  String deleteNoteDescription(String name);

  /// No description provided for @deleteFile.
  ///
  /// In ru, this message translates to:
  /// **'Удалить файл'**
  String get deleteFile;

  /// No description provided for @noteDeleteError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось удалить заметку: {details}'**
  String noteDeleteError(String details);

  /// No description provided for @noteCreateError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось создать заметку: {details}'**
  String noteCreateError(String details);

  /// No description provided for @graphMarkdownNotes.
  ///
  /// In ru, this message translates to:
  /// **'Markdown-заметки графа'**
  String get graphMarkdownNotes;

  /// No description provided for @searchNotesHint.
  ///
  /// In ru, this message translates to:
  /// **'Поиск в заметках…'**
  String get searchNotesHint;

  /// No description provided for @clearSearch.
  ///
  /// In ru, this message translates to:
  /// **'Очистить поиск'**
  String get clearSearch;

  /// No description provided for @chooseNotesFolderHelp.
  ///
  /// In ru, this message translates to:
  /// **'Выберите папку Notes в настройках графа'**
  String get chooseNotesFolderHelp;

  /// No description provided for @notesFolderNotSelected.
  ///
  /// In ru, this message translates to:
  /// **'Папка Notes не выбрана'**
  String get notesFolderNotSelected;

  /// No description provided for @markdownReadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось прочитать папку Notes: {details}'**
  String markdownReadError(String details);

  /// No description provided for @noMarkdownNotes.
  ///
  /// In ru, this message translates to:
  /// **'Пока нет Markdown-заметок'**
  String get noMarkdownNotes;

  /// No description provided for @noMarkdownNotesHelp.
  ///
  /// In ru, this message translates to:
  /// **'Создайте заметку кнопкой + или добавьте .md в папку Notes.'**
  String get noMarkdownNotesHelp;

  /// No description provided for @searchMarkdownAgainHelp.
  ///
  /// In ru, this message translates to:
  /// **'Попробуйте другое название или слово из текста.'**
  String get searchMarkdownAgainHelp;

  /// No description provided for @noteActions.
  ///
  /// In ru, this message translates to:
  /// **'Действия заметки'**
  String get noteActions;

  /// No description provided for @pathCopied.
  ///
  /// In ru, this message translates to:
  /// **'Путь скопирован'**
  String get pathCopied;

  /// No description provided for @rename.
  ///
  /// In ru, this message translates to:
  /// **'Переименовать'**
  String get rename;

  /// No description provided for @copyPath.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать путь'**
  String get copyPath;

  /// No description provided for @deleteNote.
  ///
  /// In ru, this message translates to:
  /// **'Удалить заметку'**
  String get deleteNote;

  /// No description provided for @emptyNote.
  ///
  /// In ru, this message translates to:
  /// **'Пустая заметка'**
  String get emptyNote;

  /// No description provided for @noteModifiedDateTime.
  ///
  /// In ru, this message translates to:
  /// **'{date}, {time}'**
  String noteModifiedDateTime(String date, String time);

  /// No description provided for @noteEditMode.
  ///
  /// In ru, this message translates to:
  /// **'Редактирование'**
  String get noteEditMode;

  /// No description provided for @noteSplitMode.
  ///
  /// In ru, this message translates to:
  /// **'Две панели'**
  String get noteSplitMode;

  /// No description provided for @noteOriginalUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Исходный файл недоступен. Показана сохранённая версия.'**
  String get noteOriginalUnavailable;

  /// No description provided for @noteUnsavedChanges.
  ///
  /// In ru, this message translates to:
  /// **'Изменения не сохранены'**
  String get noteUnsavedChanges;

  /// No description provided for @saveNoteChangesQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить изменения в заметке?'**
  String get saveNoteChangesQuestion;

  /// No description provided for @discardChanges.
  ///
  /// In ru, this message translates to:
  /// **'Не сохранять'**
  String get discardChanges;

  /// No description provided for @keepEditing.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить редактирование'**
  String get keepEditing;

  /// No description provided for @renameNote.
  ///
  /// In ru, this message translates to:
  /// **'Переименовать заметку'**
  String get renameNote;

  /// No description provided for @markdownSourceHint.
  ///
  /// In ru, this message translates to:
  /// **'Текст в формате Markdown'**
  String get markdownSourceHint;

  /// No description provided for @noteInvalidFileName.
  ///
  /// In ru, this message translates to:
  /// **'Укажите допустимое имя файла без пути.'**
  String get noteInvalidFileName;

  /// No description provided for @noteUnsupportedRename.
  ///
  /// In ru, this message translates to:
  /// **'Переименование доступно только для .md.'**
  String get noteUnsupportedRename;

  /// No description provided for @noteRenameError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось переименовать заметку. {details}'**
  String noteRenameError(String details);

  /// No description provided for @defaultStorageFolder.
  ///
  /// In ru, this message translates to:
  /// **'Папка по умолчанию'**
  String get defaultStorageFolder;

  /// No description provided for @applicationSupportFolder.
  ///
  /// In ru, this message translates to:
  /// **'Папка поддержки приложения'**
  String get applicationSupportFolder;

  /// No description provided for @externalApplicationStorage.
  ///
  /// In ru, this message translates to:
  /// **'Внешнее хранилище приложения'**
  String get externalApplicationStorage;

  /// No description provided for @databaseFolder.
  ///
  /// In ru, this message translates to:
  /// **'Папка базы данных'**
  String get databaseFolder;

  /// No description provided for @databaseNameInUse.
  ///
  /// In ru, this message translates to:
  /// **'Имя tasks.sqlite уже занято'**
  String get databaseNameInUse;

  /// No description provided for @overwriteDatabase.
  ///
  /// In ru, this message translates to:
  /// **'Перезаписать'**
  String get overwriteDatabase;

  /// No description provided for @importDatabase.
  ///
  /// In ru, this message translates to:
  /// **'Импортировать'**
  String get importDatabase;

  /// No description provided for @copyDatabase.
  ///
  /// In ru, this message translates to:
  /// **'Сделать копию'**
  String get copyDatabase;

  /// No description provided for @sqliteFile.
  ///
  /// In ru, this message translates to:
  /// **'Файл SQLite'**
  String get sqliteFile;

  /// No description provided for @chooseFolder.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать папку'**
  String get chooseFolder;

  /// No description provided for @useDefaultDatabaseFolder.
  ///
  /// In ru, this message translates to:
  /// **'Использовать папку по умолчанию'**
  String get useDefaultDatabaseFolder;

  /// No description provided for @databaseLocationAfterRestart.
  ///
  /// In ru, this message translates to:
  /// **'Расположение после перезапуска'**
  String get databaseLocationAfterRestart;

  /// No description provided for @databaseFolderChangeFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось изменить папку SQLite'**
  String get databaseFolderChangeFailed;

  /// No description provided for @overwriteDatabaseHelp.
  ///
  /// In ru, this message translates to:
  /// **'Перезаписать — заменить tasks.sqlite текущей базой.'**
  String get overwriteDatabaseHelp;

  /// No description provided for @databaseOverwriteUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Сейчас tasks.sqlite нельзя заменить.'**
  String get databaseOverwriteUnavailable;

  /// No description provided for @copyDatabaseHelp.
  ///
  /// In ru, this message translates to:
  /// **'Сделать копию — сохранить текущую базу как {fileName} рядом.'**
  String copyDatabaseHelp(String fileName);

  /// No description provided for @importDatabaseHelp.
  ///
  /// In ru, this message translates to:
  /// **'Импортировать — открыть данные из существующего tasks.sqlite без объединения баз.'**
  String get importDatabaseHelp;

  /// No description provided for @databaseActionAfterRestart.
  ///
  /// In ru, this message translates to:
  /// **'Выбранное действие выполнится при следующем запуске.'**
  String get databaseActionAfterRestart;

  /// No description provided for @databaseCopyAfterRestart.
  ///
  /// In ru, this message translates to:
  /// **'Текущая база будет скопирована при следующем запуске.'**
  String get databaseCopyAfterRestart;

  /// No description provided for @cancelDatabaseMove.
  ///
  /// In ru, this message translates to:
  /// **'Отменить перенос'**
  String get cancelDatabaseMove;

  /// No description provided for @vaultFolder.
  ///
  /// In ru, this message translates to:
  /// **'Папка внутри vault'**
  String get vaultFolder;

  /// No description provided for @vaultRoot.
  ///
  /// In ru, this message translates to:
  /// **'Корень vault'**
  String get vaultRoot;

  /// No description provided for @vaultFolderListFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить папки хранилища. {details}'**
  String vaultFolderListFailed(String details);

  /// No description provided for @graphFoldersSaved.
  ///
  /// In ru, this message translates to:
  /// **'Папки сохранены'**
  String get graphFoldersSaved;

  /// No description provided for @graphFileLocation.
  ///
  /// In ru, this message translates to:
  /// **'Расположение файлов графа'**
  String get graphFileLocation;

  /// No description provided for @graphFileStorage.
  ///
  /// In ru, this message translates to:
  /// **'Где хранить файлы'**
  String get graphFileStorage;

  /// No description provided for @graphStorageObsidian.
  ///
  /// In ru, this message translates to:
  /// **'В vault Obsidian'**
  String get graphStorageObsidian;

  /// No description provided for @graphStorageDesktop.
  ///
  /// In ru, this message translates to:
  /// **'В папке Pulse на компьютере'**
  String get graphStorageDesktop;

  /// No description provided for @graphStorageDevice.
  ///
  /// In ru, this message translates to:
  /// **'В хранилище Pulse на устройстве'**
  String get graphStorageDevice;

  /// No description provided for @graphStorageShared.
  ///
  /// In ru, this message translates to:
  /// **'В выбранной папке'**
  String get graphStorageShared;

  /// No description provided for @graphSharedFolderHelp.
  ///
  /// In ru, this message translates to:
  /// **'Pulse будет сохранять сюда доски, заметки, экспорты и резервные копии.'**
  String get graphSharedFolderHelp;

  /// No description provided for @graphDeviceFolderHelp.
  ///
  /// In ru, this message translates to:
  /// **'Доски, новые заметки графа, экспорты и копии будут храниться во внутренней папке приложения.'**
  String get graphDeviceFolderHelp;

  /// No description provided for @graphPulseFolder.
  ///
  /// In ru, this message translates to:
  /// **'Единая папка Pulse'**
  String get graphPulseFolder;

  /// No description provided for @choosePulseFolder.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать папку Pulse'**
  String get choosePulseFolder;

  /// No description provided for @graphDesktopFolderHelp.
  ///
  /// In ru, this message translates to:
  /// **'В этой папке будут доски, новые заметки графа, экспорты и копии: Boards, Notes, Exports и Backups. Заметки подключённого Obsidian доступны без переноса.'**
  String get graphDesktopFolderHelp;

  /// No description provided for @obsidianVaultLocation.
  ///
  /// In ru, this message translates to:
  /// **'Путь к хранилищу: {path}'**
  String obsidianVaultLocation(String path);

  /// No description provided for @graphVaultFoldersHelp.
  ///
  /// In ru, this message translates to:
  /// **'Выберите папки для досок и новых заметок графа. Пустое поле — корень vault. Существующие заметки остаются на месте и доступны для добавления на канвас.'**
  String get graphVaultFoldersHelp;

  /// No description provided for @sphereBoards.
  ///
  /// In ru, this message translates to:
  /// **'Доски сфер'**
  String get sphereBoards;

  /// No description provided for @newGraphMarkdownNotes.
  ///
  /// In ru, this message translates to:
  /// **'Новые Markdown-заметки графа'**
  String get newGraphMarkdownNotes;

  /// No description provided for @canvasExports.
  ///
  /// In ru, this message translates to:
  /// **'Экспорты Canvas'**
  String get canvasExports;

  /// No description provided for @backups.
  ///
  /// In ru, this message translates to:
  /// **'Резервные копии'**
  String get backups;

  /// No description provided for @archiveTitle.
  ///
  /// In ru, this message translates to:
  /// **'Полный архив Pulse'**
  String get archiveTitle;

  /// No description provided for @archiveHelp.
  ///
  /// In ru, this message translates to:
  /// **'База, доски, заметки, ссылки, вложения и настройки. ZIP не зашифрован. Внешние файлы, ключи, пароли и токены не копируются.'**
  String get archiveHelp;

  /// No description provided for @archiveExport.
  ///
  /// In ru, this message translates to:
  /// **'Экспорт ZIP'**
  String get archiveExport;

  /// No description provided for @archiveImport.
  ///
  /// In ru, this message translates to:
  /// **'Импорт ZIP'**
  String get archiveImport;

  /// No description provided for @archiveSaved.
  ///
  /// In ru, this message translates to:
  /// **'Архив сохранён'**
  String get archiveSaved;

  /// No description provided for @archivePrompt.
  ///
  /// In ru, this message translates to:
  /// **'Открывайте только свои архивы. После перезапуска Pulse переключится на данные из ZIP в отдельной папке. Текущие файлы и база останутся на месте. Настройки из архива заменят текущие. Приём синхронизации выключится.'**
  String get archivePrompt;

  /// No description provided for @archivePending.
  ///
  /// In ru, this message translates to:
  /// **'Для завершения импорта закройте и снова запустите Pulse.'**
  String get archivePending;

  /// No description provided for @archiveCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отменить импорт'**
  String get archiveCancel;

  /// No description provided for @archiveFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось импортировать архив. Проверьте файл и свободное место. Предыдущая база сохранена.'**
  String get archiveFailed;

  /// No description provided for @archiveBusy.
  ///
  /// In ru, this message translates to:
  /// **'Подготовка архива…'**
  String get archiveBusy;

  /// No description provided for @dbMigrationFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось обновить базу. Сохранена копия до миграции. Повторите запуск или выберите резервную копию. Если ошибка повторится, может понадобиться исправленная версия Pulse.'**
  String get dbMigrationFailed;

  /// No description provided for @dbMigrationBlocked.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить проверенную резервную копию. Обновление базы не началось. Проверьте свободное место или выберите другую папку в разделе «Резервные копии».'**
  String get dbMigrationBlocked;

  /// No description provided for @dbBackupManage.
  ///
  /// In ru, this message translates to:
  /// **'Копии базы SQLite'**
  String get dbBackupManage;

  /// No description provided for @dbBackupHelp.
  ///
  /// In ru, this message translates to:
  /// **'Перед миграцией и восстановлением Pulse сохраняет копию базы. В каждой папке остаются пять последних автоматических копий. Ручные хранятся до удаления.'**
  String get dbBackupHelp;

  /// No description provided for @dbBackupScope.
  ///
  /// In ru, this message translates to:
  /// **'Только данные SQLite. Файлы досок, заметок, вложения и настройки хранятся отдельно.'**
  String get dbBackupScope;

  /// No description provided for @dbBackupCreate.
  ///
  /// In ru, this message translates to:
  /// **'Создать копию'**
  String get dbBackupCreate;

  /// No description provided for @dbBackupRestore.
  ///
  /// In ru, this message translates to:
  /// **'Восстановить'**
  String get dbBackupRestore;

  /// No description provided for @dbBackupPrompt.
  ///
  /// In ru, this message translates to:
  /// **'При следующем запуске Pulse переключится на данные из этой копии. Изменения после её создания останутся в прежней базе. Приём синхронизации будет отключён. Файлы останутся без изменений.'**
  String get dbBackupPrompt;

  /// No description provided for @dbBackupPending.
  ///
  /// In ru, this message translates to:
  /// **'Восстановление при следующем запуске. Полностью закройте и снова откройте Pulse.'**
  String get dbBackupPending;

  /// No description provided for @dbBackupCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отменить восстановление'**
  String get dbBackupCancel;

  /// No description provided for @dbBackupMove.
  ///
  /// In ru, this message translates to:
  /// **'Сначала завершите или отмените перенос базы.'**
  String get dbBackupMove;

  /// No description provided for @dbBackupDelete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить эту резервную копию без возможности восстановления?'**
  String get dbBackupDelete;

  /// No description provided for @dbBackupEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Резервных копий этой базы пока нет.'**
  String get dbBackupEmpty;

  /// No description provided for @dbBackupSchema.
  ///
  /// In ru, this message translates to:
  /// **'Схема'**
  String get dbBackupSchema;

  /// No description provided for @dbBackupMigration.
  ///
  /// In ru, this message translates to:
  /// **'Перед миграцией'**
  String get dbBackupMigration;

  /// No description provided for @dbBackupManual.
  ///
  /// In ru, this message translates to:
  /// **'Вручную'**
  String get dbBackupManual;

  /// No description provided for @dbBackupRecovery.
  ///
  /// In ru, this message translates to:
  /// **'Перед восстановлением'**
  String get dbBackupRecovery;

  /// No description provided for @dbBackupFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось выполнить операцию. Проверьте копию, доступ к папке и свободное место.'**
  String get dbBackupFailed;

  /// No description provided for @dbBackupFolder.
  ///
  /// In ru, this message translates to:
  /// **'Папка для новых копий'**
  String get dbBackupFolder;

  /// No description provided for @dbBackupHistory.
  ///
  /// In ru, this message translates to:
  /// **'История копий'**
  String get dbBackupHistory;

  /// No description provided for @dbBackupRetry.
  ///
  /// In ru, this message translates to:
  /// **'Восстановить и запустить'**
  String get dbBackupRetry;

  /// No description provided for @dbBackupRecoverNow.
  ///
  /// In ru, this message translates to:
  /// **'Pulse проверит копию и попробует запуститься с ней. Прежняя база останется на месте. Приём синхронизации будет отключён. Файлы останутся без изменений.'**
  String get dbBackupRecoverNow;

  /// No description provided for @dbBackupUpdated.
  ///
  /// In ru, this message translates to:
  /// **'Копия создана и проверена'**
  String get dbBackupUpdated;

  /// No description provided for @dbBackupOpen.
  ///
  /// In ru, this message translates to:
  /// **'Открыть резервные копии'**
  String get dbBackupOpen;

  /// No description provided for @dbBackupProtected.
  ///
  /// In ru, this message translates to:
  /// **'Перед миграцией — автоматически'**
  String get dbBackupProtected;

  /// No description provided for @saveGraphFolders.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить папки'**
  String get saveGraphFolders;

  /// No description provided for @graphFolderOperationFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось изменить папки графа. {details}'**
  String graphFolderOperationFailed(String details);

  /// No description provided for @settingNotSet.
  ///
  /// In ru, this message translates to:
  /// **'Не указан'**
  String get settingNotSet;

  /// No description provided for @settingConfigured.
  ///
  /// In ru, this message translates to:
  /// **'Указан'**
  String get settingConfigured;

  /// No description provided for @settingSaveFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить настройку. {details}'**
  String settingSaveFailed(String details);

  /// No description provided for @telegramBotToken.
  ///
  /// In ru, this message translates to:
  /// **'Ключ Telegram-бота'**
  String get telegramBotToken;

  /// No description provided for @telegramAllowedUsers.
  ///
  /// In ru, this message translates to:
  /// **'Разрешённые Telegram User ID'**
  String get telegramAllowedUsers;

  /// No description provided for @telegramAllowedUsersEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Не указаны — бот не запустится'**
  String get telegramAllowedUsersEmpty;

  /// No description provided for @telegramAllowedUsersInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Введите числовые User ID через запятую.'**
  String get telegramAllowedUsersInvalid;

  /// No description provided for @startTelegramBot.
  ///
  /// In ru, this message translates to:
  /// **'Запустить Telegram-бота'**
  String get startTelegramBot;

  /// No description provided for @stopTelegramBot.
  ///
  /// In ru, this message translates to:
  /// **'Остановить Telegram-бота'**
  String get stopTelegramBot;

  /// No description provided for @telegramAddToken.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте токен в настройках'**
  String get telegramAddToken;

  /// No description provided for @telegramAddAllowedUsers.
  ///
  /// In ru, this message translates to:
  /// **'Укажите разрешённые Telegram User ID в настройках.'**
  String get telegramAddAllowedUsers;

  /// No description provided for @telegramInvalidToken.
  ///
  /// In ru, this message translates to:
  /// **'Неверный токен Telegram-бота.'**
  String get telegramInvalidToken;

  /// No description provided for @telegramPollingConflict.
  ///
  /// In ru, this message translates to:
  /// **'Бот уже получает сообщения в другом экземпляре приложения или сервисе. Остановите его и запустите бота снова.'**
  String get telegramPollingConflict;

  /// No description provided for @telegramPollingFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось получать сообщения Telegram. Проверьте подключение к сети и попробуйте снова.'**
  String get telegramPollingFailed;

  /// No description provided for @telegramToggleFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось переключить Telegram-бота: {details}'**
  String telegramToggleFailed(String details);

  /// No description provided for @syncProgressCount.
  ///
  /// In ru, this message translates to:
  /// **'{done} из {total} записей журнала'**
  String syncProgressCount(int done, int total);

  /// No description provided for @syncProgressCountShort.
  ///
  /// In ru, this message translates to:
  /// **'{done} из {total}'**
  String syncProgressCountShort(int done, int total);

  /// No description provided for @syncQrNotFound.
  ///
  /// In ru, this message translates to:
  /// **'На изображении не найден QR сопряжения Pulse.'**
  String get syncQrNotFound;

  /// No description provided for @syncLocalIp.
  ///
  /// In ru, this message translates to:
  /// **'IP этого устройства'**
  String get syncLocalIp;

  /// No description provided for @syncLocalIpHelp.
  ///
  /// In ru, this message translates to:
  /// **'Адрес Wi-Fi или Ethernet в локальной сети'**
  String get syncLocalIpHelp;

  /// No description provided for @syncChooseLocalIp.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать локальный IP'**
  String get syncChooseLocalIp;

  /// No description provided for @syncCompleteReview.
  ///
  /// In ru, this message translates to:
  /// **'Обмен завершён. Откройте настройки синхронизации, чтобы проверить изменения.'**
  String get syncCompleteReview;

  /// No description provided for @syncCompleteNotice.
  ///
  /// In ru, this message translates to:
  /// **'Синхронизация завершена успешно.'**
  String get syncCompleteNotice;

  /// No description provided for @syncConnecting.
  ///
  /// In ru, this message translates to:
  /// **'Подключение…'**
  String get syncConnecting;

  /// No description provided for @syncTransferring.
  ///
  /// In ru, this message translates to:
  /// **'Передача изменений…'**
  String get syncTransferring;

  /// No description provided for @syncSavingFiles.
  ///
  /// In ru, this message translates to:
  /// **'Сохранение Canvas и заметок…'**
  String get syncSavingFiles;

  /// No description provided for @syncCompleted.
  ///
  /// In ru, this message translates to:
  /// **'Обмен завершён'**
  String get syncCompleted;

  /// No description provided for @syncInterrupted.
  ///
  /// In ru, this message translates to:
  /// **'Обмен прерван'**
  String get syncInterrupted;

  /// No description provided for @syncReady.
  ///
  /// In ru, this message translates to:
  /// **'Готово к обмену'**
  String get syncReady;

  /// No description provided for @syncNoNewChanges.
  ///
  /// In ru, this message translates to:
  /// **'Новых изменений нет'**
  String get syncNoNewChanges;

  /// No description provided for @syncProgress.
  ///
  /// In ru, this message translates to:
  /// **'Прогресс обмена'**
  String get syncProgress;

  /// No description provided for @syncNotes.
  ///
  /// In ru, this message translates to:
  /// **'Заметки'**
  String get syncNotes;

  /// No description provided for @syncChooseNotesFolder.
  ///
  /// In ru, this message translates to:
  /// **'Выберите папку Notes'**
  String get syncChooseNotesFolder;

  /// No description provided for @syncInProgress.
  ///
  /// In ru, this message translates to:
  /// **'В работе'**
  String get syncInProgress;

  /// No description provided for @syncUnchanged.
  ///
  /// In ru, this message translates to:
  /// **'Без изменений'**
  String get syncUnchanged;

  /// No description provided for @syncSectionInterrupted.
  ///
  /// In ru, this message translates to:
  /// **'Прервано'**
  String get syncSectionInterrupted;

  /// No description provided for @syncWaitingToSave.
  ///
  /// In ru, this message translates to:
  /// **'Ожидает записи'**
  String get syncWaitingToSave;

  /// No description provided for @syncWaiting.
  ///
  /// In ru, this message translates to:
  /// **'Ожидает обмена'**
  String get syncWaiting;

  /// No description provided for @syncScanOnOtherDevice.
  ///
  /// In ru, this message translates to:
  /// **'Отсканируйте QR на втором устройстве'**
  String get syncScanOnOtherDevice;

  /// No description provided for @syncQrExpiry.
  ///
  /// In ru, this message translates to:
  /// **'Одноразовый QR действует 5 минут.'**
  String get syncQrExpiry;

  /// No description provided for @syncQrImages.
  ///
  /// In ru, this message translates to:
  /// **'Изображения'**
  String get syncQrImages;

  /// No description provided for @syncQrScanner.
  ///
  /// In ru, this message translates to:
  /// **'Сканирование QR Pulse'**
  String get syncQrScanner;

  /// No description provided for @syncCameraUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Камера недоступна. Проверьте разрешение на её использование.'**
  String get syncCameraUnavailable;

  /// No description provided for @syncAimAtQr.
  ///
  /// In ru, this message translates to:
  /// **'Наведите камеру на QR сопряжения Pulse.'**
  String get syncAimAtQr;

  /// No description provided for @syncShowOtherQr.
  ///
  /// In ru, this message translates to:
  /// **'Покажите QR со второго устройства.'**
  String get syncShowOtherQr;

  /// No description provided for @syncWaitingForDevice.
  ///
  /// In ru, this message translates to:
  /// **'Ожидаем завершения подключения от «{name}».'**
  String syncWaitingForDevice(String name);

  /// No description provided for @syncPendingCount.
  ///
  /// In ru, this message translates to:
  /// **'Ожидающие изменения: {count}'**
  String syncPendingCount(int count);

  /// No description provided for @syncConflictCount.
  ///
  /// In ru, this message translates to:
  /// **'Конфликты: {count}'**
  String syncConflictCount(int count);

  /// No description provided for @syncLastExchange.
  ///
  /// In ru, this message translates to:
  /// **'Последний обмен: {date}, {time}'**
  String syncLastExchange(String date, String time);

  /// No description provided for @syncDeviceRequestsPairing.
  ///
  /// In ru, this message translates to:
  /// **'{name} запрашивает подключение.'**
  String syncDeviceRequestsPairing(String name);

  /// No description provided for @syncConfirmDevice.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердите подключение к «{name}»'**
  String syncConfirmDevice(String name);

  /// No description provided for @syncWaitDeviceConfirmation.
  ///
  /// In ru, this message translates to:
  /// **'Ожидаем подтверждения от «{name}»'**
  String syncWaitDeviceConfirmation(String name);

  /// No description provided for @syncThisDevice.
  ///
  /// In ru, this message translates to:
  /// **'Это устройство'**
  String get syncThisDevice;

  /// No description provided for @syncSectionReady.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get syncSectionReady;

  /// No description provided for @syncClosePanel.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть панель синхронизации'**
  String get syncClosePanel;

  /// No description provided for @syncPairingDevices.
  ///
  /// In ru, this message translates to:
  /// **'Идёт сопряжение устройств'**
  String get syncPairingDevices;

  /// No description provided for @syncRunning.
  ///
  /// In ru, this message translates to:
  /// **'Идёт синхронизация'**
  String get syncRunning;

  /// No description provided for @syncError.
  ///
  /// In ru, this message translates to:
  /// **'Ошибка синхронизации'**
  String get syncError;

  /// No description provided for @syncPairRequest.
  ///
  /// In ru, this message translates to:
  /// **'Запрос на подключение устройства'**
  String get syncPairRequest;

  /// No description provided for @syncNeedsAttention.
  ///
  /// In ru, this message translates to:
  /// **'Есть изменения, требующие внимания'**
  String get syncNeedsAttention;

  /// No description provided for @syncAddDevice.
  ///
  /// In ru, this message translates to:
  /// **'Добавить устройство'**
  String get syncAddDevice;

  /// No description provided for @syncNotesOnBothDevices.
  ///
  /// In ru, this message translates to:
  /// **'Выберите папку Notes в настройках графа на обоих устройствах для отображения заметок.'**
  String get syncNotesOnBothDevices;

  /// No description provided for @syncNoExchangeYet.
  ///
  /// In ru, this message translates to:
  /// **'В этом сеансе обмена ещё не было.'**
  String get syncNoExchangeYet;

  /// No description provided for @syncRetryExchange.
  ///
  /// In ru, this message translates to:
  /// **'Повторить обмен'**
  String get syncRetryExchange;

  /// No description provided for @syncNow.
  ///
  /// In ru, this message translates to:
  /// **'Синхронизировать'**
  String get syncNow;

  /// No description provided for @syncTitle.
  ///
  /// In ru, this message translates to:
  /// **'Синхронизация'**
  String get syncTitle;

  /// No description provided for @syncReopenPanel.
  ///
  /// In ru, this message translates to:
  /// **'Откройте панель заново.'**
  String get syncReopenPanel;

  /// No description provided for @syncLanReceive.
  ///
  /// In ru, this message translates to:
  /// **'Приём по локальной сети'**
  String get syncLanReceive;

  /// No description provided for @syncReceiveOn.
  ///
  /// In ru, this message translates to:
  /// **'Приём включён'**
  String get syncReceiveOn;

  /// No description provided for @syncReceiveOff.
  ///
  /// In ru, this message translates to:
  /// **'Приём выключен'**
  String get syncReceiveOff;

  /// No description provided for @syncCreateSpaceFirstShort.
  ///
  /// In ru, this message translates to:
  /// **'Сначала создайте пространство'**
  String get syncCreateSpaceFirstShort;

  /// No description provided for @syncChooseIp.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать IP'**
  String get syncChooseIp;

  /// No description provided for @syncReceiveIp.
  ///
  /// In ru, this message translates to:
  /// **'IP для приёма'**
  String get syncReceiveIp;

  /// No description provided for @syncFinishingPairing.
  ///
  /// In ru, this message translates to:
  /// **'Завершаем сопряжение…'**
  String get syncFinishingPairing;

  /// No description provided for @syncNearbyDevices.
  ///
  /// In ru, this message translates to:
  /// **'Устройства рядом'**
  String get syncNearbyDevices;

  /// No description provided for @syncVerifySavedPairing.
  ///
  /// In ru, this message translates to:
  /// **'Проверьте сохранённое сопряжение в настройках.'**
  String get syncVerifySavedPairing;

  /// No description provided for @syncNoDevices.
  ///
  /// In ru, this message translates to:
  /// **'Подключённых устройств пока нет.'**
  String get syncNoDevices;

  /// No description provided for @syncHideQr.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть QR'**
  String get syncHideQr;

  /// No description provided for @syncDeviceVisible.
  ///
  /// In ru, this message translates to:
  /// **'Устройство видно в локальной сети'**
  String get syncDeviceVisible;

  /// No description provided for @syncEnableOtherDevice.
  ///
  /// In ru, this message translates to:
  /// **'Откройте Pulse и включите приём на другом устройстве.'**
  String get syncEnableOtherDevice;

  /// No description provided for @syncCompareCode.
  ///
  /// In ru, this message translates to:
  /// **'Сверьте код на обоих экранах'**
  String get syncCompareCode;

  /// No description provided for @syncConfirmPairing.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердить подключение'**
  String get syncConfirmPairing;

  /// No description provided for @syncCodesMatch.
  ///
  /// In ru, this message translates to:
  /// **'Коды совпадают'**
  String get syncCodesMatch;

  /// No description provided for @syncReject.
  ///
  /// In ru, this message translates to:
  /// **'Отклонить'**
  String get syncReject;

  /// No description provided for @syncShowQr.
  ///
  /// In ru, this message translates to:
  /// **'Показать QR'**
  String get syncShowQr;

  /// No description provided for @syncScanQr.
  ///
  /// In ru, this message translates to:
  /// **'Сканировать QR'**
  String get syncScanQr;

  /// No description provided for @syncOpenQrImage.
  ///
  /// In ru, this message translates to:
  /// **'Открыть QR с изображения'**
  String get syncOpenQrImage;

  /// No description provided for @syncOpenSettings.
  ///
  /// In ru, this message translates to:
  /// **'Открыть настройки'**
  String get syncOpenSettings;

  /// No description provided for @syncPairDevice.
  ///
  /// In ru, this message translates to:
  /// **'Подключить устройство'**
  String get syncPairDevice;

  /// No description provided for @syncDevices.
  ///
  /// In ru, this message translates to:
  /// **'Устройства'**
  String get syncDevices;

  /// No description provided for @syncDirectConnection.
  ///
  /// In ru, this message translates to:
  /// **'Прямое соединение · P2P'**
  String get syncDirectConnection;

  /// No description provided for @syncVisibleOnLan.
  ///
  /// In ru, this message translates to:
  /// **'Видно в локальной сети'**
  String get syncVisibleOnLan;

  /// No description provided for @syncSelectedDevice.
  ///
  /// In ru, this message translates to:
  /// **'Выбрано для обмена'**
  String get syncSelectedDevice;

  /// No description provided for @syncPairingWithDevice.
  ///
  /// In ru, this message translates to:
  /// **'Подключается: {name}'**
  String syncPairingWithDevice(String name);

  /// No description provided for @syncPendingCountHelp.
  ///
  /// In ru, this message translates to:
  /// **'Ожидают завершения или исправления связей: {count}. Повторите обмен, если соединение было прервано.'**
  String syncPendingCountHelp(int count);

  /// No description provided for @syncPendingChanges.
  ///
  /// In ru, this message translates to:
  /// **'Ожидающие изменения'**
  String get syncPendingChanges;

  /// No description provided for @syncPendingHelp.
  ///
  /// In ru, this message translates to:
  /// **'Неполные группы завершатся после повторного обмена. Конфликт имени или связей можно исправить явно.'**
  String get syncPendingHelp;

  /// No description provided for @syncPendingDeletionGroup.
  ///
  /// In ru, this message translates to:
  /// **'Ожидает завершения группы удаления'**
  String get syncPendingDeletionGroup;

  /// No description provided for @syncSavedVersion.
  ///
  /// In ru, this message translates to:
  /// **'Сохранённый вариант'**
  String get syncSavedVersion;

  /// No description provided for @syncRepair.
  ///
  /// In ru, this message translates to:
  /// **'Исправить'**
  String get syncRepair;

  /// No description provided for @syncRemovePredecessor.
  ///
  /// In ru, this message translates to:
  /// **'Убрать предшествующую задачу'**
  String get syncRemovePredecessor;

  /// No description provided for @syncRemovePredecessors.
  ///
  /// In ru, this message translates to:
  /// **'Убрать связи с предыдущими задачами'**
  String get syncRemovePredecessors;

  /// No description provided for @syncRemoveParentTask.
  ///
  /// In ru, this message translates to:
  /// **'Убрать связь с родительской задачей'**
  String get syncRemoveParentTask;

  /// No description provided for @syncUnlinkProject.
  ///
  /// In ru, this message translates to:
  /// **'Отвязать от проекта'**
  String get syncUnlinkProject;

  /// No description provided for @syncClearTaskTags.
  ///
  /// In ru, this message translates to:
  /// **'Снять теги с этой задачи'**
  String get syncClearTaskTags;

  /// No description provided for @syncRemoveParentProject.
  ///
  /// In ru, this message translates to:
  /// **'Убрать связь с родительским проектом'**
  String get syncRemoveParentProject;

  /// No description provided for @syncUnlinkGoal.
  ///
  /// In ru, this message translates to:
  /// **'Отвязать от цели'**
  String get syncUnlinkGoal;

  /// No description provided for @syncUnlinkSphere.
  ///
  /// In ru, this message translates to:
  /// **'Отвязать от сферы'**
  String get syncUnlinkSphere;

  /// No description provided for @syncRepairSavedVersion.
  ///
  /// In ru, this message translates to:
  /// **'Исправить сохранённый вариант'**
  String get syncRepairSavedVersion;

  /// No description provided for @syncRepairHelp.
  ///
  /// In ru, this message translates to:
  /// **'Исходная версия останется в истории. Если не хватает частей группы, сначала повторите обмен.'**
  String get syncRepairHelp;

  /// No description provided for @syncNewTagName.
  ///
  /// In ru, this message translates to:
  /// **'Новое имя тега'**
  String get syncNewTagName;

  /// No description provided for @syncTagNameLength.
  ///
  /// In ru, this message translates to:
  /// **'Введите имя от 1 до 20 символов'**
  String get syncTagNameLength;

  /// No description provided for @syncMoveWorkLog.
  ///
  /// In ru, this message translates to:
  /// **'Перенести запись времени в задачу'**
  String get syncMoveWorkLog;

  /// No description provided for @syncRetryBeforeRepair.
  ///
  /// In ru, this message translates to:
  /// **'Для этой записи сначала нужен повторный обмен.'**
  String get syncRetryBeforeRepair;

  /// No description provided for @syncSaveRepair.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить исправление'**
  String get syncSaveRepair;

  /// No description provided for @syncSettingsHelp.
  ///
  /// In ru, this message translates to:
  /// **'Обмен в одной сети передаёт задачи, проекты, сферы, цели, привычки, доски Canvas, Markdown-заметки и файлы ссылок .link.'**
  String get syncSettingsHelp;

  /// No description provided for @syncConfirmOnOtherDevice.
  ///
  /// In ru, this message translates to:
  /// **'Завершаем сопряжение. Подтвердите запрос на втором устройстве.'**
  String get syncConfirmOnOtherDevice;

  /// No description provided for @syncChooseNotesInGraphSettings.
  ///
  /// In ru, this message translates to:
  /// **'Выберите папку Notes в настройках графа на устройствах.'**
  String get syncChooseNotesInGraphSettings;

  /// No description provided for @syncResolveIndependently.
  ///
  /// In ru, this message translates to:
  /// **'Решать конфликты на каждом устройстве отдельно'**
  String get syncResolveIndependently;

  /// No description provided for @syncApplyNextTime.
  ///
  /// In ru, this message translates to:
  /// **'Применяется со следующей синхронизации.'**
  String get syncApplyNextTime;

  /// No description provided for @syncCreateSpace.
  ///
  /// In ru, this message translates to:
  /// **'Создать пространство на этом устройстве'**
  String get syncCreateSpace;

  /// No description provided for @syncInvitationFromDevice.
  ///
  /// In ru, this message translates to:
  /// **'Приглашение с другого устройства'**
  String get syncInvitationFromDevice;

  /// No description provided for @syncJoinEmptyDatabase.
  ///
  /// In ru, this message translates to:
  /// **'Присоединиться с пустой базой'**
  String get syncJoinEmptyDatabase;

  /// No description provided for @syncUseInvitationInThisSpace.
  ///
  /// In ru, this message translates to:
  /// **'Подключить приглашение в этом пространстве'**
  String get syncUseInvitationInThisSpace;

  /// No description provided for @syncInviteDevice.
  ///
  /// In ru, this message translates to:
  /// **'Пригласить устройство'**
  String get syncInviteDevice;

  /// No description provided for @syncCopyInvitation.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать приглашение'**
  String get syncCopyInvitation;

  /// No description provided for @syncConfirmOwnDevice.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердите, если это ваше устройство.'**
  String get syncConfirmOwnDevice;

  /// No description provided for @syncConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердить'**
  String get syncConfirm;

  /// No description provided for @syncVerifyPairing.
  ///
  /// In ru, this message translates to:
  /// **'Проверить сопряжение'**
  String get syncVerifyPairing;

  /// No description provided for @syncRevokeAccess.
  ///
  /// In ru, this message translates to:
  /// **'Отозвать доступ'**
  String get syncRevokeAccess;

  /// No description provided for @syncViewPending.
  ///
  /// In ru, this message translates to:
  /// **'Просмотреть ожидающие изменения'**
  String get syncViewPending;

  /// No description provided for @syncNoUnresolvedConflicts.
  ///
  /// In ru, this message translates to:
  /// **'Нет ожидающих разрешения конфликтов.'**
  String get syncNoUnresolvedConflicts;

  /// No description provided for @syncCardTitle.
  ///
  /// In ru, this message translates to:
  /// **'Карточка «{name}»'**
  String syncCardTitle(String name);

  /// No description provided for @syncEdgeTitle.
  ///
  /// In ru, this message translates to:
  /// **'Связь «{from}» → «{to}»'**
  String syncEdgeTitle(String from, String to);

  /// No description provided for @syncWorkLog.
  ///
  /// In ru, this message translates to:
  /// **'Запись времени'**
  String get syncWorkLog;

  /// No description provided for @syncTag.
  ///
  /// In ru, this message translates to:
  /// **'Тег'**
  String get syncTag;

  /// No description provided for @syncHabit.
  ///
  /// In ru, this message translates to:
  /// **'Привычка'**
  String get syncHabit;

  /// No description provided for @syncHabitEntry.
  ///
  /// In ru, this message translates to:
  /// **'Отметка привычки'**
  String get syncHabitEntry;

  /// No description provided for @syncMarkdownNote.
  ///
  /// In ru, this message translates to:
  /// **'Заметка Markdown'**
  String get syncMarkdownNote;

  /// No description provided for @syncSticker.
  ///
  /// In ru, this message translates to:
  /// **'Стикер'**
  String get syncSticker;

  /// No description provided for @syncNodePosition.
  ///
  /// In ru, this message translates to:
  /// **'Положение узла'**
  String get syncNodePosition;

  /// No description provided for @syncCanvasBoard.
  ///
  /// In ru, this message translates to:
  /// **'Доска Canvas'**
  String get syncCanvasBoard;

  /// No description provided for @syncRecord.
  ///
  /// In ru, this message translates to:
  /// **'Запись'**
  String get syncRecord;

  /// No description provided for @syncDeletion.
  ///
  /// In ru, this message translates to:
  /// **'Удаление'**
  String get syncDeletion;

  /// No description provided for @syncRecordState.
  ///
  /// In ru, this message translates to:
  /// **'Состояние записи'**
  String get syncRecordState;

  /// No description provided for @syncRecordDeleted.
  ///
  /// In ru, this message translates to:
  /// **'Удалена'**
  String get syncRecordDeleted;

  /// No description provided for @syncRecordSaved.
  ///
  /// In ru, this message translates to:
  /// **'Сохранена'**
  String get syncRecordSaved;

  /// No description provided for @syncVersionData.
  ///
  /// In ru, this message translates to:
  /// **'Данные версий'**
  String get syncVersionData;

  /// No description provided for @syncFieldLabel.
  ///
  /// In ru, this message translates to:
  /// **'Подпись'**
  String get syncFieldLabel;

  /// No description provided for @syncFieldText.
  ///
  /// In ru, this message translates to:
  /// **'Текст'**
  String get syncFieldText;

  /// No description provided for @syncFieldCreated.
  ///
  /// In ru, this message translates to:
  /// **'Создано'**
  String get syncFieldCreated;

  /// No description provided for @syncFieldUpdated.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено'**
  String get syncFieldUpdated;

  /// No description provided for @syncFieldEnd.
  ///
  /// In ru, this message translates to:
  /// **'Окончание'**
  String get syncFieldEnd;

  /// No description provided for @syncFieldDeadline.
  ///
  /// In ru, this message translates to:
  /// **'Срок'**
  String get syncFieldDeadline;

  /// No description provided for @syncFieldDate.
  ///
  /// In ru, this message translates to:
  /// **'Дата'**
  String get syncFieldDate;

  /// No description provided for @syncFieldWorkStarted.
  ///
  /// In ru, this message translates to:
  /// **'Начало работы'**
  String get syncFieldWorkStarted;

  /// No description provided for @syncFieldWorkEnded.
  ///
  /// In ru, this message translates to:
  /// **'Конец работы'**
  String get syncFieldWorkEnded;

  /// No description provided for @syncFieldChecked.
  ///
  /// In ru, this message translates to:
  /// **'Отмечено'**
  String get syncFieldChecked;

  /// No description provided for @syncFieldSpace.
  ///
  /// In ru, this message translates to:
  /// **'Пространство'**
  String get syncFieldSpace;

  /// No description provided for @syncFieldSpaceId.
  ///
  /// In ru, this message translates to:
  /// **'Пространство (ID)'**
  String get syncFieldSpaceId;

  /// No description provided for @syncFieldTimer.
  ///
  /// In ru, this message translates to:
  /// **'Время таймера, с'**
  String get syncFieldTimer;

  /// No description provided for @syncFieldEffort.
  ///
  /// In ru, this message translates to:
  /// **'Вес усилий'**
  String get syncFieldEffort;

  /// No description provided for @syncFieldTags.
  ///
  /// In ru, this message translates to:
  /// **'Теги'**
  String get syncFieldTags;

  /// No description provided for @syncFieldParentTask.
  ///
  /// In ru, this message translates to:
  /// **'Родительская задача'**
  String get syncFieldParentTask;

  /// No description provided for @syncFieldPredecessors.
  ///
  /// In ru, this message translates to:
  /// **'Предыдущие задачи'**
  String get syncFieldPredecessors;

  /// No description provided for @syncFieldParentProject.
  ///
  /// In ru, this message translates to:
  /// **'Родительский проект'**
  String get syncFieldParentProject;

  /// No description provided for @syncFieldType.
  ///
  /// In ru, this message translates to:
  /// **'Тип'**
  String get syncFieldType;

  /// No description provided for @syncFieldTime.
  ///
  /// In ru, this message translates to:
  /// **'Время выполнения'**
  String get syncFieldTime;

  /// No description provided for @syncFieldDurationWeeks.
  ///
  /// In ru, this message translates to:
  /// **'Длительность, нед.'**
  String get syncFieldDurationWeeks;

  /// No description provided for @syncFieldIcon.
  ///
  /// In ru, this message translates to:
  /// **'Значок'**
  String get syncFieldIcon;

  /// No description provided for @syncFieldPath.
  ///
  /// In ru, this message translates to:
  /// **'Путь к файлу'**
  String get syncFieldPath;

  /// No description provided for @syncChooseSections.
  ///
  /// In ru, this message translates to:
  /// **'Что синхронизировать'**
  String get syncChooseSections;

  /// No description provided for @syncFieldCardFile.
  ///
  /// In ru, this message translates to:
  /// **'Файл карточки'**
  String get syncFieldCardFile;

  /// No description provided for @syncFieldFileSection.
  ///
  /// In ru, this message translates to:
  /// **'Раздел файла'**
  String get syncFieldFileSection;

  /// No description provided for @syncFieldMarkdown.
  ///
  /// In ru, this message translates to:
  /// **'Файл Markdown'**
  String get syncFieldMarkdown;

  /// No description provided for @syncFieldUrl.
  ///
  /// In ru, this message translates to:
  /// **'Адрес ссылки'**
  String get syncFieldUrl;

  /// No description provided for @syncFieldX.
  ///
  /// In ru, this message translates to:
  /// **'Положение по X'**
  String get syncFieldX;

  /// No description provided for @syncFieldY.
  ///
  /// In ru, this message translates to:
  /// **'Положение по Y'**
  String get syncFieldY;

  /// No description provided for @syncFieldWidth.
  ///
  /// In ru, this message translates to:
  /// **'Ширина'**
  String get syncFieldWidth;

  /// No description provided for @syncFieldHeight.
  ///
  /// In ru, this message translates to:
  /// **'Высота'**
  String get syncFieldHeight;

  /// No description provided for @syncFieldFromNode.
  ///
  /// In ru, this message translates to:
  /// **'Начальная карточка'**
  String get syncFieldFromNode;

  /// No description provided for @syncFieldToNode.
  ///
  /// In ru, this message translates to:
  /// **'Конечная карточка'**
  String get syncFieldToNode;

  /// No description provided for @syncFieldFromSide.
  ///
  /// In ru, this message translates to:
  /// **'Сторона начала'**
  String get syncFieldFromSide;

  /// No description provided for @syncFieldToSide.
  ///
  /// In ru, this message translates to:
  /// **'Сторона конца'**
  String get syncFieldToSide;

  /// No description provided for @syncFieldFromEnd.
  ///
  /// In ru, this message translates to:
  /// **'Маркер начала'**
  String get syncFieldFromEnd;

  /// No description provided for @syncFieldToEnd.
  ///
  /// In ru, this message translates to:
  /// **'Маркер конца'**
  String get syncFieldToEnd;

  /// No description provided for @syncFieldBackground.
  ///
  /// In ru, this message translates to:
  /// **'Фон'**
  String get syncFieldBackground;

  /// No description provided for @syncFieldBackgroundStyle.
  ///
  /// In ru, this message translates to:
  /// **'Расположение фона'**
  String get syncFieldBackgroundStyle;

  /// No description provided for @syncFieldPulse.
  ///
  /// In ru, this message translates to:
  /// **'Свойства Pulse'**
  String get syncFieldPulse;

  /// No description provided for @syncStatusOpen.
  ///
  /// In ru, this message translates to:
  /// **'Открыта'**
  String get syncStatusOpen;

  /// No description provided for @syncStatusDone.
  ///
  /// In ru, this message translates to:
  /// **'Выполнена'**
  String get syncStatusDone;

  /// No description provided for @syncStatusNotStarted.
  ///
  /// In ru, this message translates to:
  /// **'Не начата'**
  String get syncStatusNotStarted;

  /// No description provided for @syncStatusPending.
  ///
  /// In ru, this message translates to:
  /// **'Ожидает'**
  String get syncStatusPending;

  /// No description provided for @syncStatusSkipped.
  ///
  /// In ru, this message translates to:
  /// **'Пропущено'**
  String get syncStatusSkipped;

  /// No description provided for @syncTypeMorning.
  ///
  /// In ru, this message translates to:
  /// **'Утром'**
  String get syncTypeMorning;

  /// No description provided for @syncTypeAfternoon.
  ///
  /// In ru, this message translates to:
  /// **'Днём'**
  String get syncTypeAfternoon;

  /// No description provided for @syncTypeEvening.
  ///
  /// In ru, this message translates to:
  /// **'Вечером'**
  String get syncTypeEvening;

  /// No description provided for @syncTypeTimed.
  ///
  /// In ru, this message translates to:
  /// **'По времени'**
  String get syncTypeTimed;

  /// No description provided for @syncTypeFile.
  ///
  /// In ru, this message translates to:
  /// **'Файл'**
  String get syncTypeFile;

  /// No description provided for @syncTypeLink.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка'**
  String get syncTypeLink;

  /// No description provided for @syncTypeGroup.
  ///
  /// In ru, this message translates to:
  /// **'Группа'**
  String get syncTypeGroup;

  /// No description provided for @syncYes.
  ///
  /// In ru, this message translates to:
  /// **'Да'**
  String get syncYes;

  /// No description provided for @syncNo.
  ///
  /// In ru, this message translates to:
  /// **'Нет'**
  String get syncNo;

  /// No description provided for @syncBoardProperties.
  ///
  /// In ru, this message translates to:
  /// **'Свойства доски'**
  String get syncBoardProperties;

  /// No description provided for @syncOnBoard.
  ///
  /// In ru, this message translates to:
  /// **'Наличие на доске'**
  String get syncOnBoard;

  /// No description provided for @syncAbsent.
  ///
  /// In ru, this message translates to:
  /// **'Отсутствует'**
  String get syncAbsent;

  /// No description provided for @syncPresent.
  ///
  /// In ru, this message translates to:
  /// **'Есть'**
  String get syncPresent;

  /// No description provided for @syncCardOrder.
  ///
  /// In ru, this message translates to:
  /// **'Порядок карточек'**
  String get syncCardOrder;

  /// No description provided for @syncEdgeOrder.
  ///
  /// In ru, this message translates to:
  /// **'Порядок связей'**
  String get syncEdgeOrder;

  /// No description provided for @syncOwnerDeviceDecides.
  ///
  /// In ru, this message translates to:
  /// **'Конфликты решает «{name}».'**
  String syncOwnerDeviceDecides(String name);

  /// No description provided for @syncConflictingRecordCount.
  ///
  /// In ru, this message translates to:
  /// **'Записей с конфликтом: {count}'**
  String syncConflictingRecordCount(int count);

  /// No description provided for @syncChangedFieldCount.
  ///
  /// In ru, this message translates to:
  /// **'Изменённых полей: {count}'**
  String syncChangedFieldCount(int count);

  /// No description provided for @syncChooseVersion.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать версию: {name}'**
  String syncChooseVersion(String name);

  /// No description provided for @syncOtherDevice.
  ///
  /// In ru, this message translates to:
  /// **'Другое устройство'**
  String get syncOtherDevice;

  /// No description provided for @syncOwnerDecides.
  ///
  /// In ru, this message translates to:
  /// **'Конфликты решает устройство, начавшее обмен.'**
  String get syncOwnerDecides;

  /// No description provided for @syncResolutionPendingDelivery.
  ///
  /// In ru, this message translates to:
  /// **'Решение ожидает передачи'**
  String get syncResolutionPendingDelivery;

  /// No description provided for @syncNoConflicts.
  ///
  /// In ru, this message translates to:
  /// **'Конфликтов нет.'**
  String get syncNoConflicts;

  /// No description provided for @syncVersionsMatch.
  ///
  /// In ru, this message translates to:
  /// **'Содержимое версий совпадает.'**
  String get syncVersionsMatch;

  /// No description provided for @syncBackToSync.
  ///
  /// In ru, this message translates to:
  /// **'Назад к синхронизации'**
  String get syncBackToSync;

  /// No description provided for @syncConflictResolution.
  ///
  /// In ru, this message translates to:
  /// **'Разрешение конфликтов синхронизации'**
  String get syncConflictResolution;

  /// No description provided for @syncChanged.
  ///
  /// In ru, this message translates to:
  /// **'Изменено'**
  String get syncChanged;

  /// No description provided for @syncRefreshConflicts.
  ///
  /// In ru, this message translates to:
  /// **'Обновить список конфликтов'**
  String get syncRefreshConflicts;

  /// No description provided for @syncOnlyDifferences.
  ///
  /// In ru, this message translates to:
  /// **'Только различия'**
  String get syncOnlyDifferences;

  /// No description provided for @syncChooseChangedValues.
  ///
  /// In ru, this message translates to:
  /// **'Выберите значение в каждой изменённой строке.'**
  String get syncChooseChangedValues;

  /// No description provided for @syncConflictingRecords.
  ///
  /// In ru, this message translates to:
  /// **'Записи с конфликтами'**
  String get syncConflictingRecords;

  /// No description provided for @syncChangedFieldsPrefix.
  ///
  /// In ru, this message translates to:
  /// **'Изменены поля: '**
  String get syncChangedFieldsPrefix;

  /// No description provided for @syncOnlyConfirmDeletion.
  ///
  /// In ru, this message translates to:
  /// **'Для этой записи доступно подтверждение удаления.'**
  String get syncOnlyConfirmDeletion;

  /// No description provided for @syncSaveMerge.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить объединение'**
  String get syncSaveMerge;

  /// No description provided for @syncMergeManually.
  ///
  /// In ru, this message translates to:
  /// **'Объединить вручную'**
  String get syncMergeManually;

  /// No description provided for @syncNoteMergeHelp.
  ///
  /// In ru, this message translates to:
  /// **'Выберите строки с каждого устройства. Можно оставить строки обеих версий, убрать фрагмент или отредактировать результат перед сохранением.'**
  String get syncNoteMergeHelp;

  /// No description provided for @syncMergeCommonLines.
  ///
  /// In ru, this message translates to:
  /// **'Общие строки сохраняются автоматически.'**
  String get syncMergeCommonLines;

  /// No description provided for @syncMergeResult.
  ///
  /// In ru, this message translates to:
  /// **'Итоговая заметка'**
  String get syncMergeResult;

  /// No description provided for @syncMergeEmptyLine.
  ///
  /// In ru, this message translates to:
  /// **'Пустая строка'**
  String get syncMergeEmptyLine;

  /// No description provided for @syncMergeFragment.
  ///
  /// In ru, this message translates to:
  /// **'Фрагмент {number}'**
  String syncMergeFragment(int number);

  /// No description provided for @syncMergeUseFragment.
  ///
  /// In ru, this message translates to:
  /// **'Взять из «{name}»'**
  String syncMergeUseFragment(String name);

  /// No description provided for @syncMergeSkipFragment.
  ///
  /// In ru, this message translates to:
  /// **'Убрать фрагмент'**
  String get syncMergeSkipFragment;

  /// No description provided for @syncMergeEditedHelp.
  ///
  /// In ru, this message translates to:
  /// **'В итоговом тексте есть ручные правки. Сбросьте их, чтобы вернуться к выбору строк.'**
  String get syncMergeEditedHelp;

  /// No description provided for @syncMergeResetEdits.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить правки результата'**
  String get syncMergeResetEdits;

  /// No description provided for @syncMergeAcceptLeft.
  ///
  /// In ru, this message translates to:
  /// **'Принять всё слева'**
  String get syncMergeAcceptLeft;

  /// No description provided for @syncMergeAcceptRight.
  ///
  /// In ru, this message translates to:
  /// **'Принять всё справа'**
  String get syncMergeAcceptRight;

  /// No description provided for @syncMergeAutomatic.
  ///
  /// In ru, this message translates to:
  /// **'Автообъединение'**
  String get syncMergeAutomatic;

  /// No description provided for @syncMergeAutoHelp.
  ///
  /// In ru, this message translates to:
  /// **'Применить независимые правки относительно общей версии. Пересекающиеся изменения выберите вручную.'**
  String get syncMergeAutoHelp;

  /// No description provided for @syncMergeNoBase.
  ///
  /// In ru, this message translates to:
  /// **'Для автообъединения нужна общая версия в истории синхронизации.'**
  String get syncMergeNoBase;

  /// No description provided for @syncMergeSearch.
  ///
  /// In ru, this message translates to:
  /// **'Найти в заметке…'**
  String get syncMergeSearch;

  /// No description provided for @syncMergeDisplay.
  ///
  /// In ru, this message translates to:
  /// **'Вид сравнения'**
  String get syncMergeDisplay;

  /// No description provided for @syncMergeLineNumbers.
  ///
  /// In ru, this message translates to:
  /// **'Номера строк'**
  String get syncMergeLineNumbers;

  /// No description provided for @syncMergeBoth.
  ///
  /// In ru, this message translates to:
  /// **'Оставить обе строки'**
  String get syncMergeBoth;

  /// No description provided for @syncMergeChooseLine.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать версию строки'**
  String get syncMergeChooseLine;

  /// No description provided for @syncMergeFromVersion.
  ///
  /// In ru, this message translates to:
  /// **'из {name}'**
  String syncMergeFromVersion(String name);

  /// No description provided for @syncMergeCombined.
  ///
  /// In ru, this message translates to:
  /// **'Объединено'**
  String get syncMergeCombined;

  /// No description provided for @syncMergeVersion.
  ///
  /// In ru, this message translates to:
  /// **'Версия {name}'**
  String syncMergeVersion(String name);

  /// No description provided for @syncMergeLineCount.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, =0{0 строк} one{{count} строка} few{{count} строки} many{{count} строк} other{{count} строки}}'**
  String syncMergeLineCount(int count);

  /// No description provided for @syncMergeReady.
  ///
  /// In ru, this message translates to:
  /// **'Готово к сохранению'**
  String get syncMergeReady;

  /// No description provided for @syncMergePreview.
  ///
  /// In ru, this message translates to:
  /// **'Предпросмотр'**
  String get syncMergePreview;

  /// No description provided for @syncMergeEditResult.
  ///
  /// In ru, this message translates to:
  /// **'Редактировать итоговую заметку'**
  String get syncMergeEditResult;

  /// No description provided for @syncDiffTitle.
  ///
  /// In ru, this message translates to:
  /// **'Конфликт синхронизации'**
  String get syncDiffTitle;

  /// No description provided for @syncDiffAllLeft.
  ///
  /// In ru, this message translates to:
  /// **'Всё слева'**
  String get syncDiffAllLeft;

  /// No description provided for @syncDiffAllRight.
  ///
  /// In ru, this message translates to:
  /// **'Всё справа'**
  String get syncDiffAllRight;

  /// No description provided for @syncDiffConflicts.
  ///
  /// In ru, this message translates to:
  /// **'Конфликты'**
  String get syncDiffConflicts;

  /// No description provided for @syncDiffSearch.
  ///
  /// In ru, this message translates to:
  /// **'Поиск по тексту'**
  String get syncDiffSearch;

  /// No description provided for @syncDiffRemaining.
  ///
  /// In ru, this message translates to:
  /// **'{pending} из {total} осталось'**
  String syncDiffRemaining(int pending, int total);

  /// No description provided for @syncDiffResolved.
  ///
  /// In ru, this message translates to:
  /// **'Решено {resolved} из {total} конфликтов'**
  String syncDiffResolved(int resolved, int total);

  /// No description provided for @syncDiffAllResolved.
  ///
  /// In ru, this message translates to:
  /// **'Все конфликты решены'**
  String get syncDiffAllResolved;

  /// No description provided for @syncDiffUnresolved.
  ///
  /// In ru, this message translates to:
  /// **'Решение не выбрано'**
  String get syncDiffUnresolved;

  /// No description provided for @syncDiffUnresolvedRow.
  ///
  /// In ru, this message translates to:
  /// **'Не выбрана версия'**
  String get syncDiffUnresolvedRow;

  /// No description provided for @syncDiffCycleHint.
  ///
  /// In ru, this message translates to:
  /// **'Строка {number}: {state}. Нажмите, чтобы сменить решение'**
  String syncDiffCycleHint(int number, String state);

  /// No description provided for @syncDiffClickHint.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите на значок, чтобы сменить решение'**
  String get syncDiffClickHint;

  /// No description provided for @syncDiffNoResults.
  ///
  /// In ru, this message translates to:
  /// **'Нет подходящих строк'**
  String get syncDiffNoResults;

  /// No description provided for @syncDiffDraft.
  ///
  /// In ru, this message translates to:
  /// **'Черновик'**
  String get syncDiffDraft;

  /// No description provided for @syncDiffApply.
  ///
  /// In ru, this message translates to:
  /// **'Применить'**
  String get syncDiffApply;

  /// No description provided for @syncDiffDraftSaved.
  ///
  /// In ru, this message translates to:
  /// **'Черновик слияния сохранён на этом устройстве'**
  String get syncDiffDraftSaved;

  /// No description provided for @syncDiffDraftFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить или открыть черновик слияния'**
  String get syncDiffDraftFailed;

  /// No description provided for @syncDiffDiscardTitle.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить правки результата?'**
  String get syncDiffDiscardTitle;

  /// No description provided for @syncDiffDiscardBody.
  ///
  /// In ru, this message translates to:
  /// **'Изменение решения для строки заменит текст, который вы отредактировали вручную.'**
  String get syncDiffDiscardBody;

  /// No description provided for @syncConfirmDeletion.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердить удаление'**
  String get syncConfirmDeletion;

  /// No description provided for @syncConfirmVersion.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердить версию'**
  String get syncConfirmVersion;

  /// No description provided for @syncLocalVersion.
  ///
  /// In ru, this message translates to:
  /// **'Локальная версия'**
  String get syncLocalVersion;

  /// No description provided for @syncRemoteVersion.
  ///
  /// In ru, this message translates to:
  /// **'Удалённая версия'**
  String get syncRemoteVersion;

  /// No description provided for @syncEmptyValue.
  ///
  /// In ru, this message translates to:
  /// **'Пусто'**
  String get syncEmptyValue;

  /// No description provided for @syncShowFullText.
  ///
  /// In ru, this message translates to:
  /// **'Показать целиком'**
  String get syncShowFullText;

  /// No description provided for @syncFailureMissingLocalIp.
  ///
  /// In ru, this message translates to:
  /// **'Укажите IP этого устройства. Выберите адрес Wi-Fi или Ethernet.'**
  String get syncFailureMissingLocalIp;

  /// No description provided for @syncFailureInvalidLocalIp.
  ///
  /// In ru, this message translates to:
  /// **'Выберите локальный IP-адрес этого устройства.'**
  String get syncFailureInvalidLocalIp;

  /// No description provided for @syncFailureMissingPeerIp.
  ///
  /// In ru, this message translates to:
  /// **'Не указан IP второго устройства. Укажите его в Pulse и создайте новое приглашение.'**
  String get syncFailureMissingPeerIp;

  /// No description provided for @syncFailureInvalidEndpoint.
  ///
  /// In ru, this message translates to:
  /// **'Нужен HTTPS-адрес устройства в локальной сети.'**
  String get syncFailureInvalidEndpoint;

  /// No description provided for @syncFailureStopped.
  ///
  /// In ru, this message translates to:
  /// **'Синхронизация остановлена.'**
  String get syncFailureStopped;

  /// No description provided for @syncFailureBusy.
  ///
  /// In ru, this message translates to:
  /// **'Дождитесь завершения текущего обмена.'**
  String get syncFailureBusy;

  /// No description provided for @syncFailureExchangeFailed.
  ///
  /// In ru, this message translates to:
  /// **'Обмен не завершён. Проверьте адрес, соединение и доверие устройства.'**
  String get syncFailureExchangeFailed;

  /// No description provided for @syncFailureSecretStorageUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть защищённое хранилище. Сетевой обмен отключён.'**
  String get syncFailureSecretStorageUnavailable;

  /// No description provided for @syncFailureRestoreReceiveFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось восстановить приём по локальной сети.'**
  String get syncFailureRestoreReceiveFailed;

  /// No description provided for @syncFailureDeviceKeyMismatch.
  ///
  /// In ru, this message translates to:
  /// **'Ключ устройства не соответствует базе. Требуется повторная настройка.'**
  String get syncFailureDeviceKeyMismatch;

  /// No description provided for @syncFailureAcceptFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось принять соединение.'**
  String get syncFailureAcceptFailed;

  /// No description provided for @syncFailureInvitationClosed.
  ///
  /// In ru, this message translates to:
  /// **'Приглашение закрыто.'**
  String get syncFailureInvitationClosed;

  /// No description provided for @syncFailureCreateSpaceFirst.
  ///
  /// In ru, this message translates to:
  /// **'Сначала создайте пространство синхронизации.'**
  String get syncFailureCreateSpaceFirst;

  /// No description provided for @syncFailureDecidePendingPairing.
  ///
  /// In ru, this message translates to:
  /// **'Сначала подтвердите или отклоните запрос устройства.'**
  String get syncFailureDecidePendingPairing;

  /// No description provided for @syncFailureAlreadyPaired.
  ///
  /// In ru, this message translates to:
  /// **'Это устройство уже подключено.'**
  String get syncFailureAlreadyPaired;

  /// No description provided for @syncFailureNearbyDeviceGone.
  ///
  /// In ru, this message translates to:
  /// **'Устройство исчезло с радара. Откройте на нём окно синхронизации или используйте QR.'**
  String get syncFailureNearbyDeviceGone;

  /// No description provided for @syncFailureInvalidInvitation.
  ///
  /// In ru, this message translates to:
  /// **'Приглашение истекло или не поддерживается.'**
  String get syncFailureInvalidInvitation;

  /// No description provided for @syncFailureUpdateBothDevices.
  ///
  /// In ru, this message translates to:
  /// **'Обновите Pulse на обоих устройствах для сопряжения.'**
  String get syncFailureUpdateBothDevices;

  /// No description provided for @syncFailureBelongsToAnotherSpace.
  ///
  /// In ru, this message translates to:
  /// **'Устройство уже принадлежит другому пространству. Данные не изменены.'**
  String get syncFailureBelongsToAnotherSpace;

  /// No description provided for @syncFailureRequiresEmptyDatabase.
  ///
  /// In ru, this message translates to:
  /// **'Для подключения нужна пустая база. Существующие данные не изменены.'**
  String get syncFailureRequiresEmptyDatabase;

  /// No description provided for @syncFailureCannotPairWithSelf.
  ///
  /// In ru, this message translates to:
  /// **'Нельзя подключить устройство к самому себе.'**
  String get syncFailureCannotPairWithSelf;

  /// No description provided for @syncFailureConfirmationExpired.
  ///
  /// In ru, this message translates to:
  /// **'Подтверждение истекло. Создайте новое приглашение.'**
  String get syncFailureConfirmationExpired;

  /// No description provided for @syncFailurePairingCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Сопряжение отменено.'**
  String get syncFailurePairingCancelled;

  /// No description provided for @syncFailureRequestClosed.
  ///
  /// In ru, this message translates to:
  /// **'Запрос уже закрыт.'**
  String get syncFailureRequestClosed;

  /// No description provided for @syncFailurePairingDidNotComplete.
  ///
  /// In ru, this message translates to:
  /// **'Второе устройство не завершило подключение. Создайте новое приглашение.'**
  String get syncFailurePairingDidNotComplete;

  /// No description provided for @syncFailurePairingDeclined.
  ///
  /// In ru, this message translates to:
  /// **'Подключение отклонено.'**
  String get syncFailurePairingDeclined;

  /// No description provided for @syncFailureAccessRevoked.
  ///
  /// In ru, this message translates to:
  /// **'Доступ устройства отозван.'**
  String get syncFailureAccessRevoked;

  /// No description provided for @syncFailureDeviceNotPaired.
  ///
  /// In ru, this message translates to:
  /// **'Устройство не подключено.'**
  String get syncFailureDeviceNotPaired;

  /// No description provided for @syncFailureFinishSpaceSetup.
  ///
  /// In ru, this message translates to:
  /// **'Сначала завершите подключение пространства.'**
  String get syncFailureFinishSpaceSetup;

  /// No description provided for @syncFailureAccessNotConfirmed.
  ///
  /// In ru, this message translates to:
  /// **'Второе устройство не подтвердило доступ. Выполните сопряжение заново.'**
  String get syncFailureAccessNotConfirmed;

  /// No description provided for @syncFailureConflictOwnerOnly.
  ///
  /// In ru, this message translates to:
  /// **'Этот конфликт решает устройство, начавшее обмен.'**
  String get syncFailureConflictOwnerOnly;

  /// No description provided for @syncFailureCertificateChanged.
  ///
  /// In ru, this message translates to:
  /// **'Сертификат устройства изменился.'**
  String get syncFailureCertificateChanged;

  /// No description provided for @syncFailurePeerBusy.
  ///
  /// In ru, this message translates to:
  /// **'На втором устройстве уже идёт обмен.'**
  String get syncFailurePeerBusy;

  /// No description provided for @syncFailurePeerStorageFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось прочитать или сохранить заметки или Canvas на втором устройстве.'**
  String get syncFailurePeerStorageFailed;

  /// No description provided for @syncFailureRequestDenied.
  ///
  /// In ru, this message translates to:
  /// **'Устройство отклонило запрос. Проверьте приглашение и доступ.'**
  String get syncFailureRequestDenied;

  /// No description provided for @syncFailureSpaceNotSet.
  ///
  /// In ru, this message translates to:
  /// **'Пространство не настроено.'**
  String get syncFailureSpaceNotSet;

  /// No description provided for @syncFailureInvitationUsed.
  ///
  /// In ru, this message translates to:
  /// **'Приглашение истекло или уже использовано.'**
  String get syncFailureInvitationUsed;

  /// No description provided for @syncFailureNotAuthorized.
  ///
  /// In ru, this message translates to:
  /// **'Устройство не авторизовано.'**
  String get syncFailureNotAuthorized;

  /// No description provided for @syncFailureDifferentSpaces.
  ///
  /// In ru, this message translates to:
  /// **'Устройства принадлежат разным пространствам.'**
  String get syncFailureDifferentSpaces;

  /// No description provided for @syncFailureMatchVersions.
  ///
  /// In ru, this message translates to:
  /// **'Установите одинаковую версию Pulse на обоих устройствах.'**
  String get syncFailureMatchVersions;

  /// No description provided for @syncFailureNoUniqueCanvasIds.
  ///
  /// In ru, this message translates to:
  /// **'Canvas содержит карточки или связи без уникальных ID.'**
  String get syncFailureNoUniqueCanvasIds;

  /// No description provided for @syncFailureMissingLinkedCard.
  ///
  /// In ru, this message translates to:
  /// **'На доске есть связь с отсутствующей карточкой. Включите карточку или уберите связь.'**
  String get syncFailureMissingLinkedCard;

  /// No description provided for @syncFailureRecordIdChanged.
  ///
  /// In ru, this message translates to:
  /// **'Выбранные поля меняют идентификатор записи.'**
  String get syncFailureRecordIdChanged;

  /// No description provided for @syncFailureSaveReceiveFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить настройки приёма.'**
  String get syncFailureSaveReceiveFailed;

  /// No description provided for @syncFailureUnreachable.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось подключиться к {endpoint}. Проверьте адрес, приём в Pulse и доступ к локальной сети в VPN.'**
  String syncFailureUnreachable(String endpoint);

  /// No description provided for @syncFailureTimeout.
  ///
  /// In ru, this message translates to:
  /// **'Устройство {endpoint} не ответило вовремя. Проверьте приём в Pulse и доступ к локальной сети в VPN.'**
  String syncFailureTimeout(String endpoint);

  /// No description provided for @syncFailureConflictChanged.
  ///
  /// In ru, this message translates to:
  /// **'Запись изменилась. Откройте конфликт заново.'**
  String get syncFailureConflictChanged;

  /// No description provided for @syncFailureNoteTooLarge.
  ///
  /// In ru, this message translates to:
  /// **'Одна из Markdown-заметок превышает лимит синхронизации в 1 МБ.'**
  String get syncFailureNoteTooLarge;

  /// No description provided for @syncFailureNotesDifferOnlyByCase.
  ///
  /// In ru, this message translates to:
  /// **'В папке Notes есть имена, различающиеся только регистром.'**
  String get syncFailureNotesDifferOnlyByCase;

  /// No description provided for @syncFailureNotesFolderChanged.
  ///
  /// In ru, this message translates to:
  /// **'Папка Notes недоступна или её содержимое изменилось. Повторите обмен.'**
  String get syncFailureNotesFolderChanged;

  /// No description provided for @syncFailureCannotMergeVersions.
  ///
  /// In ru, this message translates to:
  /// **'Эти версии нельзя объединить. Обновите список конфликтов.'**
  String get syncFailureCannotMergeVersions;

  /// No description provided for @syncFailureBoardChanged.
  ///
  /// In ru, this message translates to:
  /// **'Canvas изменился во время обмена. Повторите синхронизацию.'**
  String get syncFailureBoardChanged;

  /// No description provided for @syncFailureCanvasTooLarge.
  ///
  /// In ru, this message translates to:
  /// **'Файл Canvas превышает лимит синхронизации в 1 МиБ.'**
  String get syncFailureCanvasTooLarge;

  /// No description provided for @syncFailureCanvasLinkFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось создать ссылку Canvas на файл в папке Notes.'**
  String get syncFailureCanvasLinkFailed;

  /// No description provided for @syncFailureCanvasFileUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Путь к файлу карточки Canvas недоступен на этом устройстве.'**
  String get syncFailureCanvasFileUnavailable;

  /// No description provided for @syncActionFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось завершить действие. Данные сохранены локально.'**
  String get syncActionFailed;

  /// No description provided for @syncExchangeActionFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось завершить обмен.'**
  String get syncExchangeActionFailed;

  /// No description provided for @syncReceiveChangeFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось изменить приём по локальной сети.'**
  String get syncReceiveChangeFailed;

  /// No description provided for @syncPairRequestFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось запросить сопряжение.'**
  String get syncPairRequestFailed;

  /// No description provided for @syncCreateQrFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось создать QR сопряжения.'**
  String get syncCreateQrFailed;

  /// No description provided for @syncPairQrFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось подключиться по QR.'**
  String get syncPairQrFailed;

  /// No description provided for @syncReceiveIpChangeFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось изменить IP для приёма.'**
  String get syncReceiveIpChangeFailed;

  /// No description provided for @syncConfirmPairingFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось подтвердить сопряжение.'**
  String get syncConfirmPairingFailed;

  /// No description provided for @syncLoadConflictsFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить конфликты.'**
  String get syncLoadConflictsFailed;

  /// No description provided for @syncApplyVersionFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось применить версию.'**
  String get syncApplyVersionFailed;

  /// No description provided for @syncSaveChoicesFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить выбранные значения. Проверьте связи и даты или обновите список конфликтов.'**
  String get syncSaveChoicesFailed;

  /// No description provided for @syncChoicesInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Выбранные значения несовместимы. Проверьте даты, связи и типы карточек.'**
  String get syncChoicesInvalid;

  /// No description provided for @workLogRemove.
  ///
  /// In ru, this message translates to:
  /// **'Удалить ворклог'**
  String get workLogRemove;

  /// No description provided for @workLogUnderMinute.
  ///
  /// In ru, this message translates to:
  /// **'< 1 мин'**
  String get workLogUnderMinute;

  /// No description provided for @workLogCount.
  ///
  /// In ru, this message translates to:
  /// **'Ворклоги · {count}'**
  String workLogCount(int count);

  /// No description provided for @workLogToday.
  ///
  /// In ru, this message translates to:
  /// **'Сегодня: {duration}'**
  String workLogToday(String duration);

  /// No description provided for @workLogShowMore.
  ///
  /// In ru, this message translates to:
  /// **'Показать ещё ({count})'**
  String workLogShowMore(int count);

  /// No description provided for @workLogDateLabel.
  ///
  /// In ru, this message translates to:
  /// **'Дата: {date}, {time}'**
  String workLogDateLabel(String date, String time);

  /// No description provided for @workLogStartTime.
  ///
  /// In ru, this message translates to:
  /// **'Начало: {time}'**
  String workLogStartTime(String time);

  /// No description provided for @workLogEndTime.
  ///
  /// In ru, this message translates to:
  /// **'Конец: {time}'**
  String workLogEndTime(String time);

  /// No description provided for @workLogTimePair.
  ///
  /// In ru, this message translates to:
  /// **'Укажите начало и конец или уберите время.'**
  String get workLogTimePair;

  /// No description provided for @workLogSaveFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить запись. Попробуйте ещё раз.'**
  String get workLogSaveFailed;

  /// No description provided for @taskAttachExistingFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось привязать задачу. Проверьте связь и повторите попытку.'**
  String get taskAttachExistingFailed;

  /// No description provided for @workLogsLoadFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить ворклоги'**
  String get workLogsLoadFailed;

  /// No description provided for @yesterday.
  ///
  /// In ru, this message translates to:
  /// **'Вчера'**
  String get yesterday;

  /// No description provided for @workLogNoDescription.
  ///
  /// In ru, this message translates to:
  /// **'Без описания'**
  String get workLogNoDescription;

  /// No description provided for @workLogs.
  ///
  /// In ru, this message translates to:
  /// **'Ворклоги'**
  String get workLogs;

  /// No description provided for @workLogNoTime.
  ///
  /// In ru, this message translates to:
  /// **'Время не указано'**
  String get workLogNoTime;

  /// No description provided for @workLogUpdateFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить изменения.'**
  String get workLogUpdateFailed;

  /// No description provided for @workLogsHeading.
  ///
  /// In ru, this message translates to:
  /// **'Ворклоги (Этапы выполнения)'**
  String get workLogsHeading;

  /// No description provided for @workLogAdd.
  ///
  /// In ru, this message translates to:
  /// **'Добавить ворклог'**
  String get workLogAdd;

  /// No description provided for @workLogEdit.
  ///
  /// In ru, this message translates to:
  /// **'Редактировать ворклог'**
  String get workLogEdit;

  /// No description provided for @workLogsEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Нет ворклогов для этой задачи'**
  String get workLogsEmpty;

  /// No description provided for @workLogDescription.
  ///
  /// In ru, this message translates to:
  /// **'Описание этапа'**
  String get workLogDescription;

  /// No description provided for @workLogDescriptionHint.
  ///
  /// In ru, this message translates to:
  /// **'Что было сделано...'**
  String get workLogDescriptionHint;

  /// No description provided for @workLogEnd.
  ///
  /// In ru, this message translates to:
  /// **'Конец'**
  String get workLogEnd;

  /// No description provided for @workLogWithoutTime.
  ///
  /// In ru, this message translates to:
  /// **'Без времени'**
  String get workLogWithoutTime;

  /// No description provided for @taskPrevious.
  ///
  /// In ru, this message translates to:
  /// **'Предыдущая задача'**
  String get taskPrevious;

  /// No description provided for @taskNext.
  ///
  /// In ru, this message translates to:
  /// **'Следующая задача'**
  String get taskNext;

  /// No description provided for @taskLinks.
  ///
  /// In ru, this message translates to:
  /// **'Связанные задачи'**
  String get taskLinks;

  /// No description provided for @taskSequence.
  ///
  /// In ru, this message translates to:
  /// **'Последовательность выполнения'**
  String get taskSequence;

  /// No description provided for @taskAddPrevious.
  ///
  /// In ru, this message translates to:
  /// **'Добавить предыдущую задачу'**
  String get taskAddPrevious;

  /// No description provided for @taskCurrent.
  ///
  /// In ru, this message translates to:
  /// **'Текущая задача'**
  String get taskCurrent;

  /// No description provided for @taskNoLink.
  ///
  /// In ru, this message translates to:
  /// **'Без связи'**
  String get taskNoLink;

  /// No description provided for @taskUnlink.
  ///
  /// In ru, this message translates to:
  /// **'Убрать связь'**
  String get taskUnlink;

  /// No description provided for @taskUnlinkFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось убрать связь.'**
  String get taskUnlinkFailed;

  /// No description provided for @taskNoLinkCandidates.
  ///
  /// In ru, this message translates to:
  /// **'Нет доступных задач'**
  String get taskNoLinkCandidates;

  /// No description provided for @taskLinkChangeFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось изменить связь. Откройте список задач заново.'**
  String get taskLinkChangeFailed;

  /// No description provided for @taskPickerSearch.
  ///
  /// In ru, this message translates to:
  /// **'Поиск по названию…'**
  String get taskPickerSearch;

  /// No description provided for @taskPickerLinkExisting.
  ///
  /// In ru, this message translates to:
  /// **'Связать с существующей задачей'**
  String get taskPickerLinkExisting;

  /// No description provided for @taskPickerSearchOrCreate.
  ///
  /// In ru, this message translates to:
  /// **'Найти или создать задачу…'**
  String get taskPickerSearchOrCreate;

  /// No description provided for @taskPickerCreate.
  ///
  /// In ru, this message translates to:
  /// **'Создать «{title}»'**
  String taskPickerCreate(String title);

  /// No description provided for @taskAttachExistingSubtask.
  ///
  /// In ru, this message translates to:
  /// **'Добавить существующую подзадачу'**
  String get taskAttachExistingSubtask;

  /// No description provided for @taskAttachExisting.
  ///
  /// In ru, this message translates to:
  /// **'Добавить существующую задачу'**
  String get taskAttachExisting;

  /// No description provided for @taskNoSubtaskCandidates.
  ///
  /// In ru, this message translates to:
  /// **'Нет доступных задач для подзадачи'**
  String get taskNoSubtaskCandidates;

  /// No description provided for @taskNoUnassignedToAttach.
  ///
  /// In ru, this message translates to:
  /// **'Нет задач без проекта'**
  String get taskNoUnassignedToAttach;

  /// No description provided for @quickTaskSavedMany.
  ///
  /// In ru, this message translates to:
  /// **'Добавлено задач: {count}'**
  String quickTaskSavedMany(int count);

  /// No description provided for @quickTaskPartialSave.
  ///
  /// In ru, this message translates to:
  /// **'Сохранено: {count}. В заметке остались задачи для повторной попытки.'**
  String quickTaskPartialSave(int count);

  /// No description provided for @quickTaskDraftCount.
  ///
  /// In ru, this message translates to:
  /// **'Черновики задач · {count}'**
  String quickTaskDraftCount(int count);

  /// No description provided for @quickTaskUnknownProject.
  ///
  /// In ru, this message translates to:
  /// **'Проект «{name}» не найден. Выберите проект.'**
  String quickTaskUnknownProject(String name);

  /// No description provided for @quickTaskDuplicateProject.
  ///
  /// In ru, this message translates to:
  /// **'У нескольких проектов название «{name}». Выберите нужный.'**
  String quickTaskDuplicateProject(String name);

  /// No description provided for @quickTaskDeadlineOn.
  ///
  /// In ru, this message translates to:
  /// **'Дедлайн {date}'**
  String quickTaskDeadlineOn(String date);

  /// No description provided for @quickTaskStartAt.
  ///
  /// In ru, this message translates to:
  /// **'Начало · {time}'**
  String quickTaskStartAt(String time);

  /// No description provided for @quickTaskEndAt.
  ///
  /// In ru, this message translates to:
  /// **'Конец · {time}'**
  String quickTaskEndAt(String time);

  /// No description provided for @quickTaskDuplicateField.
  ///
  /// In ru, this message translates to:
  /// **'Для задачи указан один и тот же параметр несколько раз.'**
  String get quickTaskDuplicateField;

  /// No description provided for @quickTaskInvalidDate.
  ///
  /// In ru, this message translates to:
  /// **'Уточните дату задачи.'**
  String get quickTaskInvalidDate;

  /// No description provided for @quickTaskInvalidDeadline.
  ///
  /// In ru, this message translates to:
  /// **'Уточните дату дедлайна.'**
  String get quickTaskInvalidDeadline;

  /// No description provided for @quickTaskInvalidTime.
  ///
  /// In ru, this message translates to:
  /// **'Уточните время задачи.'**
  String get quickTaskInvalidTime;

  /// No description provided for @quickTaskMissingProjectName.
  ///
  /// In ru, this message translates to:
  /// **'Укажите название проекта.'**
  String get quickTaskMissingProjectName;

  /// No description provided for @quickTaskMissingTitle.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте название задачи.'**
  String get quickTaskMissingTitle;

  /// No description provided for @quickTaskSaveFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить задачи. Попробуйте ещё раз.'**
  String get quickTaskSaveFailed;

  /// No description provided for @quickTaskTitle.
  ///
  /// In ru, this message translates to:
  /// **'Быстрый ввод'**
  String get quickTaskTitle;

  /// No description provided for @quickTaskSavedOne.
  ///
  /// In ru, this message translates to:
  /// **'Задача создана'**
  String get quickTaskSavedOne;

  /// No description provided for @quickTaskDate.
  ///
  /// In ru, this message translates to:
  /// **'Дата задачи'**
  String get quickTaskDate;

  /// No description provided for @quickTaskLoadingProjects.
  ///
  /// In ru, this message translates to:
  /// **'Загружаем проекты…'**
  String get quickTaskLoadingProjects;

  /// No description provided for @quickTaskNoProjects.
  ///
  /// In ru, this message translates to:
  /// **'Пока нет проектов.'**
  String get quickTaskNoProjects;

  /// No description provided for @quickTaskExample.
  ///
  /// In ru, this message translates to:
  /// **'Завтра в 7 утра сделать дз, проект: Учёба'**
  String get quickTaskExample;

  /// No description provided for @quickTaskInputHelp.
  ///
  /// In ru, this message translates to:
  /// **'Плашки появляются после пробела. Новая строка — новая задача.'**
  String get quickTaskInputHelp;

  /// No description provided for @quickTaskAddOne.
  ///
  /// In ru, this message translates to:
  /// **'Добавить задачу'**
  String get quickTaskAddOne;

  /// No description provided for @quickTaskAddMany.
  ///
  /// In ru, this message translates to:
  /// **'Добавить задачи'**
  String get quickTaskAddMany;

  /// No description provided for @quickTaskEditTitle.
  ///
  /// In ru, this message translates to:
  /// **'Изменить название'**
  String get quickTaskEditTitle;

  /// No description provided for @quickTaskEditDate.
  ///
  /// In ru, this message translates to:
  /// **'Изменить дату'**
  String get quickTaskEditDate;

  /// No description provided for @quickTaskEditTime.
  ///
  /// In ru, this message translates to:
  /// **'Изменить время'**
  String get quickTaskEditTime;

  /// No description provided for @quickTaskEditDeadline.
  ///
  /// In ru, this message translates to:
  /// **'Изменить дедлайн'**
  String get quickTaskEditDeadline;

  /// No description provided for @quickTaskEditPriority.
  ///
  /// In ru, this message translates to:
  /// **'Изменить приоритет'**
  String get quickTaskEditPriority;

  /// No description provided for @quickTaskEditProject.
  ///
  /// In ru, this message translates to:
  /// **'Изменить проект'**
  String get quickTaskEditProject;

  /// No description provided for @quickTaskUntitled.
  ///
  /// In ru, this message translates to:
  /// **'Без названия'**
  String get quickTaskUntitled;

  /// No description provided for @quickTaskTimeLabel.
  ///
  /// In ru, this message translates to:
  /// **'Время'**
  String get quickTaskTimeLabel;

  /// No description provided for @quickTaskTime.
  ///
  /// In ru, this message translates to:
  /// **'Время задачи'**
  String get quickTaskTime;

  /// No description provided for @quickTaskAddEnd.
  ///
  /// In ru, this message translates to:
  /// **'Добавить окончание'**
  String get quickTaskAddEnd;

  /// No description provided for @quickTaskClearEnd.
  ///
  /// In ru, this message translates to:
  /// **'Убрать окончание'**
  String get quickTaskClearEnd;

  /// No description provided for @quickTaskTimeOrder.
  ///
  /// In ru, this message translates to:
  /// **'Окончание должно быть позже начала.'**
  String get quickTaskTimeOrder;

  /// No description provided for @clearTime.
  ///
  /// In ru, this message translates to:
  /// **'Убрать время'**
  String get clearTime;

  /// No description provided for @canvasPngFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сформировать PNG.'**
  String get canvasPngFailed;

  /// No description provided for @syncCancel.
  ///
  /// In ru, this message translates to:
  /// **'Прервать синхронизацию'**
  String get syncCancel;

  /// No description provided for @syncCancelling.
  ///
  /// In ru, this message translates to:
  /// **'Прерываем синхронизацию…'**
  String get syncCancelling;

  /// No description provided for @syncCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Синхронизация отменена'**
  String get syncCancelled;

  /// No description provided for @syncCancelFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось прервать синхронизацию. Повторите попытку.'**
  String get syncCancelFailed;

  /// No description provided for @projectStructure.
  ///
  /// In ru, this message translates to:
  /// **'Структура'**
  String get projectStructure;

  /// No description provided for @projectTypeLabel.
  ///
  /// In ru, this message translates to:
  /// **'Проект'**
  String get projectTypeLabel;

  /// No description provided for @projectProgressTitle.
  ///
  /// In ru, this message translates to:
  /// **'Прогресс проекта'**
  String get projectProgressTitle;

  /// No description provided for @projectTasksTotal.
  ///
  /// In ru, this message translates to:
  /// **'Всего задач'**
  String get projectTasksTotal;

  /// No description provided for @projectSubprojectsTotal.
  ///
  /// In ru, this message translates to:
  /// **'Подпроектов'**
  String get projectSubprojectsTotal;

  /// No description provided for @projectDeadlines.
  ///
  /// In ru, this message translates to:
  /// **'Дедлайны'**
  String get projectDeadlines;

  /// No description provided for @projectFilters.
  ///
  /// In ru, this message translates to:
  /// **'Фильтры'**
  String get projectFilters;

  /// No description provided for @projectSort.
  ///
  /// In ru, this message translates to:
  /// **'Сортировка'**
  String get projectSort;

  /// No description provided for @projectFilterCompletion.
  ///
  /// In ru, this message translates to:
  /// **'Выполнение'**
  String get projectFilterCompletion;

  /// No description provided for @projectFilterOpen.
  ///
  /// In ru, this message translates to:
  /// **'Незавершённые'**
  String get projectFilterOpen;

  /// No description provided for @projectFilterDeadline.
  ///
  /// In ru, this message translates to:
  /// **'Дедлайн'**
  String get projectFilterDeadline;

  /// No description provided for @projectFilterScheduled.
  ///
  /// In ru, this message translates to:
  /// **'С дедлайном'**
  String get projectFilterScheduled;

  /// No description provided for @projectFilterOverdue.
  ///
  /// In ru, this message translates to:
  /// **'Просроченные'**
  String get projectFilterOverdue;

  /// No description provided for @projectFilterNoDeadline.
  ///
  /// In ru, this message translates to:
  /// **'Без дедлайна'**
  String get projectFilterNoDeadline;

  /// No description provided for @projectSortOriginal.
  ///
  /// In ru, this message translates to:
  /// **'По умолчанию'**
  String get projectSortOriginal;

  /// No description provided for @projectSortDeadline.
  ///
  /// In ru, this message translates to:
  /// **'По дедлайну'**
  String get projectSortDeadline;

  /// No description provided for @projectSortProgress.
  ///
  /// In ru, this message translates to:
  /// **'По прогрессу'**
  String get projectSortProgress;

  /// No description provided for @newNotesFolder.
  ///
  /// In ru, this message translates to:
  /// **'Новая папка'**
  String get newNotesFolder;

  /// No description provided for @folderName.
  ///
  /// In ru, this message translates to:
  /// **'Название папки'**
  String get folderName;

  /// No description provided for @folderNameConflict.
  ///
  /// In ru, this message translates to:
  /// **'В этой папке уже есть файл или папка с таким названием.'**
  String get folderNameConflict;

  /// No description provided for @folderInvalidName.
  ///
  /// In ru, this message translates to:
  /// **'Укажите допустимое имя папки без пути и специальных символов.'**
  String get folderInvalidName;

  /// No description provided for @folderCreateError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось создать папку: {details}'**
  String folderCreateError(String details);

  /// No description provided for @moveNoteToFolder.
  ///
  /// In ru, this message translates to:
  /// **'Переместить в папку…'**
  String get moveNoteToFolder;

  /// No description provided for @noteMoveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось переместить заметку: {details}'**
  String noteMoveError(String details);

  /// No description provided for @notesRootFolder.
  ///
  /// In ru, this message translates to:
  /// **'Заметки'**
  String get notesRootFolder;

  /// No description provided for @emptyNotesFolder.
  ///
  /// In ru, this message translates to:
  /// **'Пустая папка'**
  String get emptyNotesFolder;

  /// No description provided for @folderNoteCount.
  ///
  /// In ru, this message translates to:
  /// **'Заметок: {count}'**
  String folderNoteCount(int count);

  /// No description provided for @folderChildCount.
  ///
  /// In ru, this message translates to:
  /// **'Папок: {count}'**
  String folderChildCount(int count);

  /// No description provided for @projectResources.
  ///
  /// In ru, this message translates to:
  /// **'Ресурсы'**
  String get projectResources;

  /// No description provided for @projectNoResources.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте файлы, заметки или канвасы проекта'**
  String get projectNoResources;

  /// No description provided for @resourceAddFile.
  ///
  /// In ru, this message translates to:
  /// **'Добавить файл'**
  String get resourceAddFile;

  /// No description provided for @resourceLinkExisting.
  ///
  /// In ru, this message translates to:
  /// **'Привязать ресурс'**
  String get resourceLinkExisting;

  /// No description provided for @resourceCreateCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Создать канвас проекта'**
  String get resourceCreateCanvas;

  /// No description provided for @resourceExtendCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Дополнить из проекта'**
  String get resourceExtendCanvas;

  /// No description provided for @resourceDetach.
  ///
  /// In ru, this message translates to:
  /// **'Отвязать от проекта'**
  String get resourceDetach;

  /// No description provided for @resourceCopy.
  ///
  /// In ru, this message translates to:
  /// **'Создать копию'**
  String get resourceCopy;

  /// No description provided for @resourceUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Источник недоступен'**
  String get resourceUnavailable;

  /// No description provided for @resourceOpenExternal.
  ///
  /// In ru, this message translates to:
  /// **'Открыть файл'**
  String get resourceOpenExternal;

  /// No description provided for @resourceSearch.
  ///
  /// In ru, this message translates to:
  /// **'Поиск ресурсов...'**
  String get resourceSearch;

  /// No description provided for @resourceAll.
  ///
  /// In ru, this message translates to:
  /// **'Все ресурсы'**
  String get resourceAll;

  /// No description provided for @resourceCategoryNotes.
  ///
  /// In ru, this message translates to:
  /// **'Заметки'**
  String get resourceCategoryNotes;

  /// No description provided for @resourceCategoryCanvases.
  ///
  /// In ru, this message translates to:
  /// **'Канвасы / Графы'**
  String get resourceCategoryCanvases;

  /// No description provided for @resourceCategoryImages.
  ///
  /// In ru, this message translates to:
  /// **'Изображения'**
  String get resourceCategoryImages;

  /// No description provided for @resourceCategoryTables.
  ///
  /// In ru, this message translates to:
  /// **'Таблицы'**
  String get resourceCategoryTables;

  /// No description provided for @resourceCategoryDocuments.
  ///
  /// In ru, this message translates to:
  /// **'Документы (PDF)'**
  String get resourceCategoryDocuments;

  /// No description provided for @resourceCategoryOther.
  ///
  /// In ru, this message translates to:
  /// **'Другое'**
  String get resourceCategoryOther;

  /// No description provided for @resourceSortUpdated.
  ///
  /// In ru, this message translates to:
  /// **'Изменено ↓'**
  String get resourceSortUpdated;

  /// No description provided for @resourceSortName.
  ///
  /// In ru, this message translates to:
  /// **'Название'**
  String get resourceSortName;

  /// No description provided for @resourceSortType.
  ///
  /// In ru, this message translates to:
  /// **'Тип'**
  String get resourceSortType;

  /// No description provided for @resourceSort.
  ///
  /// In ru, this message translates to:
  /// **'Сортировка ресурсов'**
  String get resourceSort;

  /// No description provided for @resourceGridView.
  ///
  /// In ru, this message translates to:
  /// **'Сетка'**
  String get resourceGridView;

  /// No description provided for @resourceListView.
  ///
  /// In ru, this message translates to:
  /// **'Список'**
  String get resourceListView;

  /// No description provided for @resourceNewNote.
  ///
  /// In ru, this message translates to:
  /// **'Новая заметка'**
  String get resourceNewNote;

  /// No description provided for @resourceNoteTitle.
  ///
  /// In ru, this message translates to:
  /// **'Название заметки'**
  String get resourceNoteTitle;

  /// No description provided for @resourceNewCanvas.
  ///
  /// In ru, this message translates to:
  /// **'Новый канвас'**
  String get resourceNewCanvas;

  /// No description provided for @resourceAddImage.
  ///
  /// In ru, this message translates to:
  /// **'Добавить фото'**
  String get resourceAddImage;

  /// No description provided for @resourceAddTable.
  ///
  /// In ru, this message translates to:
  /// **'Добавить таблицу'**
  String get resourceAddTable;

  /// No description provided for @resourceUpload.
  ///
  /// In ru, this message translates to:
  /// **'Загрузить файл'**
  String get resourceUpload;

  /// No description provided for @resourcePinned.
  ///
  /// In ru, this message translates to:
  /// **'Закреплённые'**
  String get resourcePinned;

  /// No description provided for @resourcePin.
  ///
  /// In ru, this message translates to:
  /// **'Закрепить'**
  String get resourcePin;

  /// No description provided for @resourceUnpin.
  ///
  /// In ru, this message translates to:
  /// **'Открепить'**
  String get resourceUnpin;

  /// No description provided for @resourceNoMatches.
  ///
  /// In ru, this message translates to:
  /// **'По выбранным фильтрам ничего не найдено'**
  String get resourceNoMatches;

  /// No description provided for @resourceHideSidebar.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть категории ресурсов'**
  String get resourceHideSidebar;

  /// No description provided for @resourceShowSidebar.
  ///
  /// In ru, this message translates to:
  /// **'Показать категории ресурсов'**
  String get resourceShowSidebar;

  /// No description provided for @projectResizePanel.
  ///
  /// In ru, this message translates to:
  /// **'Потяните, чтобы изменить ширину панели. Двойной клик — сброс'**
  String get projectResizePanel;

  /// No description provided for @resourceSyncLimit.
  ///
  /// In ru, this message translates to:
  /// **'Файл сохранён локально. Синхронизация поддерживает вложения до 32 МиБ.'**
  String get resourceSyncLimit;

  /// No description provided for @projectExpand.
  ///
  /// In ru, this message translates to:
  /// **'Развернуть ветку'**
  String get projectExpand;

  /// No description provided for @projectCollapse.
  ///
  /// In ru, this message translates to:
  /// **'Свернуть ветку'**
  String get projectCollapse;

  /// No description provided for @projectNoDeadlines.
  ///
  /// In ru, this message translates to:
  /// **'В этой ветке нет дедлайнов'**
  String get projectNoDeadlines;

  /// No description provided for @projectOverdueDate.
  ///
  /// In ru, this message translates to:
  /// **'Просрочено · {date}'**
  String projectOverdueDate(String date);

  /// No description provided for @projectSubprojectCount.
  ///
  /// In ru, this message translates to:
  /// **'Подпроектов: {count}'**
  String projectSubprojectCount(int count);

  /// No description provided for @libraryLinks.
  ///
  /// In ru, this message translates to:
  /// **'Ссылки'**
  String get libraryLinks;

  /// No description provided for @linksSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Ресурсы из интернета в папке Pulse/Links'**
  String get linksSubtitle;

  /// No description provided for @newLink.
  ///
  /// In ru, this message translates to:
  /// **'Новая ссылка'**
  String get newLink;

  /// No description provided for @linkTitle.
  ///
  /// In ru, this message translates to:
  /// **'Название'**
  String get linkTitle;

  /// No description provided for @linkUrl.
  ///
  /// In ru, this message translates to:
  /// **'URL'**
  String get linkUrl;

  /// No description provided for @linkDescription.
  ///
  /// In ru, this message translates to:
  /// **'Описание'**
  String get linkDescription;

  /// No description provided for @linkPreviewUrl.
  ///
  /// In ru, this message translates to:
  /// **'URL изображения превью (необязательно)'**
  String get linkPreviewUrl;

  /// No description provided for @linkOpen.
  ///
  /// In ru, this message translates to:
  /// **'Открыть ссылку'**
  String get linkOpen;

  /// No description provided for @linkCopy.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать ссылку'**
  String get linkCopy;

  /// No description provided for @linkCopied.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка скопирована'**
  String get linkCopied;

  /// No description provided for @linkRelatedNotes.
  ///
  /// In ru, this message translates to:
  /// **'Связанные заметки'**
  String get linkRelatedNotes;

  /// No description provided for @linkChooseNotes.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать связанные заметки'**
  String get linkChooseNotes;

  /// No description provided for @linkInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Недопустимые данные ссылки'**
  String get linkInvalid;

  /// No description provided for @linkEmpty.
  ///
  /// In ru, this message translates to:
  /// **'В этой папке пока нет ссылок'**
  String get linkEmpty;

  /// No description provided for @linkSearch.
  ///
  /// In ru, this message translates to:
  /// **'Поиск ссылок…'**
  String get linkSearch;

  /// No description provided for @linkDeleteTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить ссылку?'**
  String get linkDeleteTitle;

  /// No description provided for @linkDeleteBody.
  ///
  /// In ru, this message translates to:
  /// **'Файл .link будет удалён. Сам ресурс и связанные заметки сохранятся.'**
  String get linkDeleteBody;

  /// No description provided for @linkValidation.
  ///
  /// In ru, this message translates to:
  /// **'Укажите название и допустимый HTTP(S) URL.'**
  String get linkValidation;

  /// No description provided for @linkAdded.
  ///
  /// In ru, this message translates to:
  /// **'Добавлено'**
  String get linkAdded;

  /// No description provided for @linkFavorite.
  ///
  /// In ru, this message translates to:
  /// **'Избранное'**
  String get linkFavorite;

  /// No description provided for @linkFolder.
  ///
  /// In ru, this message translates to:
  /// **'Новая папка'**
  String get linkFolder;

  /// No description provided for @linkMove.
  ///
  /// In ru, this message translates to:
  /// **'Переместить в папку'**
  String get linkMove;

  /// No description provided for @linkGallery.
  ///
  /// In ru, this message translates to:
  /// **'Галерея'**
  String get linkGallery;

  /// No description provided for @linkList.
  ///
  /// In ru, this message translates to:
  /// **'Список'**
  String get linkList;

  /// No description provided for @linkEdit.
  ///
  /// In ru, this message translates to:
  /// **'Редактировать ссылку'**
  String get linkEdit;

  /// No description provided for @linkUnavailableNote.
  ///
  /// In ru, this message translates to:
  /// **'Заметка недоступна'**
  String get linkUnavailableNote;

  /// No description provided for @linkSaveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить ссылку. Обновите список и повторите.'**
  String get linkSaveError;

  /// No description provided for @canvasFilterGroups.
  ///
  /// In ru, this message translates to:
  /// **'Фильтрационные группы'**
  String get canvasFilterGroups;

  /// No description provided for @createCanvasFilterGroup.
  ///
  /// In ru, this message translates to:
  /// **'Создать фильтрационную группу'**
  String get createCanvasFilterGroup;

  /// No description provided for @canvasFilterGroupName.
  ///
  /// In ru, this message translates to:
  /// **'Название группы'**
  String get canvasFilterGroupName;

  /// No description provided for @canvasFilterGroupHelp.
  ///
  /// In ru, this message translates to:
  /// **'Скрывайте и показывайте выбранные карточки вместе.'**
  String get canvasFilterGroupHelp;

  /// No description provided for @hideCanvasFilterGroup.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть группу'**
  String get hideCanvasFilterGroup;

  /// No description provided for @showCanvasFilterGroup.
  ///
  /// In ru, this message translates to:
  /// **'Показать группу'**
  String get showCanvasFilterGroup;

  /// No description provided for @removeCanvasFilterGroup.
  ///
  /// In ru, this message translates to:
  /// **'Удалить группу'**
  String get removeCanvasFilterGroup;

  /// No description provided for @addToCanvasFilterGroup.
  ///
  /// In ru, this message translates to:
  /// **'Добавить в фильтрационную группу…'**
  String get addToCanvasFilterGroup;

  /// No description provided for @canvasNoFilterGroupMembership.
  ///
  /// In ru, this message translates to:
  /// **'Не входит в группы'**
  String get canvasNoFilterGroupMembership;

  /// No description provided for @removeFromNamedCanvasFilterGroup.
  ///
  /// In ru, this message translates to:
  /// **'Убрать из группы «{group}»'**
  String removeFromNamedCanvasFilterGroup(String group);

  /// No description provided for @libraryForward.
  ///
  /// In ru, this message translates to:
  /// **'Вперёд'**
  String get libraryForward;

  /// No description provided for @librarySubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Заметки, ссылки и файлы в одном месте'**
  String get librarySubtitle;

  /// No description provided for @libraryAddResource.
  ///
  /// In ru, this message translates to:
  /// **'Добавить ресурс'**
  String get libraryAddResource;

  /// No description provided for @libraryUp.
  ///
  /// In ru, this message translates to:
  /// **'На уровень выше'**
  String get libraryUp;

  /// No description provided for @libraryItemCount.
  ///
  /// In ru, this message translates to:
  /// **'Материалов: {count}'**
  String libraryItemCount(int count);

  /// No description provided for @resourceRenameFolder.
  ///
  /// In ru, this message translates to:
  /// **'Переименовать папку'**
  String get resourceRenameFolder;

  /// No description provided for @resourceDeleteFolder.
  ///
  /// In ru, this message translates to:
  /// **'Удалить папку'**
  String get resourceDeleteFolder;

  /// No description provided for @resourceDeleteFilePrompt.
  ///
  /// In ru, this message translates to:
  /// **'Файл «{name}» будет перемещён в корзину. Его можно восстановить из меню «Ресурсы».'**
  String resourceDeleteFilePrompt(String name);

  /// No description provided for @resourceTrash.
  ///
  /// In ru, this message translates to:
  /// **'Корзина'**
  String get resourceTrash;

  /// No description provided for @resourceTrashEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Корзина пуста'**
  String get resourceTrashEmpty;

  /// No description provided for @resourceTrashClear.
  ///
  /// In ru, this message translates to:
  /// **'Очистить корзину'**
  String get resourceTrashClear;

  /// No description provided for @resourceTrashClearPrompt.
  ///
  /// In ru, this message translates to:
  /// **'Удалить все вложения и записи о ссылках из корзины навсегда?'**
  String get resourceTrashClearPrompt;

  /// No description provided for @resourceTrashRestore.
  ///
  /// In ru, this message translates to:
  /// **'Восстановить'**
  String get resourceTrashRestore;

  /// No description provided for @resourceTrashPurge.
  ///
  /// In ru, this message translates to:
  /// **'Удалить навсегда'**
  String get resourceTrashPurge;

  /// No description provided for @resourceTrashPurgePrompt.
  ///
  /// In ru, this message translates to:
  /// **'Удалить «{name}» с диска без возможности восстановления из корзины?'**
  String resourceTrashPurgePrompt(String name);

  /// No description provided for @resourceTrashPurgeLinkPrompt.
  ///
  /// In ru, this message translates to:
  /// **'Удалить ссылку на «{name}» из корзины навсегда? Будет удалена только запись о ссылке.'**
  String resourceTrashPurgeLinkPrompt(String name);

  /// No description provided for @resourceTrashUnknownFolder.
  ///
  /// In ru, this message translates to:
  /// **'Исходная папка неизвестна. Восстановление в корень вложений.'**
  String get resourceTrashUnknownFolder;

  /// No description provided for @resourceTrashConflict.
  ///
  /// In ru, this message translates to:
  /// **'В папке уже есть файл с таким именем. Переименуйте его перед восстановлением.'**
  String get resourceTrashConflict;

  /// No description provided for @resourceTrashError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось выполнить операцию с корзиной: {details}'**
  String resourceTrashError(String details);

  /// No description provided for @resourceDeleteFileLink.
  ///
  /// In ru, this message translates to:
  /// **'Удалить ссылку на файл'**
  String get resourceDeleteFileLink;

  /// No description provided for @resourceDeleteFileLinkPrompt.
  ///
  /// In ru, this message translates to:
  /// **'Убрать ссылку на «{name}» из библиотеки?'**
  String resourceDeleteFileLinkPrompt(String name);

  /// No description provided for @resourceDeleteFileError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось удалить файл: {details}'**
  String resourceDeleteFileError(String details);

  /// No description provided for @resourceDeleteFolderPrompt.
  ///
  /// In ru, this message translates to:
  /// **'Удалить папку «{name}» и всё содержимое из библиотеки? Резервная копия сохранится в Backups/ResourceFolders.'**
  String resourceDeleteFolderPrompt(String name);

  /// No description provided for @resourceFolderError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось изменить папку: {details}'**
  String resourceFolderError(String details);

  /// No description provided for @updatesShutdownError.
  ///
  /// In ru, this message translates to:
  /// **'Pulse не удалось завершить работу. Установщик будет ждать. Проверьте данные и закройте Pulse вручную.'**
  String get updatesShutdownError;

  /// No description provided for @updatesAutomatic.
  ///
  /// In ru, this message translates to:
  /// **'Автоматически проверять обновления'**
  String get updatesAutomatic;

  /// No description provided for @updatesAutomaticHelp.
  ///
  /// In ru, this message translates to:
  /// **'Раз в сутки. Установка — после вашего подтверждения.'**
  String get updatesAutomaticHelp;

  /// No description provided for @updatesWindow.
  ///
  /// In ru, this message translates to:
  /// **'Обновления Pulse'**
  String get updatesWindow;

  /// No description provided for @updatesChecking.
  ///
  /// In ru, this message translates to:
  /// **'Проверяем обновления…'**
  String get updatesChecking;

  /// No description provided for @updatesCheckingHelp.
  ///
  /// In ru, this message translates to:
  /// **'Ищем последнюю стабильную версию на GitHub.'**
  String get updatesCheckingHelp;

  /// No description provided for @updatesCurrent.
  ///
  /// In ru, this message translates to:
  /// **'У вас последняя версия'**
  String get updatesCurrent;

  /// No description provided for @updatesCurrentHelp.
  ///
  /// In ru, this message translates to:
  /// **'Более новых стабильных версий Pulse пока нет.'**
  String get updatesCurrentHelp;

  /// No description provided for @updatesAvailable.
  ///
  /// In ru, this message translates to:
  /// **'Доступно обновление'**
  String get updatesAvailable;

  /// No description provided for @updatesAvailableHelp.
  ///
  /// In ru, this message translates to:
  /// **'Pulse проверит подпись установщика и попросит подтверждение перед закрытием.'**
  String get updatesAvailableHelp;

  /// No description provided for @updatesManualHelp.
  ///
  /// In ru, this message translates to:
  /// **'Эту версию можно скачать на GitHub. Автоматическая установка для неё пока недоступна.'**
  String get updatesManualHelp;

  /// No description provided for @updatesAndroidHelp.
  ///
  /// In ru, this message translates to:
  /// **'Откройте выпуск на GitHub и скачайте файл с окончанием -android.apk. Подтвердите установку в Android.'**
  String get updatesAndroidHelp;

  /// No description provided for @updatesAndroidTestHelp.
  ///
  /// In ru, this message translates to:
  /// **'У вас тестовая подпись. Перед переходом на основной APK сохраните полный ZIP вне приложения и проверьте восстановление. Не удаляйте Pulse до проверки.'**
  String get updatesAndroidTestHelp;

  /// No description provided for @updatesAndroidPending.
  ///
  /// In ru, this message translates to:
  /// **'APK ещё не опубликован'**
  String get updatesAndroidPending;

  /// No description provided for @updatesAndroidPendingHelp.
  ///
  /// In ru, this message translates to:
  /// **'Вышла новая версия Pulse, но основной APK для Android пока недоступен. Проверьте позже.'**
  String get updatesAndroidPendingHelp;

  /// No description provided for @updatesConnection.
  ///
  /// In ru, this message translates to:
  /// **'Нет связи с GitHub'**
  String get updatesConnection;

  /// No description provided for @updatesOfflineHelp.
  ///
  /// In ru, this message translates to:
  /// **'Проверьте подключение к интернету и попробуйте снова.'**
  String get updatesOfflineHelp;

  /// No description provided for @updatesUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось проверить обновления'**
  String get updatesUnavailable;

  /// No description provided for @updatesUnavailableHelp.
  ///
  /// In ru, this message translates to:
  /// **'GitHub не вернул сведения о выпуске. Попробуйте позже.'**
  String get updatesUnavailableHelp;

  /// No description provided for @updatesInvalidHelp.
  ///
  /// In ru, this message translates to:
  /// **'Данные обновления неполные или повреждены. Проверьте выпуск на GitHub.'**
  String get updatesInvalidHelp;

  /// No description provided for @updatesOpen.
  ///
  /// In ru, this message translates to:
  /// **'Открыть на GitHub'**
  String get updatesOpen;

  /// No description provided for @updatesDownload.
  ///
  /// In ru, this message translates to:
  /// **'Скачать обновление'**
  String get updatesDownload;

  /// No description provided for @updatesLater.
  ///
  /// In ru, this message translates to:
  /// **'Позже'**
  String get updatesLater;

  /// No description provided for @updatesDone.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get updatesDone;

  /// No description provided for @updatesDownloadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось начать загрузку. Попробуйте ещё раз.'**
  String get updatesDownloadError;

  /// No description provided for @updatesCheck.
  ///
  /// In ru, this message translates to:
  /// **'Проверить обновления'**
  String get updatesCheck;

  /// No description provided for @updatesCurrentVersion.
  ///
  /// In ru, this message translates to:
  /// **'Текущая версия'**
  String get updatesCurrentVersion;

  /// No description provided for @updatesError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось проверить обновления. Попробуйте позже.'**
  String get updatesError;

  /// No description provided for @updatesInstallTitle.
  ///
  /// In ru, this message translates to:
  /// **'Установить обновление Pulse'**
  String get updatesInstallTitle;

  /// No description provided for @updatesCloseEditors.
  ///
  /// In ru, this message translates to:
  /// **'Сохраните изменения и закройте открытые диалоги и редакторы, затем повторите установку.'**
  String get updatesCloseEditors;

  /// No description provided for @updatesInstallPrompt.
  ///
  /// In ru, this message translates to:
  /// **'Сохраните незавершённые правки перед продолжением. Pulse завершит отложенные записи, закроется и запустит установщик обновления.'**
  String get updatesInstallPrompt;

  /// No description provided for @updatesInstall.
  ///
  /// In ru, this message translates to:
  /// **'Установить обновление'**
  String get updatesInstall;

  /// No description provided for @updatesSaveError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось завершить сохранение данных. Обновление отменено.'**
  String get updatesSaveError;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
