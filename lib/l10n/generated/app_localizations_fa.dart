// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Persian (`fa`).
class AppLocalizationsFa extends AppLocalizations {
  AppLocalizationsFa([String locale = 'fa']) : super(locale);

  @override
  String get home => 'خانه';

  @override
  String get statistics => 'آمار';

  @override
  String get trackers => 'ردیاب‌ها';

  @override
  String get journal => 'دفتر یادداشت';

  @override
  String get newNote => 'یادداشت تازه';

  @override
  String get deleteAttachment => 'حذف پیوست';

  @override
  String get toolNumbered => 'فهرست شماره‌دار';

  @override
  String get toolHeader => 'سرتیتر';

  @override
  String get toolTime => 'مهر زمان';

  @override
  String get toolErase => 'پاک کردن خط';

  @override
  String get closeKeyboard => 'بستن صفحه‌کلید';

  @override
  String get toolCheckbox => 'کادر تیک';

  @override
  String get toolList => 'فهرست نقطه‌دار';

  @override
  String get noteWhen => 'زمان';

  @override
  String get tplCustom => 'سفارشی';

  @override
  String get tplSleep => 'خواب';

  @override
  String get tplSleepQuality => 'کیفیت';

  @override
  String get tplWater => 'آب';

  @override
  String get tplWaterAmount => 'مقدار';

  @override
  String get tplWeight => 'وزن';

  @override
  String get tplWorkout => 'ورزش';

  @override
  String get tplWorkoutType => 'نوع';

  @override
  String get tplStrength => 'قدرتی';

  @override
  String get tplCardio => 'هوازی';

  @override
  String get tplStretching => 'کششی';

  @override
  String get tplMood => 'حال‌وهوا';

  @override
  String get tplMoodLevel => 'سطح';

  @override
  String get tplMood1 => 'خیلی پایین';

  @override
  String get tplMood2 => 'پایین';

  @override
  String get tplMood3 => 'معمولی';

  @override
  String get tplMood4 => 'بالا';

  @override
  String get tplMood5 => 'خیلی بالا';

  @override
  String get tplTeeth => 'مراقبت از دندان';

  @override
  String get tplDone => 'انجام شد';

  @override
  String get settings => 'تنظیمات';

  @override
  String get addEntry => 'ثبت تازه';

  @override
  String get addTracker => 'ردیاب تازه';

  @override
  String get backAgainToExit => 'برای خروج دوباره بازگشت را بزنید';

  @override
  String get edit => 'ویرایش';

  @override
  String get close => 'بستن';

  @override
  String get noteLabel => 'یادداشت';

  @override
  String get cancel => 'انصراف';

  @override
  String get delete => 'حذف';

  @override
  String get save => 'ذخیره';

  @override
  String get undo => 'بازگردانی';

  @override
  String get pickDate => 'انتخاب تاریخ';

  @override
  String get today => 'امروز';

  @override
  String get colorPickerTitle => 'انتخاب رنگ';

  @override
  String get colorPickerTabMain => 'اصلی';

  @override
  String get colorPickerTabCustom => 'دلخواه';

  @override
  String get hexLabel => 'کد HEX';

  @override
  String get invalidHexCode => 'کد HEX نامعتبر است';

  @override
  String get persian => 'فارسی';

  @override
  String get english => 'انگلیسی';

  @override
  String get sectionPersonalization => 'شخصی‌سازی';

  @override
  String get sectionData => 'داده‌ها';

  @override
  String get system => 'سیستم';

  @override
  String get light => 'روشن';

  @override
  String get dark => 'تیره';

  @override
  String get themeColors => 'رنگ تم';

  @override
  String get calendarJalali => 'شمسی';

  @override
  String get calendarGregorian => 'میلادی';

  @override
  String get dateOrderDmy => 'روز/ماه/سال';

  @override
  String get dateOrderMdy => 'ماه/روز/سال';

  @override
  String get dateOrderYmd => 'سال/ماه/روز';

  @override
  String get haptics => 'لرزش';

