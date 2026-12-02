// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get home => 'Home';

  @override
  String get statistics => 'Statistics';

  @override
  String get trackers => 'Trackers';

  @override
  String get journal => 'Journal';

  @override
  String get newNote => 'New note';

  @override
  String get deleteAttachment => 'Delete attachment';

  @override
  String get toolNumbered => 'Numbered list';

  @override
  String get toolHeader => 'Header';

  @override
  String get toolTime => 'Time stamp';

  @override
  String get toolErase => 'Erase line';

  @override
  String get closeKeyboard => 'Close keyboard';

  @override
  String get toolCheckbox => 'Checkbox';

  @override
  String get toolList => 'Dotted list';

  @override
  String get noteWhen => 'When';

  @override
  String get tplCustom => 'Custom';

  @override
  String get tplSleep => 'Sleep';

  @override
  String get tplSleepQuality => 'Quality';

  @override
  String get tplWater => 'Water';

  @override
  String get tplWaterAmount => 'Amount';

  @override
  String get tplWeight => 'Weight';

  @override
  String get tplWorkout => 'Workout';

  @override
  String get tplWorkoutType => 'Type';

  @override
  String get tplStrength => 'Strength';

  @override
  String get tplCardio => 'Cardio';

  @override
  String get tplStretching => 'Stretching';

  @override
  String get tplMood => 'Mood';

  @override
  String get tplMoodLevel => 'Level';

  @override
  String get tplMood1 => 'Very low';

  @override
  String get tplMood2 => 'Low';

  @override
  String get tplMood3 => 'Neutral';

  @override
  String get tplMood4 => 'High';

  @override
  String get tplMood5 => 'Very high';

  @override
  String get tplTeeth => 'Teeth care';

  @override
  String get tplDone => 'Done';

  @override
  String get settings => 'Settings';

  @override
  String get addEntry => 'New entry';

  @override
  String get addTracker => 'New tracker';

  @override
  String get backAgainToExit => 'Press back again to exit';

  @override
  String get edit => 'Edit';

  @override
  String get close => 'Close';

  @override
  String get noteLabel => 'Note';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get save => 'Save';

  @override
  String get undo => 'Undo';

  @override
  String get pickDate => 'Pick a date';

  @override
  String get today => 'Today';

  @override
  String get colorPickerTitle => 'Color picker';

  @override
  String get colorPickerTabMain => 'Main';

  @override
  String get colorPickerTabCustom => 'Custom';

  @override
  String get hexLabel => 'HEX code';

  @override
  String get invalidHexCode => 'Invalid HEX code';

  @override
  String get persian => 'Persian';

  @override
  String get english => 'English';

  @override
  String get sectionPersonalization => 'Personalization';

  @override
  String get sectionData => 'Data';

  @override
  String get system => 'System';

  @override
  String get light => 'Light';

  @override
  String get dark => 'Dark';

  @override
  String get themeColors => 'Theme color';

  @override
  String get calendarJalali => 'Shamsi';

  @override
  String get calendarGregorian => 'Gregorian';

  @override
  String get dateOrderDmy => 'D/M/Y';

  @override
  String get dateOrderMdy => 'M/D/Y';

  @override
  String get dateOrderYmd => 'Y/M/D';

  @override
  String get haptics => 'Vibration';

  @override
  String get keepFolds => 'Keep folds';

  @override
  String get keepPlace => 'Keep place';

  @override
  String get backup => 'Backup';

  @override
  String get restore => 'Restore';

  @override
  String get backupNameReset => 'Default name';

  @override
  String get share => 'Share';

  @override
  String get backupSubject => 'OpenTracker backup';

  @override
  String backupSavedIn(String folder) {
    return 'Backup saved in $folder';
  }

  @override
  String get backupFolderReset => 'Save to Download';

  @override
  String get androidBackup => 'Allow Android to back up my data';

  @override
  String get showTutorials => 'Tutorials';

  @override
  String get androidBackupAbout => 'About Android backup';

  @override
  String get androidBackupInfo =>
      'Your data remains encrypted with your screen lock, so Google can\'t read it. Set up a new Android phone with the same Google account and your old screen lock, and your data can be restored there';

  @override
  String get opening => 'Opening';

  @override
  String get backupSaved => 'Backup saved';

  @override
  String backupError(String error) {
    return 'Backup failed: $error';
  }

  @override
  String get restoreChoiceMessage =>
      'The app already has data. What should happen to it?';

  @override
  String get restoreDeleteCurrent => 'Delete current';

  @override
  String get restoreBackUpThenDelete => 'Back up, then delete';

  @override
  String get restoreMerge => 'Merge data';

  @override
  String get restoreDone => 'Restored';

  @override
  String restoreError(String error) {
    return 'Restore failed, nothing changed: $error';
  }

  @override
  String get notABackup => 'This file isn\'t a backup';

  @override
  String get openBackup => 'Open';

  @override
  String loggedCount(String count) {
    return '$count logged';
  }

  @override
  String get pinToHome => 'Pin to Home';

  @override
  String get deleteTracker => 'Delete tracker';

  @override
  String deleteTrackerMessage(String name) {
    return '$name and everything logged in it are deleted';
  }

  @override
  String get biometricLock => 'Biometric lock';

  @override
  String get deviceNoBiometry => 'This device doesn\'t support biometrics';

  @override
  String get biometricEnableReason => 'Authenticate to turn on the app lock';

  @override
  String get biometricDisableReason => 'Authenticate to turn off the app lock';

  @override
  String get authFailed => 'Authentication failed';

  @override
  String get biomNotAvailable => 'The sensor is not available';

  @override
  String get biomNotEnrolled => 'No fingerprint or face is enrolled';

  @override
  String get passcodeNotSet => 'No screen lock is set, PIN or pattern';

  @override
  String get lockedOut => 'Too many failed attempts, try again later';

  @override
  String get permanentlyLockedOut => 'Locked, use your PIN or pattern';

  @override
  String get authUnavailable => 'Authentication is unavailable';

  @override
  String get unlockReason => 'Authenticate to open the app';

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get hours => 'Hours';

  @override
  String get minutes => 'Minutes';

  @override
  String get running => 'Running';

  @override
  String get newOption => 'New option';

  @override
  String get add => 'Add';

  @override
  String get saveChanges => 'Save changes';

  @override
  String get deleteEntry => 'Delete entry';

  @override
  String get deleteEntryMessage => 'This entry is removed for good';

  @override
  String get entryDeleted => 'Entry deleted';

  @override
  String get trackerGone => 'This tracker no longer exists';

  @override
  String get start => 'Start';

  @override
  String get stop => 'Stop';

  @override
  String get paused => 'Paused';

  @override
  String get pauseTimer => 'Pause';

  @override
  String get resumeTimer => 'Carry on';

  @override
  String get timerDone => 'Done';

  @override
  String get discardTimer => 'Discard this timer';

  @override
  String get discardTimerMessage => 'The time so far isn\'t kept';

  @override
  String get settingsHome => 'Home';

  @override
  String get sectionThisPeriod => 'This period';

  @override
  String get sectionInsights => 'Insights';

  @override
  String get streak => 'Streak';

  @override
  String get successRate => 'Success rate';

  @override
  String goalBetween(String min, String max) {
    return '$min to $max per period';
  }

  @override
  String goalAtLeast(String min) {
    return 'At least $min per period';
  }

  @override
  String goalAtMost(String max) {
    return 'At most $max per period';
  }

  @override
  String takenOf(String taken, String expected) {
    return '$taken of $expected';
  }

  @override
  String nextDue(String date) {
    return 'Next due $date';
  }

  @override
  String get nothingDueYet => 'Nothing due yet';

  @override
  String get nothingMoreScheduled => 'Nothing more scheduled';

  @override
  String get noEntriesYet => 'No entries yet';

  @override
  String get notEnoughData => 'Not enough data';

  @override
  String hoursValue(String n) {
    return '$n h';
  }

  @override
  String get sectionNow => 'Now';

  @override
  String get sectionDueToday => 'Due today';

  @override
  String get sectionDoneToday => 'Done today';

  @override
  String get sectionRunning => 'Running';

  @override
  String get sectionQuickLog => 'Quick log';

  @override
  String get sectionToday => 'Today';

  @override
  String get nothingLoggedToday => 'Nothing logged yet today';

  @override
  String entryLogged(String name) {
    return '$name logged';
  }

  @override
  String takenAt(String time) {
    return 'Yes at $time';
  }

  @override
  String noAt(String time) {
    return 'No at $time';
  }

  @override
  String get newTracker => 'New tracker';

  @override
  String get editTracker => 'Edit tracker';

  @override
  String get trackerName => 'Name';

  @override
  String get color => 'Color';

  @override
  String get sectionModules => 'Modules';

  @override
  String get sectionPresets => 'Presets';

  @override
  String get moduleNumber => 'Number';

  @override
  String get moduleDuration => 'Duration';

  @override
  String get moduleYesNo => 'Yes or no';

  @override
  String get moduleText => 'Text';

  @override
  String get moduleChoice => 'Choice';

  @override
  String get moduleFlag => 'Flag';

  @override
  String get removeModule => 'Remove module';

  @override
  String get unit => 'Unit';

  @override
  String get required => 'Required';

  @override
  String get allowNewOptions => 'New options while logging';

  @override
  String get alwaysShown => 'Always shown';

  @override
  String whenModule(String name) {
    return 'When $name is';
  }

  @override
  String get totalCount => 'Entries';

  @override
  String get totalTime => 'Time';

  @override
  String get totalNumber => 'A number';

  @override
  String get aggLatest => 'Latest';

  @override
  String get aggSum => 'Sum';

  @override
  String get aggAverage => 'Average';

  @override
  String get aggMin => 'Lowest';

  @override
  String get aggMax => 'Highest';

  @override
  String get basisCalendar => 'Calendar';

  @override
  String get basisRolling => 'Rolling';

  @override
  String get goalAtLeastHint => 'At least';

  @override
  String get goalAtMostHint => 'At most';

  @override
  String get addPreset => 'Add preset';

  @override
  String get addInsight => 'Add insight';

  @override
  String get pinnedToHome => 'On Home';

  @override
  String get onSchedule => 'Time span';

  @override
  String get phaseEvery => 'Every how many days';

  @override
  String get phaseFor => 'For how many days';

  @override
  String get addPhase => 'Then another rhythm';

  @override
  String get kindSinceLast => 'Time since the last entry';

  @override
  String get kindLastValue => 'Latest value';

  @override
  String get kindTotal => 'Total per day, week or month';

  @override
  String get kindGroupTotal => 'Totals split by a module';

  @override
  String get kindTimeOfDay => 'Time of day';

  @override
  String get kindCircularTime => 'Average time and consistency';

  @override
  String get kindDailyFirstLast => 'First or last entry of each day';

  @override
  String get kindRatio => 'Share';

  @override
  String get kindDistinct => 'Distinct values per period';

  @override
  String get kindLongestGap => 'Longest gap in a day';

  @override
  String get kindTrend => 'Trend';

  @override
  String get kindChange => 'Change per day, week or month';

  @override
  String get sourceHours => 'Hours';

  @override
  String get sourceOrdinal => 'A choice, scored';

  @override
  String get sourceProduct => 'Two numbers multiplied';

  @override
  String get pickModule => 'Module';

  @override
  String get timesModule => 'Times';

  @override
  String get scoresHint => 'Scores like None=0, All=4';

  @override
  String get aggDays => 'Days with an entry';

  @override
  String get splitBy => 'Split by';

  @override
  String get ratioOfFilters => 'Share matching the filters';

  @override
  String get noBreakdown => 'No breakdown';

  @override
  String get justTheTime => 'Just the time';

  @override
  String get itsLength => 'Its length';

  @override
  String get whenItStarts => 'When it starts';

  @override
  String get whenItEnds => 'When it ends';

  @override
  String get firstOfDay => 'First';

  @override
  String get lastOfDay => 'Last';

  @override
  String get addFilter => 'Add filter';

  @override
  String onlyWhere(String name) {
    return 'Only where $name is';
  }

  @override
  String get presetName => 'Name';

  @override
  String daysCount(String n) {
    return '$n days';
  }

  @override
  String get logged => 'Logged';

  @override
  String spreadOver(String m, String n) {
    return '$m minutes either way, $n entries';
  }

  @override
  String rangeTo(String a, String b) {
    return '$a to $b';
  }

  @override
  String get addWidget => 'Add widget';

  @override
  String get removeWidget => 'Remove widget';

  @override
  String get removeWidgetMessage => 'It can be added back from Home';

  @override
  String get nothingOnHome => 'Nothing here yet';

  @override
  String get pickIcon => 'Pick icon';

  @override
  String get pickIconTitle => 'Pick an icon';

  @override
  String get searchIcons => 'Search icons or groups';

  @override
  String get allShort => 'All';

  @override
  String get iconGroupFood => 'Food';

  @override
  String get iconGroupHome => 'Home';

  @override
  String get iconGroupOther => 'Other';

  @override
  String get sectionGoals => 'Goals';

  @override
  String noteOn(String name) {
    return 'Note on $name';
  }

  @override
  String get tabGeneral => 'General';

  @override
  String get icon => 'Icon';

  @override
  String get recordDay => 'Day';

  @override
  String get recordDayTime => 'Day and time';

  @override
  String get noTarget => 'None';

  @override
  String get decimalsLabel => 'Decimals';

  @override
  String get severalPicks => 'Multiple';

  @override
  String get weightHint => 'Score';

  @override
  String get basisFixed => 'Fixed';

  @override
  String get severalPerSpan => 'Several entries';

  @override
  String get onePerSpan => 'One entry';

  @override
  String get iconGroupTime => 'Time';

  @override
  String get iconGroupSleep => 'Sleep';

  @override
  String get iconGroupBody => 'Body';

  @override
  String get iconGroupFitness => 'Fitness';

  @override
  String get iconGroupMedicine => 'Medicine';

  @override
  String get iconGroupMind => 'Mind';

  @override
  String get iconGroupSocial => 'Social';

  @override
  String get iconGroupHabits => 'Habits';

  @override
  String goalBetweenEntry(String min, String max) {
    return '$min to $max per entry';
  }

  @override
  String goalAtLeastEntry(String min) {
    return 'At least $min per entry';
  }

  @override
  String goalAtMostEntry(String max) {
    return 'At most $max per entry';
  }

  @override
  String get description => 'Description';

  @override
  String get addModuleChip => 'Add';

  @override
  String minutesValue(String n) {
    return '$n min';
  }

  @override
  String spanDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Days',
      one: 'Day',
    );
    return '$_temp0';
  }

  @override
  String spanWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Weeks',
      one: 'Week',
    );
    return '$_temp0';
  }

  @override
  String spanMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Months',
      one: 'Month',
    );
    return '$_temp0';
  }

  @override
  String get moduleTitle => 'Title';

  @override
  String get off => 'Off';

  @override
  String get goalOff => 'Off';

  @override
  String get goalPerEntry => 'Per entry';

  @override
  String get goalPerSpan => 'Per span';

  @override
  String get addChoice => 'Add option';

  @override
  String get optionHint => 'Option text';

  @override
  String get tabTargets => 'Targets';

  @override
  String get targetLabel => 'Target';

  @override
  String get optionsMinimum => 'A choice needs at least two options';

  @override
  String get primaryModule => 'Primary';

  @override
  String get startToEnd => 'Start to end';

  @override
  String get clear => 'Clear';

  @override
  String get singleChoice => 'Single';

  @override
  String get addHeldModule => 'Add a module to this option';

  @override
  String get dayOfStart => 'Start day';

  @override
  String get dayOfEnd => 'End day';

  @override
  String get searchTrackers => 'Search trackers';

  @override
  String get suggestedTrackers => 'Suggested';

  @override
  String get suggestionsToggle => 'Suggestions';

  @override
  String get widgetSuggested => 'Suggested now';

  @override
  String get nothingSuggested => 'Nothing suggested now';

  @override
  String get justNow => 'Just now';

  @override
  String agoValue(String time) {
    return '$time ago';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get statsTimeOfDay => 'Time of day';

  @override
  String get statsRelations => 'Relations';

  @override
  String daysUntil(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count days',
      one: 'In 1 day',
    );
    return '$_temp0';
  }

  @override
  String daysValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get calendarFull => 'Whole month';

  @override
  String get calendarWeek => 'One week';

  @override
  String get sectionLive => 'Running now';

  @override
  String get sectionLatest => 'Latest';

  @override
  String get sectionCalendar => 'Calendar';

  @override
  String get prevMonth => 'Previous month';

  @override
  String get nextMonth => 'Next month';

  @override
  String get pickMonth => 'Months';

  @override
  String get sortCustom => 'Custom';

  @override
  String get sortName => 'Name';

  @override
  String get sortLastAdded => 'Last added';

  @override
  String get sortEntryCount => 'Entries';

  @override
  String get sortAscending => 'Asc';

  @override
  String get sortDescending => 'Desc';

  @override
  String get homeSections => 'Sections';

  @override
  String get homeTrackerLogs => 'Each tracker';

  @override
  String gapMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months',
      one: '1 month',
    );
    return '$_temp0';
  }

  @override
  String gapDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String gapHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String gapMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String get sinceLastEntry => 'Since the last';

  @override
  String get noLogsOnDay => 'No logs on this day';

  @override
  String get sectionsOff => 'Off';

  @override
  String get goalBoundsConflict => 'At least can\'t be above At most';

  @override
  String get startTimer => 'Start a timer';

  @override
  String get timerStarted => 'Timer started';

  @override
  String get chooseTrackerForTimer => 'Choose a tracker';

  @override
  String get noTimedTracker => 'No tracker has a Duration yet';

  @override
  String get setupMore => 'More options';

  @override
  String get setupContinue => 'Continue';

  @override
  String privacyRead(String policy) {
    return 'I\'ve read the $policy';
  }

  @override
  String get privacyPolicy => 'privacy policy';

  @override
  String get privacyTitle => 'Privacy';

  @override
  String get privacyOfflineTitle => 'Nothing leaves your phone';

  @override
  String get privacyOffline =>
      'OpenTracker has no account, no servers, no ads and no analytics. Its release build doesn\'t even have permission to use the internet, so Android won\'t let it go online';

  @override
  String get privacyDataTitle => 'Your data';

  @override
  String get privacyData =>
      'Your trackers, entries, Journal notes and settings stay only in the app\'s storage on this phone, unless you turn on Android backup. Uninstalling the app deletes them, and deleting an entry or a tracker deletes it for good';

  @override
  String get privacyBackupsTitle => 'Backups';

  @override
  String get privacyBackups =>
      'A backup is made only when you ask for one: a plain readable file, JSON or Excel, saved where you choose. Where it goes from there is up to you. Android\'s own backup to your Google account is off unless you tick Allow Android to back up my data in Settings, under Data. Ticked, Android copies the app\'s data only when it encrypts it with your screen lock, so Google can\'t read it. Some phone makers\' transfer tools may still copy the app\'s data';

  @override
  String get privacyUpdatesTitle => 'Update check';

  @override
  String get privacyUpdates =>
      'Only when you tap Check for updates in About, Google Play (not this app) looks for a newer version; Google receives the app\'s version and device details';

  @override
  String get privacyLockTitle => 'Fingerprint lock';

  @override
  String get privacyLock =>
      'Your fingerprint is checked by Android itself; the app never sees it';

  @override
  String get privacyOk => 'Got it';

  @override
  String get statsHeat => 'Activity';

  @override
  String get statsGraph => 'Trends';

  @override
  String get statsBars => 'Amounts';

  @override
  String get statsAllEntries => 'All trackers';

  @override
  String get statsReset => 'Reset';

  @override
  String get statsAddData => 'Add data';

  @override
  String statsFrameDays(int count) {
    return '$count days';
  }

  @override
  String get statsFrameYear => '1 year';

  @override
  String get relLookAt => 'Look at';

  @override
  String get relCompareWith => 'Compare with';

  @override
  String get relAnd => 'and';

  @override
  String relWith(String name) {
    return 'With $name';
  }

  @override
  String relWithout(String name) {
    return 'Without $name';
  }

  @override
  String relHigher(String name) {
    return '$name higher';
  }

  @override
  String relLower(String name) {
    return '$name lower';
  }

  @override
  String get relWithAll => 'With all of them';

  @override
  String get relWithNone => 'With none of them';

  @override
  String relOnDays(String name) {
    return 'on days with $name';
  }

  @override
  String relAfter(String name) {
    return 'the day after $name';
  }

  @override
  String relOnHigher(String name) {
    return 'on days with higher $name';
  }

  @override
  String relAfterHigher(String name) {
    return 'the day after higher $name';
  }

  @override
  String get relOnAll => 'on days with all of them';

  @override
  String get relAfterAll => 'the day after all of them';

  @override
  String relMore(String diff, String when) {
    return '$diff more $when';
  }

  @override
  String relLess(String diff, String when) {
    return '$diff less $when';
  }

  @override
  String relSame(String when) {
    return 'No difference $when';
  }

  @override
  String get statsDayEmpty => 'Nothing on this day';

  @override
  String spanYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Years',
      one: 'Year',
    );
    return '$_temp0';
  }

  @override
  String get statsPatterns => 'Patterns';

  @override
  String get statsByWeekday => 'By weekday';

  @override
  String get statsGaps => 'Gaps';

  @override
  String get statsLast => 'Last';

  @override
  String get statsUsualGap => 'Usual gap';

  @override
  String get statsLongestGap => 'Longest gap';

  @override
  String get statsNoData => 'No data';

  @override
  String get statsSameDay => 'The same day';

  @override
  String get statsNextDay => 'The day after';

  @override
  String get statsChange => 'Change';

  @override
  String get statsSoFar => 'Both up to the same day';

  @override
  String get statsAnswers => 'Answers';

  @override
  String get startDate => 'Start date';

  @override
  String get endDate => 'End date';

  @override
  String get endBeforeStart => 'The end is before the start';
}
