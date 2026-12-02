import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fa.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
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
    Locale('en'),
    Locale('fa'),
  ];

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @statistics.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statistics;

  /// No description provided for @trackers.
  ///
  /// In en, this message translates to:
  /// **'Trackers'**
  String get trackers;

  /// No description provided for @journal.
  ///
  /// In en, this message translates to:
  /// **'Journal'**
  String get journal;

  /// No description provided for @newNote.
  ///
  /// In en, this message translates to:
  /// **'New note'**
  String get newNote;

  /// No description provided for @deleteAttachment.
  ///
  /// In en, this message translates to:
  /// **'Delete attachment'**
  String get deleteAttachment;

  /// No description provided for @toolNumbered.
  ///
  /// In en, this message translates to:
  /// **'Numbered list'**
  String get toolNumbered;

  /// No description provided for @toolHeader.
  ///
  /// In en, this message translates to:
  /// **'Header'**
  String get toolHeader;

  /// No description provided for @toolTime.
  ///
  /// In en, this message translates to:
  /// **'Time stamp'**
  String get toolTime;

  /// No description provided for @toolErase.
  ///
  /// In en, this message translates to:
  /// **'Erase line'**
  String get toolErase;

  /// No description provided for @closeKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Close keyboard'**
  String get closeKeyboard;

  /// No description provided for @toolCheckbox.
  ///
  /// In en, this message translates to:
  /// **'Checkbox'**
  String get toolCheckbox;

  /// No description provided for @toolList.
  ///
  /// In en, this message translates to:
  /// **'Dotted list'**
  String get toolList;

  /// No description provided for @noteWhen.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get noteWhen;

  /// No description provided for @tplCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get tplCustom;

  /// No description provided for @tplSleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get tplSleep;

  /// No description provided for @tplSleepQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get tplSleepQuality;

  /// No description provided for @tplWater.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get tplWater;

  /// No description provided for @tplWaterAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get tplWaterAmount;

  /// No description provided for @tplWeight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get tplWeight;

  /// No description provided for @tplWorkout.
  ///
  /// In en, this message translates to:
  /// **'Workout'**
  String get tplWorkout;

  /// No description provided for @tplWorkoutType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get tplWorkoutType;

  /// No description provided for @tplStrength.
  ///
  /// In en, this message translates to:
  /// **'Strength'**
  String get tplStrength;

  /// No description provided for @tplCardio.
  ///
  /// In en, this message translates to:
  /// **'Cardio'**
  String get tplCardio;

  /// No description provided for @tplStretching.
  ///
  /// In en, this message translates to:
  /// **'Stretching'**
  String get tplStretching;

  /// No description provided for @tplMood.
  ///
  /// In en, this message translates to:
  /// **'Mood'**
  String get tplMood;

  /// No description provided for @tplMoodLevel.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get tplMoodLevel;

  /// No description provided for @tplMood1.
  ///
  /// In en, this message translates to:
  /// **'Very low'**
  String get tplMood1;

  /// No description provided for @tplMood2.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get tplMood2;

  /// No description provided for @tplMood3.
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get tplMood3;

  /// No description provided for @tplMood4.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get tplMood4;

  /// No description provided for @tplMood5.
  ///
  /// In en, this message translates to:
  /// **'Very high'**
  String get tplMood5;

  /// No description provided for @tplTeeth.
  ///
  /// In en, this message translates to:
  /// **'Teeth care'**
  String get tplTeeth;

  /// No description provided for @tplDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get tplDone;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @addEntry.
  ///
  /// In en, this message translates to:
  /// **'New entry'**
  String get addEntry;

  /// No description provided for @addTracker.
  ///
  /// In en, this message translates to:
  /// **'New tracker'**
  String get addTracker;

  /// No description provided for @backAgainToExit.
  ///
  /// In en, this message translates to:
  /// **'Press back again to exit'**
  String get backAgainToExit;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @noteLabel.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get noteLabel;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @pickDate.
  ///
  /// In en, this message translates to:
  /// **'Pick a date'**
  String get pickDate;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @colorPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Color picker'**
  String get colorPickerTitle;

  /// No description provided for @colorPickerTabMain.
  ///
  /// In en, this message translates to:
  /// **'Main'**
  String get colorPickerTabMain;

  /// No description provided for @colorPickerTabCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get colorPickerTabCustom;

  /// No description provided for @hexLabel.
  ///
  /// In en, this message translates to:
  /// **'HEX code'**
  String get hexLabel;

  /// No description provided for @invalidHexCode.
  ///
  /// In en, this message translates to:
  /// **'Invalid HEX code'**
  String get invalidHexCode;

  /// No description provided for @persian.
  ///
  /// In en, this message translates to:
  /// **'Persian'**
  String get persian;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @sectionPersonalization.
  ///
  /// In en, this message translates to:
  /// **'Personalization'**
  String get sectionPersonalization;

  /// No description provided for @sectionData.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get sectionData;

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get system;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @themeColors.
  ///
  /// In en, this message translates to:
  /// **'Theme color'**
  String get themeColors;

  /// No description provided for @calendarJalali.
  ///
  /// In en, this message translates to:
  /// **'Shamsi'**
  String get calendarJalali;

  /// No description provided for @calendarGregorian.
  ///
  /// In en, this message translates to:
  /// **'Gregorian'**
  String get calendarGregorian;

  /// No description provided for @dateOrderDmy.
  ///
  /// In en, this message translates to:
  /// **'D/M/Y'**
  String get dateOrderDmy;

  /// No description provided for @dateOrderMdy.
  ///
  /// In en, this message translates to:
  /// **'M/D/Y'**
  String get dateOrderMdy;

  /// No description provided for @dateOrderYmd.
  ///
  /// In en, this message translates to:
  /// **'Y/M/D'**
  String get dateOrderYmd;

  /// No description provided for @haptics.
  ///
  /// In en, this message translates to:
  /// **'Vibration'**
  String get haptics;

  /// No description provided for @keepFolds.
  ///
  /// In en, this message translates to:
  /// **'Keep folds'**
  String get keepFolds;

  /// No description provided for @keepPlace.
  ///
  /// In en, this message translates to:
  /// **'Keep place'**
  String get keepPlace;

  /// No description provided for @backup.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get backup;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @backupNameReset.
  ///
  /// In en, this message translates to:
  /// **'Default name'**
  String get backupNameReset;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @backupSubject.
  ///
  /// In en, this message translates to:
  /// **'OpenTracker backup'**
  String get backupSubject;

  /// No description provided for @backupSavedIn.
  ///
  /// In en, this message translates to:
  /// **'Backup saved in {folder}'**
  String backupSavedIn(String folder);

  /// No description provided for @backupFolderReset.
  ///
  /// In en, this message translates to:
  /// **'Save to Download'**
  String get backupFolderReset;

  /// No description provided for @androidBackup.
  ///
  /// In en, this message translates to:
  /// **'Allow Android to back up my data'**
  String get androidBackup;

  /// No description provided for @showTutorials.
  ///
  /// In en, this message translates to:
  /// **'Tutorials'**
  String get showTutorials;

  /// No description provided for @androidBackupAbout.
  ///
  /// In en, this message translates to:
  /// **'About Android backup'**
  String get androidBackupAbout;

  /// No description provided for @androidBackupInfo.
  ///
  /// In en, this message translates to:
  /// **'Your data remains encrypted with your screen lock, so Google can\'t read it. Set up a new Android phone with the same Google account and your old screen lock, and your data can be restored there'**
  String get androidBackupInfo;

  /// No description provided for @opening.
  ///
  /// In en, this message translates to:
  /// **'Opening'**
  String get opening;

  /// No description provided for @backupSaved.
  ///
  /// In en, this message translates to:
  /// **'Backup saved'**
  String get backupSaved;

  /// No description provided for @backupError.
  ///
  /// In en, this message translates to:
  /// **'Backup failed: {error}'**
  String backupError(String error);

  /// No description provided for @restoreChoiceMessage.
  ///
  /// In en, this message translates to:
  /// **'The app already has data. What should happen to it?'**
  String get restoreChoiceMessage;

  /// No description provided for @restoreDeleteCurrent.
  ///
  /// In en, this message translates to:
  /// **'Delete current'**
  String get restoreDeleteCurrent;

  /// No description provided for @restoreBackUpThenDelete.
  ///
  /// In en, this message translates to:
  /// **'Back up, then delete'**
  String get restoreBackUpThenDelete;

  /// No description provided for @restoreMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge data'**
  String get restoreMerge;

  /// No description provided for @restoreDone.
  ///
  /// In en, this message translates to:
  /// **'Restored'**
  String get restoreDone;

  /// No description provided for @restoreError.
  ///
  /// In en, this message translates to:
  /// **'Restore failed, nothing changed: {error}'**
  String restoreError(String error);

  /// No description provided for @notABackup.
  ///
  /// In en, this message translates to:
  /// **'This file isn\'t a backup'**
  String get notABackup;

  /// No description provided for @openBackup.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get openBackup;

  /// No description provided for @loggedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} logged'**
  String loggedCount(String count);

  /// No description provided for @pinToHome.
  ///
  /// In en, this message translates to:
  /// **'Pin to Home'**
  String get pinToHome;

  /// No description provided for @deleteTracker.
  ///
  /// In en, this message translates to:
  /// **'Delete tracker'**
  String get deleteTracker;

  /// No description provided for @deleteTrackerMessage.
  ///
  /// In en, this message translates to:
  /// **'{name} and everything logged in it are deleted'**
  String deleteTrackerMessage(String name);

  /// No description provided for @biometricLock.
  ///
  /// In en, this message translates to:
  /// **'Biometric lock'**
  String get biometricLock;

  /// No description provided for @deviceNoBiometry.
  ///
  /// In en, this message translates to:
  /// **'This device doesn\'t support biometrics'**
  String get deviceNoBiometry;

  /// No description provided for @biometricEnableReason.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to turn on the app lock'**
  String get biometricEnableReason;

  /// No description provided for @biometricDisableReason.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to turn off the app lock'**
  String get biometricDisableReason;

  /// No description provided for @authFailed.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed'**
  String get authFailed;

  /// No description provided for @biomNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'The sensor is not available'**
  String get biomNotAvailable;

  /// No description provided for @biomNotEnrolled.
  ///
  /// In en, this message translates to:
  /// **'No fingerprint or face is enrolled'**
  String get biomNotEnrolled;

  /// No description provided for @passcodeNotSet.
  ///
  /// In en, this message translates to:
  /// **'No screen lock is set, PIN or pattern'**
  String get passcodeNotSet;

  /// No description provided for @lockedOut.
  ///
  /// In en, this message translates to:
  /// **'Too many failed attempts, try again later'**
  String get lockedOut;

  /// No description provided for @permanentlyLockedOut.
  ///
  /// In en, this message translates to:
  /// **'Locked, use your PIN or pattern'**
  String get permanentlyLockedOut;

  /// No description provided for @authUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Authentication is unavailable'**
  String get authUnavailable;

  /// No description provided for @unlockReason.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to open the app'**
  String get unlockReason;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @hours.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get hours;

  /// No description provided for @minutes.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get minutes;

  /// No description provided for @running.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get running;

  /// No description provided for @newOption.
  ///
  /// In en, this message translates to:
  /// **'New option'**
  String get newOption;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges;

  /// No description provided for @deleteEntry.
  ///
  /// In en, this message translates to:
  /// **'Delete entry'**
  String get deleteEntry;

  /// No description provided for @deleteEntryMessage.
  ///
  /// In en, this message translates to:
  /// **'This entry is removed for good'**
  String get deleteEntryMessage;

  /// No description provided for @entryDeleted.
  ///
  /// In en, this message translates to:
  /// **'Entry deleted'**
  String get entryDeleted;

  /// No description provided for @trackerGone.
  ///
  /// In en, this message translates to:
  /// **'This tracker no longer exists'**
  String get trackerGone;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @pauseTimer.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pauseTimer;

  /// No description provided for @resumeTimer.
  ///
  /// In en, this message translates to:
  /// **'Carry on'**
  String get resumeTimer;

  /// No description provided for @timerDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get timerDone;

  /// No description provided for @discardTimer.
  ///
  /// In en, this message translates to:
  /// **'Discard this timer'**
  String get discardTimer;

  /// No description provided for @discardTimerMessage.
  ///
  /// In en, this message translates to:
  /// **'The time so far isn\'t kept'**
  String get discardTimerMessage;

  /// No description provided for @settingsHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get settingsHome;

  /// No description provided for @sectionThisPeriod.
  ///
  /// In en, this message translates to:
  /// **'This period'**
  String get sectionThisPeriod;

  /// No description provided for @sectionInsights.
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get sectionInsights;

  /// No description provided for @streak.
  ///
  /// In en, this message translates to:
  /// **'Streak'**
  String get streak;

  /// No description provided for @successRate.
  ///
  /// In en, this message translates to:
  /// **'Success rate'**
  String get successRate;

  /// No description provided for @goalBetween.
  ///
  /// In en, this message translates to:
  /// **'{min} to {max} per period'**
  String goalBetween(String min, String max);

  /// No description provided for @goalAtLeast.
  ///
  /// In en, this message translates to:
  /// **'At least {min} per period'**
  String goalAtLeast(String min);

  /// No description provided for @goalAtMost.
  ///
  /// In en, this message translates to:
  /// **'At most {max} per period'**
  String goalAtMost(String max);

  /// No description provided for @takenOf.
  ///
  /// In en, this message translates to:
  /// **'{taken} of {expected}'**
  String takenOf(String taken, String expected);

  /// No description provided for @nextDue.
  ///
  /// In en, this message translates to:
  /// **'Next due {date}'**
  String nextDue(String date);

  /// No description provided for @nothingDueYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing due yet'**
  String get nothingDueYet;

  /// No description provided for @nothingMoreScheduled.
  ///
  /// In en, this message translates to:
  /// **'Nothing more scheduled'**
  String get nothingMoreScheduled;

  /// No description provided for @noEntriesYet.
  ///
  /// In en, this message translates to:
  /// **'No entries yet'**
  String get noEntriesYet;

  /// No description provided for @notEnoughData.
  ///
  /// In en, this message translates to:
  /// **'Not enough data'**
  String get notEnoughData;

  /// No description provided for @hoursValue.
  ///
  /// In en, this message translates to:
  /// **'{n} h'**
  String hoursValue(String n);

  /// No description provided for @sectionNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get sectionNow;

  /// No description provided for @sectionDueToday.
  ///
  /// In en, this message translates to:
  /// **'Due today'**
  String get sectionDueToday;

  /// No description provided for @sectionDoneToday.
  ///
  /// In en, this message translates to:
  /// **'Done today'**
  String get sectionDoneToday;

  /// No description provided for @sectionRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get sectionRunning;

  /// No description provided for @sectionQuickLog.
  ///
  /// In en, this message translates to:
  /// **'Quick log'**
  String get sectionQuickLog;

  /// No description provided for @sectionToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get sectionToday;

  /// No description provided for @nothingLoggedToday.
  ///
  /// In en, this message translates to:
  /// **'Nothing logged yet today'**
  String get nothingLoggedToday;

  /// No description provided for @entryLogged.
  ///
  /// In en, this message translates to:
  /// **'{name} logged'**
  String entryLogged(String name);

  /// No description provided for @takenAt.
  ///
  /// In en, this message translates to:
  /// **'Yes at {time}'**
  String takenAt(String time);

  /// No description provided for @noAt.
  ///
  /// In en, this message translates to:
  /// **'No at {time}'**
  String noAt(String time);

  /// No description provided for @newTracker.
  ///
  /// In en, this message translates to:
  /// **'New tracker'**
  String get newTracker;

  /// No description provided for @editTracker.
  ///
  /// In en, this message translates to:
  /// **'Edit tracker'**
  String get editTracker;

  /// No description provided for @trackerName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get trackerName;

  /// No description provided for @color.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get color;

  /// No description provided for @sectionModules.
  ///
  /// In en, this message translates to:
  /// **'Modules'**
  String get sectionModules;

  /// No description provided for @sectionPresets.
  ///
  /// In en, this message translates to:
  /// **'Presets'**
  String get sectionPresets;

  /// No description provided for @moduleNumber.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get moduleNumber;

  /// No description provided for @moduleDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get moduleDuration;

  /// No description provided for @moduleYesNo.
  ///
  /// In en, this message translates to:
  /// **'Yes or no'**
  String get moduleYesNo;

  /// No description provided for @moduleText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get moduleText;

  /// No description provided for @moduleChoice.
  ///
  /// In en, this message translates to:
  /// **'Choice'**
  String get moduleChoice;

  /// No description provided for @moduleFlag.
  ///
  /// In en, this message translates to:
  /// **'Flag'**
  String get moduleFlag;

  /// No description provided for @removeModule.
  ///
  /// In en, this message translates to:
  /// **'Remove module'**
  String get removeModule;

  /// No description provided for @unit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get unit;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @allowNewOptions.
  ///
  /// In en, this message translates to:
  /// **'New options while logging'**
  String get allowNewOptions;

  /// No description provided for @alwaysShown.
  ///
  /// In en, this message translates to:
  /// **'Always shown'**
  String get alwaysShown;

  /// No description provided for @whenModule.
  ///
  /// In en, this message translates to:
  /// **'When {name} is'**
  String whenModule(String name);

  /// No description provided for @totalCount.
  ///
  /// In en, this message translates to:
  /// **'Entries'**
  String get totalCount;

  /// No description provided for @totalTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get totalTime;

  /// No description provided for @totalNumber.
  ///
  /// In en, this message translates to:
  /// **'A number'**
  String get totalNumber;

  /// No description provided for @aggLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest'**
  String get aggLatest;

  /// No description provided for @aggSum.
  ///
  /// In en, this message translates to:
  /// **'Sum'**
  String get aggSum;

  /// No description provided for @aggAverage.
  ///
  /// In en, this message translates to:
  /// **'Average'**
  String get aggAverage;

  /// No description provided for @aggMin.
  ///
  /// In en, this message translates to:
  /// **'Lowest'**
  String get aggMin;

  /// No description provided for @aggMax.
  ///
  /// In en, this message translates to:
  /// **'Highest'**
  String get aggMax;

  /// No description provided for @basisCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get basisCalendar;

  /// No description provided for @basisRolling.
  ///
  /// In en, this message translates to:
  /// **'Rolling'**
  String get basisRolling;

  /// No description provided for @goalAtLeastHint.
  ///
  /// In en, this message translates to:
  /// **'At least'**
  String get goalAtLeastHint;

  /// No description provided for @goalAtMostHint.
  ///
  /// In en, this message translates to:
  /// **'At most'**
  String get goalAtMostHint;

  /// No description provided for @addPreset.
  ///
  /// In en, this message translates to:
  /// **'Add preset'**
  String get addPreset;

  /// No description provided for @addInsight.
  ///
  /// In en, this message translates to:
  /// **'Add insight'**
  String get addInsight;

  /// No description provided for @pinnedToHome.
  ///
  /// In en, this message translates to:
  /// **'On Home'**
  String get pinnedToHome;

  /// No description provided for @onSchedule.
  ///
  /// In en, this message translates to:
  /// **'Time span'**
  String get onSchedule;

  /// No description provided for @phaseEvery.
  ///
  /// In en, this message translates to:
  /// **'Every how many days'**
  String get phaseEvery;

  /// No description provided for @phaseFor.
  ///
  /// In en, this message translates to:
  /// **'For how many days'**
  String get phaseFor;

  /// No description provided for @addPhase.
  ///
  /// In en, this message translates to:
  /// **'Then another rhythm'**
  String get addPhase;

  /// No description provided for @kindSinceLast.
  ///
  /// In en, this message translates to:
  /// **'Time since the last entry'**
  String get kindSinceLast;

  /// No description provided for @kindLastValue.
  ///
  /// In en, this message translates to:
  /// **'Latest value'**
  String get kindLastValue;

  /// No description provided for @kindTotal.
  ///
  /// In en, this message translates to:
  /// **'Total per day, week or month'**
  String get kindTotal;

  /// No description provided for @kindGroupTotal.
  ///
  /// In en, this message translates to:
  /// **'Totals split by a module'**
  String get kindGroupTotal;

  /// No description provided for @kindTimeOfDay.
  ///
  /// In en, this message translates to:
  /// **'Time of day'**
  String get kindTimeOfDay;

  /// No description provided for @kindCircularTime.
  ///
  /// In en, this message translates to:
  /// **'Average time and consistency'**
  String get kindCircularTime;

  /// No description provided for @kindDailyFirstLast.
  ///
  /// In en, this message translates to:
  /// **'First or last entry of each day'**
  String get kindDailyFirstLast;

  /// No description provided for @kindRatio.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get kindRatio;

  /// No description provided for @kindDistinct.
  ///
  /// In en, this message translates to:
  /// **'Distinct values per period'**
  String get kindDistinct;

  /// No description provided for @kindLongestGap.
  ///
  /// In en, this message translates to:
  /// **'Longest gap in a day'**
  String get kindLongestGap;

  /// No description provided for @kindTrend.
  ///
  /// In en, this message translates to:
  /// **'Trend'**
  String get kindTrend;

  /// No description provided for @kindChange.
  ///
  /// In en, this message translates to:
  /// **'Change per day, week or month'**
  String get kindChange;

  /// No description provided for @sourceHours.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get sourceHours;

  /// No description provided for @sourceOrdinal.
  ///
  /// In en, this message translates to:
  /// **'A choice, scored'**
  String get sourceOrdinal;

  /// No description provided for @sourceProduct.
  ///
  /// In en, this message translates to:
  /// **'Two numbers multiplied'**
  String get sourceProduct;

  /// No description provided for @pickModule.
  ///
  /// In en, this message translates to:
  /// **'Module'**
  String get pickModule;

  /// No description provided for @timesModule.
  ///
  /// In en, this message translates to:
  /// **'Times'**
  String get timesModule;

  /// No description provided for @scoresHint.
  ///
  /// In en, this message translates to:
  /// **'Scores like None=0, All=4'**
  String get scoresHint;

  /// No description provided for @aggDays.
  ///
  /// In en, this message translates to:
  /// **'Days with an entry'**
  String get aggDays;

  /// No description provided for @splitBy.
  ///
  /// In en, this message translates to:
  /// **'Split by'**
  String get splitBy;

  /// No description provided for @ratioOfFilters.
  ///
  /// In en, this message translates to:
  /// **'Share matching the filters'**
  String get ratioOfFilters;

  /// No description provided for @noBreakdown.
  ///
  /// In en, this message translates to:
  /// **'No breakdown'**
  String get noBreakdown;

  /// No description provided for @justTheTime.
  ///
  /// In en, this message translates to:
  /// **'Just the time'**
  String get justTheTime;

  /// No description provided for @itsLength.
  ///
  /// In en, this message translates to:
  /// **'Its length'**
  String get itsLength;

  /// No description provided for @whenItStarts.
  ///
  /// In en, this message translates to:
  /// **'When it starts'**
  String get whenItStarts;

  /// No description provided for @whenItEnds.
  ///
  /// In en, this message translates to:
  /// **'When it ends'**
  String get whenItEnds;

  /// No description provided for @firstOfDay.
  ///
  /// In en, this message translates to:
  /// **'First'**
  String get firstOfDay;

  /// No description provided for @lastOfDay.
  ///
  /// In en, this message translates to:
  /// **'Last'**
  String get lastOfDay;

  /// No description provided for @addFilter.
  ///
  /// In en, this message translates to:
  /// **'Add filter'**
  String get addFilter;

  /// No description provided for @onlyWhere.
  ///
  /// In en, this message translates to:
  /// **'Only where {name} is'**
  String onlyWhere(String name);

  /// No description provided for @presetName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get presetName;

  /// No description provided for @daysCount.
  ///
  /// In en, this message translates to:
  /// **'{n} days'**
  String daysCount(String n);

  /// No description provided for @logged.
  ///
  /// In en, this message translates to:
  /// **'Logged'**
  String get logged;

  /// No description provided for @spreadOver.
  ///
  /// In en, this message translates to:
  /// **'{m} minutes either way, {n} entries'**
  String spreadOver(String m, String n);

  /// No description provided for @rangeTo.
  ///
  /// In en, this message translates to:
  /// **'{a} to {b}'**
  String rangeTo(String a, String b);

  /// No description provided for @addWidget.
  ///
  /// In en, this message translates to:
  /// **'Add widget'**
  String get addWidget;

  /// No description provided for @removeWidget.
  ///
  /// In en, this message translates to:
  /// **'Remove widget'**
  String get removeWidget;

  /// No description provided for @removeWidgetMessage.
  ///
  /// In en, this message translates to:
  /// **'It can be added back from Home'**
  String get removeWidgetMessage;

  /// No description provided for @nothingOnHome.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get nothingOnHome;

  /// No description provided for @pickIcon.
  ///
  /// In en, this message translates to:
  /// **'Pick icon'**
  String get pickIcon;

  /// No description provided for @pickIconTitle.
  ///
  /// In en, this message translates to:
  /// **'Pick an icon'**
  String get pickIconTitle;

  /// No description provided for @searchIcons.
  ///
  /// In en, this message translates to:
  /// **'Search icons or groups'**
  String get searchIcons;

  /// No description provided for @allShort.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allShort;

  /// No description provided for @iconGroupFood.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get iconGroupFood;

  /// No description provided for @iconGroupHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get iconGroupHome;

  /// No description provided for @iconGroupOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get iconGroupOther;

  /// No description provided for @sectionGoals.
  ///
  /// In en, this message translates to:
  /// **'Goals'**
  String get sectionGoals;

  /// No description provided for @noteOn.
  ///
  /// In en, this message translates to:
  /// **'Note on {name}'**
  String noteOn(String name);

  /// No description provided for @tabGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get tabGeneral;

  /// No description provided for @icon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get icon;

  /// No description provided for @recordDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get recordDay;

  /// No description provided for @recordDayTime.
  ///
  /// In en, this message translates to:
  /// **'Day and time'**
  String get recordDayTime;

  /// No description provided for @noTarget.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get noTarget;

  /// No description provided for @decimalsLabel.
  ///
  /// In en, this message translates to:
  /// **'Decimals'**
  String get decimalsLabel;

  /// No description provided for @severalPicks.
  ///
  /// In en, this message translates to:
  /// **'Multiple'**
  String get severalPicks;

  /// No description provided for @weightHint.
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get weightHint;

  /// No description provided for @basisFixed.
  ///
  /// In en, this message translates to:
  /// **'Fixed'**
  String get basisFixed;

  /// No description provided for @severalPerSpan.
  ///
  /// In en, this message translates to:
  /// **'Several entries'**
  String get severalPerSpan;

  /// No description provided for @onePerSpan.
  ///
  /// In en, this message translates to:
  /// **'One entry'**
  String get onePerSpan;

  /// No description provided for @iconGroupTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get iconGroupTime;

  /// No description provided for @iconGroupSleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get iconGroupSleep;

  /// No description provided for @iconGroupBody.
  ///
  /// In en, this message translates to:
  /// **'Body'**
  String get iconGroupBody;

  /// No description provided for @iconGroupFitness.
  ///
  /// In en, this message translates to:
  /// **'Fitness'**
  String get iconGroupFitness;

  /// No description provided for @iconGroupMedicine.
  ///
  /// In en, this message translates to:
  /// **'Medicine'**
  String get iconGroupMedicine;

  /// No description provided for @iconGroupMind.
  ///
  /// In en, this message translates to:
  /// **'Mind'**
  String get iconGroupMind;

  /// No description provided for @iconGroupSocial.
  ///
  /// In en, this message translates to:
  /// **'Social'**
  String get iconGroupSocial;

  /// No description provided for @iconGroupHabits.
  ///
  /// In en, this message translates to:
  /// **'Habits'**
  String get iconGroupHabits;

  /// No description provided for @goalBetweenEntry.
  ///
  /// In en, this message translates to:
  /// **'{min} to {max} per entry'**
  String goalBetweenEntry(String min, String max);

  /// No description provided for @goalAtLeastEntry.
  ///
  /// In en, this message translates to:
  /// **'At least {min} per entry'**
  String goalAtLeastEntry(String min);

  /// No description provided for @goalAtMostEntry.
  ///
  /// In en, this message translates to:
  /// **'At most {max} per entry'**
  String goalAtMostEntry(String max);

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @addModuleChip.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addModuleChip;

  /// No description provided for @minutesValue.
  ///
  /// In en, this message translates to:
  /// **'{n} min'**
  String minutesValue(String n);

  /// No description provided for @spanDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Day} other{Days}}'**
  String spanDays(int count);

  /// No description provided for @spanWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Week} other{Weeks}}'**
  String spanWeeks(int count);

  /// No description provided for @spanMonths.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Month} other{Months}}'**
  String spanMonths(int count);

  /// No description provided for @moduleTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get moduleTitle;

  /// No description provided for @off.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get off;

  /// No description provided for @goalOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get goalOff;

  /// No description provided for @goalPerEntry.
  ///
  /// In en, this message translates to:
  /// **'Per entry'**
  String get goalPerEntry;

  /// No description provided for @goalPerSpan.
  ///
  /// In en, this message translates to:
  /// **'Per span'**
  String get goalPerSpan;

  /// No description provided for @addChoice.
  ///
  /// In en, this message translates to:
  /// **'Add option'**
  String get addChoice;

  /// No description provided for @optionHint.
  ///
  /// In en, this message translates to:
  /// **'Option text'**
  String get optionHint;

  /// No description provided for @tabTargets.
  ///
  /// In en, this message translates to:
  /// **'Targets'**
  String get tabTargets;

  /// No description provided for @targetLabel.
  ///
  /// In en, this message translates to:
  /// **'Target'**
  String get targetLabel;

  /// No description provided for @optionsMinimum.
  ///
  /// In en, this message translates to:
  /// **'A choice needs at least two options'**
  String get optionsMinimum;

  /// No description provided for @primaryModule.
  ///
  /// In en, this message translates to:
  /// **'Primary'**
  String get primaryModule;

  /// No description provided for @startToEnd.
  ///
  /// In en, this message translates to:
  /// **'Start to end'**
  String get startToEnd;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @singleChoice.
  ///
  /// In en, this message translates to:
  /// **'Single'**
  String get singleChoice;

  /// No description provided for @addHeldModule.
  ///
  /// In en, this message translates to:
  /// **'Add a module to this option'**
  String get addHeldModule;

  /// No description provided for @dayOfStart.
  ///
  /// In en, this message translates to:
  /// **'Start day'**
  String get dayOfStart;

  /// No description provided for @dayOfEnd.
  ///
  /// In en, this message translates to:
  /// **'End day'**
  String get dayOfEnd;

  /// No description provided for @searchTrackers.
  ///
  /// In en, this message translates to:
  /// **'Search trackers'**
  String get searchTrackers;

  /// No description provided for @suggestedTrackers.
  ///
  /// In en, this message translates to:
  /// **'Suggested'**
  String get suggestedTrackers;

  /// No description provided for @suggestionsToggle.
  ///
  /// In en, this message translates to:
  /// **'Suggestions'**
  String get suggestionsToggle;

  /// No description provided for @widgetSuggested.
  ///
  /// In en, this message translates to:
  /// **'Suggested now'**
  String get widgetSuggested;

  /// No description provided for @nothingSuggested.
  ///
  /// In en, this message translates to:
  /// **'Nothing suggested now'**
  String get nothingSuggested;

  /// No description provided for @justNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get justNow;

  /// No description provided for @agoValue.
  ///
  /// In en, this message translates to:
  /// **'{time} ago'**
  String agoValue(String time);

  /// No description provided for @daysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day ago} other{{count} days ago}}'**
  String daysAgo(int count);

  /// No description provided for @statsTimeOfDay.
  ///
  /// In en, this message translates to:
  /// **'Time of day'**
  String get statsTimeOfDay;

  /// No description provided for @statsRelations.
  ///
  /// In en, this message translates to:
  /// **'Relations'**
  String get statsRelations;

  /// No description provided for @daysUntil.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{In 1 day} other{In {count} days}}'**
  String daysUntil(int count);

  /// No description provided for @daysValue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String daysValue(int count);

  /// No description provided for @calendarFull.
  ///
  /// In en, this message translates to:
  /// **'Whole month'**
  String get calendarFull;

  /// No description provided for @calendarWeek.
  ///
  /// In en, this message translates to:
  /// **'One week'**
  String get calendarWeek;

  /// No description provided for @sectionLive.
  ///
  /// In en, this message translates to:
  /// **'Running now'**
  String get sectionLive;

  /// No description provided for @sectionLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest'**
  String get sectionLatest;

  /// No description provided for @sectionCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get sectionCalendar;

  /// No description provided for @prevMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get prevMonth;

  /// No description provided for @nextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get nextMonth;

  /// No description provided for @pickMonth.
  ///
  /// In en, this message translates to:
  /// **'Months'**
  String get pickMonth;

  /// No description provided for @sortCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get sortCustom;

  /// No description provided for @sortName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get sortName;

  /// No description provided for @sortLastAdded.
  ///
  /// In en, this message translates to:
  /// **'Last added'**
  String get sortLastAdded;

  /// No description provided for @sortEntryCount.
  ///
  /// In en, this message translates to:
  /// **'Entries'**
  String get sortEntryCount;

  /// No description provided for @sortAscending.
  ///
  /// In en, this message translates to:
  /// **'Asc'**
  String get sortAscending;

  /// No description provided for @sortDescending.
  ///
  /// In en, this message translates to:
  /// **'Desc'**
  String get sortDescending;

  /// No description provided for @homeSections.
  ///
  /// In en, this message translates to:
  /// **'Sections'**
  String get homeSections;

  /// No description provided for @homeTrackerLogs.
  ///
  /// In en, this message translates to:
  /// **'Each tracker'**
  String get homeTrackerLogs;

  /// No description provided for @gapMonths.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 month} other{{count} months}}'**
  String gapMonths(int count);

  /// No description provided for @gapDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String gapDays(int count);

  /// No description provided for @gapHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String gapHours(int count);

  /// No description provided for @gapMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String gapMinutes(int count);

  /// No description provided for @sinceLastEntry.
  ///
  /// In en, this message translates to:
  /// **'Since the last'**
  String get sinceLastEntry;

  /// No description provided for @noLogsOnDay.
  ///
  /// In en, this message translates to:
  /// **'No logs on this day'**
  String get noLogsOnDay;

  /// No description provided for @sectionsOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get sectionsOff;

  /// No description provided for @goalBoundsConflict.
  ///
  /// In en, this message translates to:
  /// **'At least can\'t be above At most'**
  String get goalBoundsConflict;

  /// No description provided for @startTimer.
  ///
  /// In en, this message translates to:
  /// **'Start a timer'**
  String get startTimer;

  /// No description provided for @timerStarted.
  ///
  /// In en, this message translates to:
  /// **'Timer started'**
  String get timerStarted;

  /// No description provided for @chooseTrackerForTimer.
  ///
  /// In en, this message translates to:
  /// **'Choose a tracker'**
  String get chooseTrackerForTimer;

  /// No description provided for @noTimedTracker.
  ///
  /// In en, this message translates to:
  /// **'No tracker has a Duration yet'**
  String get noTimedTracker;

  /// No description provided for @setupMore.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get setupMore;

  /// No description provided for @setupContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get setupContinue;

  /// No description provided for @privacyRead.
  ///
  /// In en, this message translates to:
  /// **'I\'ve read the {policy}'**
  String privacyRead(String policy);

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'privacy policy'**
  String get privacyPolicy;

  /// No description provided for @privacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacyTitle;

  /// No description provided for @privacyOfflineTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing leaves your phone'**
  String get privacyOfflineTitle;

  /// No description provided for @privacyOffline.
  ///
  /// In en, this message translates to:
  /// **'OpenTracker has no account, no servers, no ads and no analytics. Its release build doesn\'t even have permission to use the internet, so Android won\'t let it go online'**
  String get privacyOffline;

  /// No description provided for @privacyDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get privacyDataTitle;

  /// No description provided for @privacyData.
  ///
  /// In en, this message translates to:
  /// **'Your trackers, entries, Journal notes and settings stay only in the app\'s storage on this phone, unless you turn on Android backup. Uninstalling the app deletes them, and deleting an entry or a tracker deletes it for good'**
  String get privacyData;

  /// No description provided for @privacyBackupsTitle.
  ///
  /// In en, this message translates to:
  /// **'Backups'**
  String get privacyBackupsTitle;

  /// No description provided for @privacyBackups.
  ///
  /// In en, this message translates to:
  /// **'A backup is made only when you ask for one: a plain readable file, JSON or Excel, saved where you choose. Where it goes from there is up to you. Android\'s own backup to your Google account is off unless you tick Allow Android to back up my data in Settings, under Data. Ticked, Android copies the app\'s data only when it encrypts it with your screen lock, so Google can\'t read it. Some phone makers\' transfer tools may still copy the app\'s data'**
  String get privacyBackups;

  /// No description provided for @privacyUpdatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Update check'**
  String get privacyUpdatesTitle;

  /// No description provided for @privacyUpdates.
  ///
  /// In en, this message translates to:
  /// **'Only when you tap Check for updates in About, Google Play (not this app) looks for a newer version; Google receives the app\'s version and device details'**
  String get privacyUpdates;

  /// No description provided for @privacyLockTitle.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint lock'**
  String get privacyLockTitle;

  /// No description provided for @privacyLock.
  ///
  /// In en, this message translates to:
  /// **'Your fingerprint is checked by Android itself; the app never sees it'**
  String get privacyLock;

  /// No description provided for @privacyOk.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get privacyOk;

  /// No description provided for @statsHeat.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get statsHeat;

  /// No description provided for @statsGraph.
  ///
  /// In en, this message translates to:
  /// **'Trends'**
  String get statsGraph;

  /// No description provided for @statsBars.
  ///
  /// In en, this message translates to:
  /// **'Amounts'**
  String get statsBars;

  /// No description provided for @statsAllEntries.
  ///
  /// In en, this message translates to:
  /// **'All trackers'**
  String get statsAllEntries;

  /// No description provided for @statsReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get statsReset;

  /// No description provided for @statsAddData.
  ///
  /// In en, this message translates to:
  /// **'Add data'**
  String get statsAddData;

  /// No description provided for @statsFrameDays.
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String statsFrameDays(int count);

  /// No description provided for @statsFrameYear.
  ///
  /// In en, this message translates to:
  /// **'1 year'**
  String get statsFrameYear;

  /// No description provided for @relLookAt.
  ///
  /// In en, this message translates to:
  /// **'Look at'**
  String get relLookAt;

  /// No description provided for @relCompareWith.
  ///
  /// In en, this message translates to:
  /// **'Compare with'**
  String get relCompareWith;

  /// No description provided for @relAnd.
  ///
  /// In en, this message translates to:
  /// **'and'**
  String get relAnd;

  /// No description provided for @relWith.
  ///
  /// In en, this message translates to:
  /// **'With {name}'**
  String relWith(String name);

  /// No description provided for @relWithout.
  ///
  /// In en, this message translates to:
  /// **'Without {name}'**
  String relWithout(String name);

  /// No description provided for @relHigher.
  ///
  /// In en, this message translates to:
  /// **'{name} higher'**
  String relHigher(String name);

  /// No description provided for @relLower.
  ///
  /// In en, this message translates to:
  /// **'{name} lower'**
  String relLower(String name);

  /// No description provided for @relWithAll.
  ///
  /// In en, this message translates to:
  /// **'With all of them'**
  String get relWithAll;

  /// No description provided for @relWithNone.
  ///
  /// In en, this message translates to:
  /// **'With none of them'**
  String get relWithNone;

  /// No description provided for @relOnDays.
  ///
  /// In en, this message translates to:
  /// **'on days with {name}'**
  String relOnDays(String name);

  /// No description provided for @relAfter.
  ///
  /// In en, this message translates to:
  /// **'the day after {name}'**
  String relAfter(String name);

  /// No description provided for @relOnHigher.
  ///
  /// In en, this message translates to:
  /// **'on days with higher {name}'**
  String relOnHigher(String name);

  /// No description provided for @relAfterHigher.
  ///
  /// In en, this message translates to:
  /// **'the day after higher {name}'**
  String relAfterHigher(String name);

  /// No description provided for @relOnAll.
  ///
  /// In en, this message translates to:
  /// **'on days with all of them'**
  String get relOnAll;

  /// No description provided for @relAfterAll.
  ///
  /// In en, this message translates to:
  /// **'the day after all of them'**
  String get relAfterAll;

  /// No description provided for @relMore.
  ///
  /// In en, this message translates to:
  /// **'{diff} more {when}'**
  String relMore(String diff, String when);

  /// No description provided for @relLess.
  ///
  /// In en, this message translates to:
  /// **'{diff} less {when}'**
  String relLess(String diff, String when);

  /// No description provided for @relSame.
  ///
  /// In en, this message translates to:
  /// **'No difference {when}'**
  String relSame(String when);

  /// No description provided for @statsDayEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing on this day'**
  String get statsDayEmpty;

  /// No description provided for @spanYears.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Year} other{Years}}'**
  String spanYears(int count);

  /// No description provided for @statsPatterns.
  ///
  /// In en, this message translates to:
  /// **'Patterns'**
  String get statsPatterns;

  /// No description provided for @statsByWeekday.
  ///
  /// In en, this message translates to:
  /// **'By weekday'**
  String get statsByWeekday;

  /// No description provided for @statsGaps.
  ///
  /// In en, this message translates to:
  /// **'Gaps'**
  String get statsGaps;

  /// No description provided for @statsLast.
  ///
  /// In en, this message translates to:
  /// **'Last'**
  String get statsLast;

  /// No description provided for @statsUsualGap.
  ///
  /// In en, this message translates to:
  /// **'Usual gap'**
  String get statsUsualGap;

  /// No description provided for @statsLongestGap.
  ///
  /// In en, this message translates to:
  /// **'Longest gap'**
  String get statsLongestGap;

  /// No description provided for @statsNoData.
  ///
  /// In en, this message translates to:
  /// **'No data'**
  String get statsNoData;

  /// No description provided for @statsSameDay.
  ///
  /// In en, this message translates to:
  /// **'The same day'**
  String get statsSameDay;

  /// No description provided for @statsNextDay.
  ///
  /// In en, this message translates to:
  /// **'The day after'**
  String get statsNextDay;

  /// No description provided for @statsChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get statsChange;

  /// No description provided for @statsSoFar.
  ///
  /// In en, this message translates to:
  /// **'Both up to the same day'**
  String get statsSoFar;

  /// No description provided for @statsAnswers.
  ///
  /// In en, this message translates to:
  /// **'Answers'**
  String get statsAnswers;

  /// No description provided for @startDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get startDate;

  /// No description provided for @endDate.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get endDate;

  /// No description provided for @endBeforeStart.
  ///
  /// In en, this message translates to:
  /// **'The end is before the start'**
  String get endBeforeStart;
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
      <String>['en', 'fa'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fa':
      return AppLocalizationsFa();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