  @override
  String get keepFolds => 'حفظ بازوبسته';

  @override
  String get keepPlace => 'حفظ جایگاه';

  @override
  String get backup => 'پشتیبان';

  @override
  String get restore => 'بازیابی';

  @override
  String get backupNameReset => 'نام پیش‌فرض';

  @override
  String get share => 'اشتراک';

  @override
  String get backupSubject => 'پشتیبان OpenTracker';

  @override
  String backupSavedIn(String folder) {
    return 'پشتیبان در $folder ذخیره شد';
  }

  @override
  String get backupFolderReset => 'ذخیره در دانلود';

  @override
  String get androidBackup => 'اندروید از داده‌هایم پشتیبان بگیرد';

  @override
  String get showTutorials => 'آموزش';

  @override
  String get androidBackupAbout => 'درباره پشتیبان اندروید';

  @override
  String get androidBackupInfo =>
      'داده‌هایتان با قفل صفحه شما رمزشده می‌ماند و گوگل نمی‌تواند آن را بخواند. گوشی اندرویدی تازه را با همان حساب گوگل و قفل صفحه گوشی قبلی راه‌اندازی کنید تا داده‌هایتان آنجا بازگردانده شود';

  @override
  String get opening => 'در حال باز کردن';

  @override
  String get backupSaved => 'پشتیبان ذخیره شد';

  @override
  String backupError(String error) {
    return 'خطا در پشتیبان‌گیری: $error';
  }

  @override
  String get restoreChoiceMessage =>
      'برنامه از قبل داده دارد. با داده‌های فعلی چه کنیم؟';

  @override
  String get restoreDeleteCurrent => 'حذف داده فعلی';

  @override
  String get restoreBackUpThenDelete => 'پشتیبان و حذف';

  @override
  String get restoreMerge => 'ادغام داده‌ها';

  @override
  String get restoreDone => 'بازیابی شد';

  @override
  String restoreError(String error) {
    return 'بازیابی انجام نشد و چیزی تغییر نکرد: $error';
  }

  @override
  String get notABackup => 'این فایل پشتیبان نیست';

  @override
  String get openBackup => 'باز کردن';

  @override
  String loggedCount(String count) {
    return '$count ثبت';
  }

  @override
  String get pinToHome => 'سنجاق به خانه';

  @override
  String get deleteTracker => 'حذف ردیاب';

  @override
  String deleteTrackerMessage(String name) {
    return '$name و هر چه در آن ثبت شده حذف می‌شود';
  }

  @override
  String get biometricLock => 'قفل بیومتریک';

  @override
  String get deviceNoBiometry =>
      'این دستگاه از احراز هویت بیومتریک پشتیبانی نمی‌کند';

  @override
  String get biometricEnableReason =>
      'برای روشن کردن قفل برنامه، هویت خود را تأیید کنید';

  @override
  String get biometricDisableReason =>
      'برای خاموش کردن قفل برنامه، هویت خود را تأیید کنید';

  @override
  String get authFailed => 'تأیید هویت انجام نشد';

  @override
  String get biomNotAvailable => 'حسگر در دسترس نیست';

  @override
  String get biomNotEnrolled => 'هیچ اثر انگشت یا چهره‌ای ثبت نشده است';

  @override
  String get passcodeNotSet => 'قفل صفحه، پین یا الگو، تنظیم نشده است';

  @override
  String get lockedOut => 'تلاش‌های ناموفق زیاد شد، بعداً دوباره امتحان کنید';

  @override
  String get permanentlyLockedOut => 'قفل شد، از پین یا الگوی خود استفاده کنید';

  @override
  String get authUnavailable => 'تأیید هویت در دسترس نیست';

  @override
  String get unlockReason => 'برای باز کردن برنامه، هویت خود را تأیید کنید';

  @override
  String get yes => 'بله';

  @override
  String get no => 'خیر';

  @override
  String get hours => 'ساعت';

  @override
  String get minutes => 'دقیقه';

  @override
  String get running => 'در جریان';

  @override
  String get newOption => 'گزینه تازه';

  @override
  String get add => 'افزودن';

  @override
  String get saveChanges => 'ذخیره تغییرات';

  @override
  String get deleteEntry => 'حذف ورودی';

  @override
  String get deleteEntryMessage => 'این ورودی برای همیشه حذف می‌شود';

  @override
  String get entryDeleted => 'ورودی حذف شد';

  @override
  String get trackerGone => 'این ردیاب دیگر وجود ندارد';

  @override
  String get start => 'شروع';

  @override
  String get stop => 'توقف';

  @override
  String get paused => 'متوقف';

  @override
  String get pauseTimer => 'مکث';

  @override
  String get resumeTimer => 'ادامه';

  @override
  String get timerDone => 'پایان';

  @override
  String get discardTimer => 'دور انداختن این زمان‌سنج';

  @override
  String get discardTimerMessage => 'زمانی که تا الان گذشته نگه داشته نمی‌شود';

  @override
  String get settingsHome => 'خانه';

  @override
  String get sectionThisPeriod => 'این دوره';

  @override
  String get sectionInsights => 'بینش‌ها';

  @override
  String get streak => 'پشت سر هم';

  @override
  String get successRate => 'نرخ موفقیت';

  @override
  String goalBetween(String min, String max) {
    return '$min تا $max در هر دوره';
  }

  @override
  String goalAtLeast(String min) {
    return 'دست‌کم $min در هر دوره';
  }

  @override
  String goalAtMost(String max) {
    return 'حداکثر $max در هر دوره';
  }

  @override
  String takenOf(String taken, String expected) {
    return '$taken از $expected';
  }

  @override
  String nextDue(String date) {
    return 'نوبت بعد $date';
  }

  @override
  String get nothingDueYet => 'هنوز چیزی سررسید نشده';

  @override
  String get nothingMoreScheduled => 'برنامه دیگری نیست';

  @override
  String get noEntriesYet => 'هنوز ورودی‌ای نیست';

  @override
  String get notEnoughData => 'داده کافی نیست';

  @override
  String hoursValue(String n) {
    return '$n ساعت';
  }

  @override
  String get sectionNow => 'اکنون';

  @override
  String get sectionDueToday => 'سررسید امروز';

  @override
  String get sectionDoneToday => 'انجام‌شده امروز';

  @override
  String get sectionRunning => 'در جریان';

  @override
  String get sectionQuickLog => 'ثبت سریع';

  @override
  String get sectionToday => 'امروز';

  @override
  String get nothingLoggedToday => 'امروز هنوز چیزی ثبت نشده';

  @override
  String entryLogged(String name) {
    return '$name ثبت شد';
  }

  @override
  String takenAt(String time) {
    return 'بله، ساعت $time';
  }

  @override
  String noAt(String time) {
    return 'خیر، ساعت $time';
  }

  @override
  String get newTracker => 'ردیاب تازه';

  @override
  String get editTracker => 'ویرایش ردیاب';

  @override
  String get trackerName => 'نام';

  @override
  String get color => 'رنگ';

  @override
  String get sectionModules => 'ماژول‌ها';

  @override
  String get sectionPresets => 'پیش‌تنظیم‌ها';

  @override
  String get moduleNumber => 'عدد';

  @override
  String get moduleDuration => 'مدت';

  @override
  String get moduleYesNo => 'بله یا خیر';

  @override
  String get moduleText => 'متن';

  @override
  String get moduleChoice => 'انتخابی';

  @override
  String get moduleFlag => 'پرچم';

  @override
  String get removeModule => 'حذف ماژول';

  @override
  String get unit => 'واحد';

  @override
  String get required => 'الزامی';

  @override
  String get allowNewOptions => 'گزینه تازه هنگام ثبت';

  @override
  String get alwaysShown => 'همیشه نمایان';

  @override
  String whenModule(String name) {
    return 'وقتی $name برابر است با';
  }

  @override
  String get totalCount => 'ورودی‌ها';

  @override
  String get totalTime => 'زمان';

  @override
  String get totalNumber => 'یک عدد';

  @override
  String get aggLatest => 'آخرین';

  @override
  String get aggSum => 'جمع';

  @override
  String get aggAverage => 'میانگین';

  @override
  String get aggMin => 'کمترین';

  @override
  String get aggMax => 'بیشترین';

  @override
  String get basisCalendar => 'تقویمی';

  @override
  String get basisRolling => 'غلتان';

  @override
  String get goalAtLeastHint => 'دست‌کم';

  @override
  String get goalAtMostHint => 'حداکثر';

  @override
  String get addPreset => 'افزودن پیش‌تنظیم';

  @override
  String get addInsight => 'افزودن بینش';

  @override
  String get pinnedToHome => 'در خانه';

  @override
  String get onSchedule => 'بازه زمانی';

  @override
  String get phaseEvery => 'هر چند روز';

  @override
  String get phaseFor => 'تا چند روز';

  @override
  String get addPhase => 'سپس آهنگی دیگر';

  @override
  String get kindSinceLast => 'زمان از آخرین ورودی';

  @override
  String get kindLastValue => 'آخرین مقدار';

  @override
  String get kindTotal => 'جمع روزانه، هفتگی یا ماهانه';

  @override
  String get kindGroupTotal => 'جمع به تفکیک یک ماژول';

  @override
  String get kindTimeOfDay => 'ساعت روز';

  @override
  String get kindCircularTime => 'میانگین زمان و نظم';

  @override
  String get kindDailyFirstLast => 'اولین یا آخرین ورودی هر روز';

  @override
  String get kindRatio => 'سهم';

  @override
  String get kindDistinct => 'مقادیر متمایز در هر دوره';

  @override
  String get kindLongestGap => 'طولانی‌ترین فاصله در روز';

  @override
  String get kindTrend => 'روند';

  @override
  String get kindChange => 'تغییر روزانه، هفتگی یا ماهانه';

  @override
  String get sourceHours => 'ساعت‌ها';

  @override
  String get sourceOrdinal => 'یک گزینه، با امتیاز';

  @override
  String get sourceProduct => 'حاصل‌ضرب دو عدد';

  @override
  String get pickModule => 'ماژول';

  @override
  String get timesModule => 'ضرب در';

  @override
  String get scoresHint => 'امتیازها مثل هیچ=0، همه=4';

  @override
  String get aggDays => 'روزهای دارای ورودی';

  @override
  String get splitBy => 'تفکیک بر اساس';

  @override
  String get ratioOfFilters => 'سهم ورودی‌های مطابق فیلترها';

  @override
  String get noBreakdown => 'بدون تفکیک';

  @override
  String get justTheTime => 'فقط زمان';

  @override
  String get itsLength => 'طول آن';

  @override
  String get whenItStarts => 'زمان شروع';

  @override
  String get whenItEnds => 'زمان پایان';

  @override
  String get firstOfDay => 'اولین';

  @override
  String get lastOfDay => 'آخرین';

  @override
  String get addFilter => 'افزودن فیلتر';

  @override
  String onlyWhere(String name) {
    return 'فقط وقتی $name';
  }

  @override
  String get presetName => 'نام';

  @override
  String daysCount(String n) {
    return '$n روز';
  }

  @override
  String get logged => 'ثبت شد';

  @override
  String spreadOver(String m, String n) {
    return '$m دقیقه پس و پیش، $n ورودی';
  }

  @override
  String rangeTo(String a, String b) {
    return '$a تا $b';
  }

  @override
  String get addWidget => 'افزودن ویجت';

  @override
  String get removeWidget => 'حذف ویجت';

  @override
  String get removeWidgetMessage => 'می‌شود دوباره از خانه افزودش';

  @override
  String get nothingOnHome => 'هنوز چیزی اینجا نیست';

  @override
  String get pickIcon => 'انتخاب آیکن';

  @override
  String get pickIconTitle => 'انتخاب آیکن';

  @override
  String get searchIcons => 'جستجوی نام انگلیسی آیکن یا نام گروه';

  @override
  String get allShort => 'همه';

  @override
  String get iconGroupFood => 'خوراکی';

  @override
  String get iconGroupHome => 'خانه';

  @override
  String get iconGroupOther => 'سایر';

  @override
  String get sectionGoals => 'هدف‌ها';

  @override
  String noteOn(String name) {
    return 'یادداشت $name';
  }

  @override
  String get tabGeneral => 'عمومی';

  @override
  String get icon => 'آیکن';

  @override
  String get recordDay => 'روز';

  @override
  String get recordDayTime => 'روز و ساعت';

  @override
  String get noTarget => 'هیچ';

  @override
  String get decimalsLabel => 'اعشار';

  @override
  String get severalPicks => 'چندتایی';

  @override
  String get weightHint => 'امتیاز';

  @override
  String get basisFixed => 'ثابت';

  @override
  String get severalPerSpan => 'چند ورودی';

  @override
  String get onePerSpan => 'یک ورودی';

  @override
  String get iconGroupTime => 'زمان';

  @override
  String get iconGroupSleep => 'خواب';

  @override
  String get iconGroupBody => 'بدن';

  @override
  String get iconGroupFitness => 'ورزش';

  @override
  String get iconGroupMedicine => 'دارو';

  @override
  String get iconGroupMind => 'ذهن';

  @override
  String get iconGroupSocial => 'اجتماعی';

  @override
  String get iconGroupHabits => 'عادت‌ها';

  @override
  String goalBetweenEntry(String min, String max) {
    return '$min تا $max در هر ورودی';
  }

  @override
  String goalAtLeastEntry(String min) {
    return 'دست‌کم $min در هر ورودی';
  }

  @override
  String goalAtMostEntry(String max) {
    return 'حداکثر $max در هر ورودی';
  }

  @override
  String get description => 'توضیح';

  @override
  String get addModuleChip => 'افزودن';

  @override
  String minutesValue(String n) {
    return '$n دقیقه';
  }

  @override
  String spanDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'روز',
    );
    return '$_temp0';
  }

  @override
  String spanWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'هفته',
    );
    return '$_temp0';
  }

  @override
  String spanMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ماه',
    );
    return '$_temp0';
  }

  @override
  String get moduleTitle => 'عنوان';

  @override
  String get off => 'خاموش';

  @override
  String get goalOff => 'خاموش';

  @override
  String get goalPerEntry => 'هر ورودی';

  @override
  String get goalPerSpan => 'هر بازه';

  @override
  String get addChoice => 'افزودن گزینه';

  @override
  String get optionHint => 'متن گزینه';

  @override
  String get tabTargets => 'هدف‌ها';

  @override
  String get targetLabel => 'هدف';

  @override
  String get optionsMinimum => 'انتخابی دست‌کم دو گزینه می‌خواهد';

  @override
  String get primaryModule => 'اصلی';

  @override
  String get startToEnd => 'از شروع تا پایان';

  @override
  String get clear => 'پاک کردن';

  @override
  String get singleChoice => 'تکی';

  @override
  String get addHeldModule => 'افزودن ماژول به این گزینه';

  @override
  String get dayOfStart => 'روز شروع';

  @override
  String get dayOfEnd => 'روز پایان';

  @override
  String get searchTrackers => 'جستجوی ردیاب‌ها';

  @override
  String get suggestedTrackers => 'پیشنهادی';

  @override
  String get suggestionsToggle => 'پیشنهادها';

  @override
  String get widgetSuggested => 'پیشنهاد برای الان';

  @override
  String get nothingSuggested => 'فعلاً پیشنهادی نیست';

  @override
  String get justNow => 'همین حالا';

  @override
  String agoValue(String time) {
    return '$time پیش';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count روز پیش',
    );
    return '$_temp0';
  }

  @override
  String get statsTimeOfDay => 'ساعت‌های روز';

  @override
  String get statsRelations => 'ارتباط‌ها';

  @override
  String daysUntil(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count روز دیگر',
    );
    return '$_temp0';
  }

  @override
  String daysValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count روز',
    );
    return '$_temp0';
  }

  @override
  String get calendarFull => 'کل ماه';

  @override
  String get calendarWeek => 'یک هفته';

  @override
  String get sectionLive => 'در جریان';

  @override
  String get sectionLatest => 'آخرین ثبت‌ها';

  @override
  String get sectionCalendar => 'تقویم';

  @override
  String get prevMonth => 'ماه قبل';

  @override
  String get nextMonth => 'ماه بعد';

  @override
  String get pickMonth => 'ماه‌ها';

  @override
  String get sortCustom => 'سفارشی';

  @override
  String get sortName => 'نام';

  @override
  String get sortLastAdded => 'آخرین ثبت';

  @override
  String get sortEntryCount => 'تعداد ثبت';

  @override
  String get sortAscending => 'صعودی';

  @override
  String get sortDescending => 'نزولی';

  @override
  String get homeSections => 'بخش‌ها';

  @override
  String get homeTrackerLogs => 'هر ردیاب';

  @override
  String gapMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ماه',
    );
    return '$_temp0';
  }

  @override
  String gapDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count روز',
    );
    return '$_temp0';
  }

  @override
  String gapHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ساعت',
    );
    return '$_temp0';
  }

  @override
  String gapMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count دقیقه',
    );
    return '$_temp0';
  }

  @override
  String get sinceLastEntry => 'از آخرین ثبت';

  @override
  String get noLogsOnDay => 'در این روز ثبتی نیست';

  @override
  String get sectionsOff => 'خاموش';

  @override
  String get goalBoundsConflict => 'دست‌کم نمی‌تواند از حداکثر بیشتر باشد';

  @override
  String get startTimer => 'شروع زمان‌سنج';

  @override
  String get timerStarted => 'زمان‌سنج شروع شد';

  @override
  String get chooseTrackerForTimer => 'انتخاب ردیاب';

  @override
  String get noTimedTracker => 'هنوز هیچ ردیابی مدت ندارد';

  @override
  String get setupMore => 'گزینه‌های بیشتر';

  @override
  String get setupContinue => 'ادامه';

  @override
  String privacyRead(String policy) {
    return '$policy را خوانده‌ام';
  }

  @override
  String get privacyPolicy => 'سیاست حریم خصوصی';

  @override
  String get privacyTitle => 'حریم خصوصی';

  @override
  String get privacyOfflineTitle => 'هیچ چیز از گوشی شما بیرون نمی‌رود';

  @override
  String get privacyOffline =>
      'OpenTracker حساب کاربری، سرور، تبلیغ و آمارگیری ندارد. نسخهٔ نهایی آن حتی اجازهٔ استفاده از اینترنت را ندارد، پس اندروید نمی‌گذارد آنلاین شود';

  @override
  String get privacyDataTitle => 'داده‌های شما';

  @override
  String get privacyData =>
      'ردیاب‌ها، ثبت‌ها، یادداشت‌های دفتر و تنظیمات شما فقط در حافظهٔ برنامه روی همین گوشی می‌مانند، مگر پشتیبان‌گیری اندروید را روشن کنید. حذف برنامه آن‌ها را پاک می‌کند و حذف یک ثبت یا ردیاب آن را برای همیشه پاک می‌کند';

  @override
  String get privacyBackupsTitle => 'پشتیبان‌ها';

  @override
  String get privacyBackups =>
      'پشتیبان فقط وقتی ساخته می‌شود که بخواهید: یک پروندهٔ ساده و خوانا، JSON یا اکسل، در جایی که خودتان انتخاب می‌کنید. از آن به بعد به هر جا برود با شماست. پشتیبان‌گیری خود اندروید در حساب گوگل شما خاموش است مگر در تنظیمات، بخش داده‌ها، «اندروید از داده‌هایم پشتیبان بگیرد» را تیک بزنید. با تیک، اندروید داده‌های برنامه را فقط وقتی کپی می‌کند که با قفل صفحهٔ شما رمزگذاری شده باشند، پس گوگل نمی‌تواند آن‌ها را بخواند. ابزار انتقال برخی سازندگان گوشی ممکن است باز هم داده‌های برنامه را کپی کند';

  @override
  String get privacyUpdatesTitle => 'بررسی به‌روزرسانی';

  @override
  String get privacyUpdates =>
      'فقط وقتی در بخش درباره «بررسی به‌روزرسانی» را بزنید، گوگل پلی (نه این برنامه) نسخه تازه‌تر را پیدا می‌کند؛ گوگل نسخه برنامه و مشخصات دستگاه را دریافت می‌کند';

  @override
  String get privacyLockTitle => 'قفل اثر انگشت';

  @override
  String get privacyLock =>
      'اثر انگشت شما را خود اندروید بررسی می‌کند و برنامه هرگز آن را نمی‌بیند';

  @override
  String get privacyOk => 'فهمیدم';

  @override
  String get statsHeat => 'فعالیت';

  @override
  String get statsGraph => 'روند';

  @override
  String get statsBars => 'مقدارها';

  @override
  String get statsAllEntries => 'همه ردیاب‌ها';

  @override
  String get statsReset => 'بازنشانی';

  @override
  String get statsAddData => 'افزودن داده';

  @override
  String statsFrameDays(int count) {
    return '$count روز';
  }

  @override
  String get statsFrameYear => 'یک سال';

  @override
  String get relLookAt => 'بررسی';

  @override
  String get relCompareWith => 'مقایسه با';

  @override
  String get relAnd => 'و';

  @override
  String relWith(String name) {
    return 'با $name';
  }

  @override
  String relWithout(String name) {
    return 'بدون $name';
  }

  @override
  String relHigher(String name) {
    return '$name بالاتر';
  }

  @override
  String relLower(String name) {
    return '$name پایین‌تر';
  }

  @override
  String get relWithAll => 'با همه آن‌ها';

  @override
  String get relWithNone => 'بدون هیچ‌کدام';

  @override
  String relOnDays(String name) {
    return 'در روزهای دارای $name';
  }

  @override
  String relAfter(String name) {
    return 'روز پس از $name';
  }

  @override
  String relOnHigher(String name) {
    return 'در روزهای با $name بالاتر';
  }

  @override
  String relAfterHigher(String name) {
    return 'روز پس از $name بالاتر';
  }

  @override
  String get relOnAll => 'در روزهای دارای همه آن‌ها';

  @override
  String get relAfterAll => 'روز پس از همه آن‌ها';

  @override
  String relMore(String diff, String when) {
    return '$when: $diff بیشتر';
  }

  @override
  String relLess(String diff, String when) {
    return '$when: $diff کمتر';
  }

  @override
  String relSame(String when) {
    return '$when: بدون تفاوت';
  }

  @override
  String get statsDayEmpty => 'در این روز چیزی نیست';

  @override
  String spanYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'سال',
    );
    return '$_temp0';
  }

  @override
  String get statsPatterns => 'الگوها';

  @override
  String get statsByWeekday => 'بر اساس روز هفته';

  @override
  String get statsGaps => 'فاصله‌ها';

  @override
  String get statsLast => 'آخرین';

  @override
  String get statsUsualGap => 'فاصله معمول';

  @override
  String get statsLongestGap => 'طولانی‌ترین فاصله';

  @override
  String get statsNoData => 'بدون داده';

  @override
  String get statsSameDay => 'همان روز';

  @override
  String get statsNextDay => 'روز بعد';

  @override
  String get statsChange => 'تغییر';

  @override
  String get statsSoFar => 'هر دو تا همین روز';

  @override
  String get statsAnswers => 'پاسخ‌ها';

  @override
  String get startDate => 'تاریخ شروع';

  @override
  String get endDate => 'تاریخ پایان';

  @override
  String get endBeforeStart => 'پایان پیش از شروع است';
}
