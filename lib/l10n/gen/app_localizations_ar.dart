// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get companionTitle => 'ريموت الجوال';

  @override
  String get companionNetworkNotice =>
      'تحكم بالتطبيق من جوال على شبكة واي فاي نفسها. يبقى الاقتران نشطًا أثناء التصفح والمشاهدة. استخدم شبكة موثوقة؛ اتصال HTTP المحلي غير مشفر. وضع التطبيق في الخلفية أو إغلاقه يلغي الوصول.';

  @override
  String get companionScan =>
      'امسح الرمز بكاميرا الجوال لتصفح القوائم والبحث وتغيير القناة والتحكم بالتشغيل.';

  @override
  String get companionExpires =>
      'ينتهي الاقتران بعد ساعتين. أوقف الوصول ثم فعّله للحصول على رمز جديد.';

  @override
  String get companionCopy => 'نسخ رابط الاقتران';

  @override
  String get companionDisable => 'إيقاف وصول الجوال';

  @override
  String get companionEnable => 'تفعيل ريموت الجوال';

  @override
  String get companionDevices => 'أجهزة استقبال التشغيل';

  @override
  String get companionHandoffNotice =>
      'على الشبكة المحلية فقط: يجب إبقاء التطبيقين مفتوحين على الشبكة نفسها، وتسجيل الدخول بالحساب نفسه ومزامنة الاشتراك. يلزم الإنترنت للتحقق من الحساب. يوافق الجهاز المستقبِل أولًا، ثم يتوقف التشغيل هنا قبل أن يبدأ هناك. يدعم البث المباشر والأفلام والحلقات، ولا يدعم الأرشيف.';

  @override
  String get companionAddDevice => 'إضافة جهاز مستقبِل';

  @override
  String get companionNoDevices => 'لم تتم إضافة جهاز مستقبِل لهذه الجلسة.';

  @override
  String get companionRemoveDevice => 'إزالة الجهاز';

  @override
  String get companionPairInstructions =>
      'افتح «ريموت الجوال» على الجهاز المستقبِل وفعّله، ثم انسخ رابط الاقتران كاملًا والصقه هنا. لا يلزم مسح بالكاميرا داخل التطبيق. تُحفظ الروابط لجلسة التطبيق الحالية فقط.';

  @override
  String get companionPairLink => 'رابط اقتران الجهاز المستقبِل';

  @override
  String get companionSend => 'نقل التشغيل إلى جهاز';

  @override
  String get companionWaiting => 'بانتظار موافقة الجهاز الآخر وبدء التشغيل…';

  @override
  String get companionSent => 'أُرسل طلب التشغيل. تحقق من الجهاز المستقبِل.';

  @override
  String get companionAcceptTitle => 'استقبال التشغيل؟';

  @override
  String get companionAcceptMessage =>
      'يريد جهاز تم التحقق من استخدامه حسابك تشغيل هذا المحتوى هنا. سيستبدل التشغيل الحالي. تنتهي صلاحية الطلب قريبًا.';

  @override
  String get companionAccept => 'قبول التشغيل';

  @override
  String get companionAccountRequired =>
      'سجّل الدخول بالحساب نفسه على الجهازين وزامن الاشتراك قبل النقل.';

  @override
  String get companionDeclined =>
      'رُفض الطلب أو لم يُقبل في الوقت المحدد. استمر التشغيل هنا.';

  @override
  String get companionMissingItem =>
      'المحتوى غير متاح على الجهاز المستقبِل. زامن فهرسه وأعد المحاولة. نقل تشغيل الأرشيف غير مدعوم.';

  @override
  String get companionConnections =>
      'لا يوجد اتصال اشتراك متاح على الجهاز المستقبِل. أغلق بثًا آخر هناك وأعد المحاولة.';

  @override
  String get companionFailed =>
      'تعذر إكمال الطلب. تحقق من الشبكة والحساب ورابط الاقتران. إذا توقف التشغيل هنا، تحقق من الجهاز المستقبِل قبل إعادة التشغيل يدويًا لتجنب استخدام اتصالين.';

  @override
  String get alternativesTitle => 'بدائل القناة';

  @override
  String get alternativesHelp =>
      'نسخ مقترحة من اشتراكاتك. قد يختلف البرنامج واللغة وتأخير البث.';

  @override
  String get alternativesEmpty =>
      'لا توجد بدائل مطابقة في فهارس القنوات المحمّلة.';

  @override
  String get pictureTitle => 'ضبط صورة هذه القناة';

  @override
  String get pictureHelp =>
      'إذا كانت الألوان باهتة أو فاقعة، جرّب مخرج الفيديو الآخر. احتفظ به إذا تحسّنت الصورة؛ يرجع تلقائيًا خلال 15 ثانية. يُحفظ على هذا الجهاز فقط.';

  @override
  String get pictureTryChannel => 'جرّب المخرج الآخر لهذه القناة';

  @override
  String get pictureTryDevice => 'جرّب المخرج الآخر لهذا الجهاز';

  @override
  String get pictureResetChannel => 'استخدم إعداد الجهاز لهذه القناة';

  @override
  String get appTitle => 'مشغّل IPTV';

  @override
  String get commonOk => 'حسناً';

  @override
  String get commonCancel => 'إلغاء';

  @override
  String get commonSave => 'حفظ';

  @override
  String get commonDelete => 'حذف';

  @override
  String get commonBack => 'رجوع';

  @override
  String get commonClose => 'إغلاق';

  @override
  String get commonEdit => 'تعديل';

  @override
  String get commonAdd => 'إضافة';

  @override
  String get commonNext => 'التالي';

  @override
  String get commonDone => 'تم';

  @override
  String get commonYes => 'نعم';

  @override
  String get commonNo => 'لا';

  @override
  String get commonRetry => 'إعادة المحاولة';

  @override
  String get commonLoading => 'جارٍ التحميل…';

  @override
  String get commonEmpty => 'لا يوجد شيء هنا بعد';

  @override
  String get commonErrorGeneric => 'حدث خطأ ما';

  @override
  String get commonUnavailable => 'غير متاح';

  @override
  String get commonCopied => 'تم النسخ';

  @override
  String get commonOn => 'تشغيل';

  @override
  String get commonOff => 'إيقاف';

  @override
  String get commonSearchHint => 'ابحث في القنوات والأفلام والمسلسلات';

  @override
  String get commonPressBackAgainToExit => 'اضغط رجوع مرة أخرى للخروج';

  @override
  String get onboardingWelcomeTitle => 'أهلاً بك';

  @override
  String get onboardingWelcomeBody =>
      'شاهد مصادر IPTV الخاصة بك على التلفزيون والجوال والكمبيوتر.';

  @override
  String get onboardingChooseLanguage => 'اختر اللغة';

  @override
  String get onboardingDisclaimer => 'التطبيق مشغّل فقط ولا يوفّر أي محتوى.';

  @override
  String get onboardingLearnMore => 'اعرف أكثر';

  @override
  String get onboardingGetStarted => 'ابدأ';

  @override
  String get onboardingAddSourceTitle => 'أضف مصدراً';

  @override
  String get onboardingAddSourceBody =>
      'أضف رابط M3U أو ملف M3U أو بيانات Xtream Codes من مزوّد يحق لك استخدامه.';

  @override
  String get onboardingSkip => 'لاحقاً';

  @override
  String get sourceTypeM3uUrl => 'رابط M3U';

  @override
  String get sourceTypeM3uUrlHint =>
      'رابط قائمة تشغيل، ينتهي عادةً بامتداد m3u أو m3u8';

  @override
  String get sourceTypeM3uFile => 'ملف M3U';

  @override
  String get sourceTypeM3uFileHint => 'ملف قائمة تشغيل محفوظ على هذا الجهاز';

  @override
  String get sourceTypeXtream => 'Xtream Codes';

  @override
  String get sourceTypeXtreamHint => 'عنوان الخادم واسم المستخدم وكلمة المرور';

  @override
  String get fieldName => 'الاسم';

  @override
  String get fieldNameHint => 'مثال: البيت';

  @override
  String get fieldServer => 'الخادم';

  @override
  String get fieldServerHint => 'http://example.com:8080';

  @override
  String get fieldUsername => 'اسم المستخدم';

  @override
  String get fieldPassword => 'كلمة المرور';

  @override
  String get fieldShowPassword => 'إظهار كلمة المرور';

  @override
  String get fieldHidePassword => 'إخفاء كلمة المرور';

  @override
  String get fieldPlaylistUrl => 'رابط القائمة';

  @override
  String get fieldPlaylistUrlHint => 'http://example.com/playlist.m3u';

  @override
  String get fieldFile => 'الملف';

  @override
  String get fieldChooseFile => 'اختر ملفاً';

  @override
  String get fieldNoFileChosen => 'لم يتم اختيار ملف';

  @override
  String get fieldUserAgent => 'وكيل المستخدم (User-Agent)';

  @override
  String get fieldUserAgentCustom => 'مخصّص';

  @override
  String get fieldReferer => 'المُحيل (Referer)';

  @override
  String get fieldEpgUrl => 'رابط دليل البرامج (EPG)';

  @override
  String get fieldEpgUrlHint => 'رابط دليل XMLTV (اختياري)';

  @override
  String get fieldLiveFormat => 'صيغة البث المباشر';

  @override
  String get liveFormatTs => '⁦MPEG-TS (.ts)⁩';

  @override
  String get liveFormatHls => '⁦HLS (.m3u8)⁩';

  @override
  String get fieldAdvancedOptions => 'خيارات متقدمة';

  @override
  String get fieldRequired => 'هذا الحقل مطلوب';

  @override
  String get fieldOptional => 'اختياري';

  @override
  String get typeOnYourPhone => 'اكتب من جوالك';

  @override
  String get testAndSave => 'اختبار وحفظ';

  @override
  String get validating => 'جارٍ التحقق…';

  @override
  String get errorInvalidUrl =>
      'رابط غير صالح. يجب أن يبدأ بـ ⁦http://⁩ أو ⁦https://⁩.';

  @override
  String get errorUnreachable =>
      'تعذّر الوصول إلى الخادم. تحقّق من العنوان ومن اتصالك بالإنترنت.';

  @override
  String get errorTimeout =>
      'استغرق الخادم وقتاً طويلاً في الرد. حاول مرة أخرى لاحقاً.';

  @override
  String get errorAuthFailed => 'اسم المستخدم أو كلمة المرور غير صحيحة.';

  @override
  String errorExpired(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'انتهى هذا الاشتراك بتاريخ $dateString.';
  }

  @override
  String get errorBanned => 'حظر المزوّد هذا الحساب.';

  @override
  String get errorDisabled => 'هذا الحساب معطّل.';

  @override
  String get errorNotM3u => 'المحتوى ليس قائمة تشغيل M3U صالحة.';

  @override
  String get errorFileRead => 'تعذّرت قراءة الملف.';

  @override
  String get errorCatalogIncomplete =>
      'وصلت بعض القوائم فارغة، فاحتفظنا بالقوائم السابقة. حاول مرة أخرى لاحقًا.';

  @override
  String errorHttpStatus(int code) {
    return 'أعاد الخادم الخطأ $code.';
  }

  @override
  String get importTitle => 'جارٍ استيراد المصدر';

  @override
  String importLiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة مباشرة',
      many: '$count قناة مباشرة',
      few: '$count قنوات مباشرة',
      two: 'قناتان مباشرتان',
      one: 'قناة مباشرة واحدة',
      zero: 'لا توجد قنوات مباشرة',
    );
    return '$_temp0';
  }

  @override
  String importMoviesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count فيلم',
      many: '$count فيلماً',
      few: '$count أفلام',
      two: 'فيلمان',
      one: 'فيلم واحد',
      zero: 'لا توجد أفلام',
    );
    return '$_temp0';
  }

  @override
  String importSeriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مسلسل',
      many: '$count مسلسلاً',
      few: '$count مسلسلات',
      two: 'مسلسلان',
      one: 'مسلسل واحد',
      zero: 'لا توجد مسلسلات',
    );
    return '$_temp0';
  }

  @override
  String get importGuide => 'جارٍ تحميل دليل البرامج…';

  @override
  String get importCancel => 'إلغاء الاستيراد';

  @override
  String get importDone => 'اكتمل الاستيراد';

  @override
  String get importFailed => 'فشل الاستيراد';

  @override
  String get navLive => 'مباشر';

  @override
  String get navGuide => 'الدليل';

  @override
  String get navMovies => 'أفلام';

  @override
  String get navSeries => 'مسلسلات';

  @override
  String get navSearch => 'بحث';

  @override
  String get navFavorites => 'المفضلة';

  @override
  String get navSettings => 'الإعدادات';

  @override
  String get navSources => 'المصادر';

  @override
  String get navMore => 'المزيد';

  @override
  String get navSwitchSource => 'تبديل المصدر';

  @override
  String get liveAllChannels => 'كل القنوات';

  @override
  String get liveFavorites => 'المفضلة';

  @override
  String get liveRecent => 'الأخيرة';

  @override
  String get liveCategories => 'الفئات';

  @override
  String get liveNoProgrammeInfo => 'لا توجد معلومات عن البرنامج';

  @override
  String get liveNow => 'الآن';

  @override
  String get liveNext => 'التالي';

  @override
  String liveNowTitle(String title) {
    return 'الآن: ⁨$title⁩';
  }

  @override
  String liveNextTitle(String title) {
    return 'التالي: ⁨$title⁩';
  }

  @override
  String liveChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة',
      many: '$count قناة',
      few: '$count قنوات',
      two: 'قناتان',
      one: 'قناة واحدة',
      zero: 'لا توجد قنوات',
    );
    return '$_temp0';
  }

  @override
  String get liveNoChannels => 'لا توجد قنوات في هذه الفئة';

  @override
  String get liveAddFavorite => 'إضافة إلى المفضلة';

  @override
  String get liveRemoveFavorite => 'إزالة من المفضلة';

  @override
  String get liveHideCategory => 'إخفاء الفئة';

  @override
  String get liveAssignGuideChannel => 'ربط بقناة في الدليل';

  @override
  String get livePlayWithOtherPlayer => 'التشغيل بالمشغّل الآخر';

  @override
  String liveChannelNumber(int number) {
    return 'القناة $number';
  }

  @override
  String get guideToday => 'اليوم';

  @override
  String get guideTomorrow => 'غداً';

  @override
  String get guideNow => 'الآن';

  @override
  String get guideRefresh => 'تحديث الدليل';

  @override
  String get guideUpdating => 'جارٍ تحديث الدليل…';

  @override
  String get guideEmpty =>
      'لا توجد بيانات للدليل بعد. أضف رابط EPG من الإعدادات.';

  @override
  String guideUpdated(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'تم تحديث الدليل $dateString';
  }

  @override
  String get guideYesterday => 'أمس';

  @override
  String get guideCatchup => 'إعادة المشاهدة';

  @override
  String get guideWatchCatchup => 'مشاهدة الإعادة';

  @override
  String guideCatchupExpired(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'خارج مدة الإعادة ($days يوم)',
      many: 'خارج مدة الإعادة ($days يوماً)',
      few: 'خارج مدة الإعادة ($days أيام)',
      two: 'خارج مدة الإعادة (يومين)',
      one: 'خارج مدة الإعادة (يوم واحد)',
    );
    return '$_temp0';
  }

  @override
  String get guideSearch => 'بحث في الدليل';

  @override
  String get guideSearchHint => 'ابحث في البرامج بالعنوان أو الوصف';

  @override
  String guideSearchEmpty(String query) {
    return 'لا توجد برامج تطابق «⁨$query⁩»';
  }

  @override
  String get guideSearchUpcoming => 'قادم';

  @override
  String get guideSearchPast => 'سابق';

  @override
  String get guideReminders => 'التذكيرات';

  @override
  String guideRemindersCount(int count) {
    return 'التذكيرات ($count)';
  }

  @override
  String get guideSetReminder => 'تعيين تذكير';

  @override
  String get guideRemoveReminder => 'إزالة التذكير';

  @override
  String guideReminderSet(String title) {
    return 'تم تعيين تذكير لـ «⁨$title⁩»';
  }

  @override
  String get guideReminderRemoved => 'تمت إزالة التذكير';

  @override
  String get guideRemindersEmpty =>
      'لا توجد تذكيرات بعد. اختر برنامجاً قادماً في الدليل لتعيين تذكير.';

  @override
  String get guideReminderDueTitle => 'البرنامج يبدأ الآن';

  @override
  String get guideReminderDismiss => 'تجاهل';

  @override
  String get guideReminderBadge => 'تذكير';

  @override
  String get vodContinueWatching => 'متابعة المشاهدة';

  @override
  String get vodPlay => 'تشغيل';

  @override
  String vodResumeFrom(String time) {
    return 'استكمال من $time';
  }

  @override
  String get vodStartOver => 'من البداية';

  @override
  String get vodSeasons => 'المواسم';

  @override
  String get vodEpisodes => 'الحلقات';

  @override
  String vodSeasonN(int n) {
    return 'الموسم $n';
  }

  @override
  String vodEpisodeN(int n) {
    return 'الحلقة $n';
  }

  @override
  String vodEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count حلقة',
      many: '$count حلقة',
      few: '$count حلقات',
      two: 'حلقتان',
      one: 'حلقة واحدة',
      zero: 'لا توجد حلقات',
    );
    return '$_temp0';
  }

  @override
  String vodNextEpisodeIn(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: 'الحلقة التالية خلال $seconds ثانية',
      many: 'الحلقة التالية خلال $seconds ثانية',
      few: 'الحلقة التالية خلال $seconds ثوانٍ',
      two: 'الحلقة التالية خلال ثانيتين',
      one: 'الحلقة التالية خلال ثانية واحدة',
      zero: 'الحلقة التالية الآن',
    );
    return '$_temp0';
  }

  @override
  String get vodNextEpisode => 'الحلقة التالية';

  @override
  String vodMinutes(int minutes) {
    return '$minutes د';
  }

  @override
  String get vodNoEpisodes => 'لا توجد حلقات متاحة';

  @override
  String get vodWatched => 'تمت المشاهدة';

  @override
  String get vodAddFavorite => 'إضافة إلى المفضلة';

  @override
  String get vodRemoveFavorite => 'إزالة من المفضلة';

  @override
  String get playerAudio => 'الصوت';

  @override
  String get playerSubtitles => 'الترجمة';

  @override
  String get playerOff => 'إيقاف';

  @override
  String get playerAspectRatio => 'نسبة العرض';

  @override
  String get aspectFit => 'ملاءمة';

  @override
  String get aspectFill => 'ملء الشاشة';

  @override
  String get aspectStretch => 'تمديد';

  @override
  String get aspect16x9 => '16:9';

  @override
  String get aspect4x3 => '4:3';

  @override
  String get playerSwitchPlayer => 'تبديل المشغّل';

  @override
  String get playerStats => 'الإحصائيات';

  @override
  String get playerFullscreen => 'شاشة كاملة';

  @override
  String get playerExitFullscreen => 'خروج من الشاشة الكاملة';

  @override
  String get playerFavorite => 'المفضلة';

  @override
  String get playerGuide => 'الدليل';

  @override
  String get playerChannels => 'القنوات';

  @override
  String get playerDetach => 'نافذة منفصلة';

  @override
  String get playerDetachFailed => 'تعذّر فتح النافذة المنفصلة.';

  @override
  String detachInUseTitle(String channel) {
    return '«⁨$channel⁩» تُعرض في نافذة منفصلة';
  }

  @override
  String get detachInUseMessage =>
      'اشتراكك لا يسمح بتشغيل قناة ثانية في الوقت نفسه.';

  @override
  String get detachInUseMessageVod =>
      'اشتراكك لا يسمح بتشغيل هذا مع قناة النافذة في الوقت نفسه.';

  @override
  String get detachPlayInWindow => 'شغّل هذه القناة في النافذة بدلاً منها';

  @override
  String get detachCloseWindow => 'أغلق النافذة وشغّلها هنا';

  @override
  String get detachPlayInWindowFailed => 'تعذّر التشغيل في النافذة المنفصلة.';

  @override
  String get playerWaitStopsTitle => 'بانتظار الاتصال';

  @override
  String get playerWaitStopsMessage =>
      'البث السابق للاشتراك ما زال يُغلَق. سيُفتح هذا فور إغلاقه.';

  @override
  String get viewerMute => 'كتم الصوت';

  @override
  String get viewerUnmute => 'إلغاء كتم الصوت';

  @override
  String get viewerVolume => 'مستوى الصوت';

  @override
  String get viewerPin => 'فوق كل النوافذ';

  @override
  String get viewerUnpin => 'إلغاء التثبيت فوق النوافذ';

  @override
  String get viewerCompact => 'نافذة صغيرة';

  @override
  String get viewerNormalSize => 'الحجم العادي';

  @override
  String get viewerInUseMainWindow =>
      'اتصال الاشتراك مستخدم في النافذة الرئيسية.';

  @override
  String get viewerInUseOtherWindow =>
      'اتصال الاشتراك مستخدم في نافذة منفصلة أخرى.';

  @override
  String get playerPictureInPicture => 'صورة داخل صورة';

  @override
  String get playerPipUnavailable =>
      'تعذّر فتح صورة داخل صورة. تحقّق من إذن صورة داخل صورة للتطبيق في إعدادات أندرويد.';

  @override
  String get multiviewRemoteHint =>
      'اضغط يمينًا أو يسارًا لاختيار الشاشة وسماع صوتها، وموافق لفتحها، ولأسفل لعرض خيارات القناة.';

  @override
  String get playerSplitScreen => 'تقسيم الشاشة';

  @override
  String get multiviewAddChannel => 'أضف قناة';

  @override
  String get multiviewChangeChannel => 'غيّر القناة';

  @override
  String get multiviewRemoveChannel => 'أزل القناة';

  @override
  String get multiviewTwoChannels => 'قناتان';

  @override
  String get multiviewFourChannels => '4 قنوات';

  @override
  String get multiviewSource => 'المصدر';

  @override
  String multiviewTile(int tile) {
    return 'الخانة $tile';
  }

  @override
  String get multiviewNoConnectionTitle => 'لا يوجد اتصال متاح';

  @override
  String multiviewInUseTile(String source, int tile) {
    return 'اشتراك «⁨$source⁩» يسمح باتصال واحد فقط، وهو مستخدم الآن في الخانة $tile. اختر قناة من مصدر آخر، أو قم بترقية اشتراكك.';
  }

  @override
  String multiviewInUseWindow(String source) {
    return 'اشتراك «⁨$source⁩» يسمح باتصال واحد فقط، وهو مستخدم الآن في نافذة منفصلة. اختر قناة من مصدر آخر، أو قم بترقية اشتراكك.';
  }

  @override
  String multiviewInUseMany(String source, int limit) {
    return 'عدد الاتصالات المسموح بها في اشتراك «⁨$source⁩» هو $limit، وكلها مستخدمة الآن. اختر قناة من مصدر آخر، أو قم بترقية اشتراكك.';
  }

  @override
  String multiviewInUseManyAt(String source, int limit, String places) {
    return 'عدد الاتصالات المسموح بها في اشتراك «⁨$source⁩» هو $limit، وكلها مستخدمة الآن في $places. اختر قناة من مصدر آخر، أو قم بترقية اشتراكك.';
  }

  @override
  String multiviewPlaceTile(int tile) {
    return 'الخانة $tile';
  }

  @override
  String multiviewPlaceWindows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count نافذة منفصلة',
      many: '$count نافذة منفصلة',
      few: '$count نوافذ منفصلة',
      two: 'نافذتين منفصلتين',
      one: 'نافذة منفصلة',
    );
    return '$_temp0';
  }

  @override
  String get multiviewPlacesSeparator => ' و';

  @override
  String multiviewPlacesAnd(String first, String last) {
    return '$first و$last';
  }

  @override
  String get multiviewShowAll => 'عرض كل الخانات';

  @override
  String get playerLive => 'مباشر';

  @override
  String get playerBuffering => 'جارٍ التخزين المؤقت…';

  @override
  String playerReconnecting(int n, int max) {
    return 'جارٍ إعادة الاتصال… ($n/$max)';
  }

  @override
  String get playerPlaybackFailed => 'تعذّر التشغيل';

  @override
  String get playerRetry => 'إعادة المحاولة';

  @override
  String get playerTryOtherFormat => 'جرّب صيغة أخرى';

  @override
  String get playerCopyReport => 'نسخ التقرير';

  @override
  String get playerSubtitlesNeedMpv => 'الترجمة تحتاج مشغّل mpv.';

  @override
  String playerTrackN(int n) {
    return 'المسار $n';
  }

  @override
  String get statsEngine => 'المشغّل';

  @override
  String get statsCodec => 'الترميز';

  @override
  String get statsResolution => 'الدقة';

  @override
  String get statsFirstFrame => 'زمن ظهور أول إطار';

  @override
  String get statsDroppedFrames => 'الإطارات المفقودة';

  @override
  String get settingsGeneral => 'عام';

  @override
  String get settingsLanguage => 'اللغة';

  @override
  String get languageAuto => 'تلقائي (لغة النظام)';

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageEnglish => 'English';

  @override
  String get settingsDeviceMode => 'وضع الجهاز';

  @override
  String get deviceModeAuto => 'تلقائي';

  @override
  String get deviceModeTv => 'تلفزيون';

  @override
  String get deviceModePhone => 'جوال';

  @override
  String get settingsLiteMode => 'الوضع الخفيف';

  @override
  String get settingsLiteModeHint =>
      'ذاكرة مؤقتة أصغر وصور أقل للأجهزة التي ذاكرتها 2 جيجابايت أو أقل.';

  @override
  String get settingsPlayer => 'المشغّل';

  @override
  String get settingsPlayLastChannelOnStart => 'تشغيل آخر قناة عند فتح التطبيق';

  @override
  String get settingsLiveEngine => 'مشغّل البث المباشر';

  @override
  String get settingsVodEngine => 'مشغّل الأفلام والمسلسلات';

  @override
  String get engineAuto => 'تلقائي';

  @override
  String get engineExo => 'ExoPlayer';

  @override
  String get engineMpv => 'mpv';

  @override
  String get settingsExoViewType => 'طريقة عرض ExoPlayer';

  @override
  String get viewTypeTexture => 'Texture';

  @override
  String get viewTypePlatform => 'Platform view';

  @override
  String get settingsHardwareDecoding => 'فك الترميز بالعتاد';

  @override
  String get settingsPreferredAudioLanguage => 'لغة الصوت المفضّلة';

  @override
  String get settingsGuide => 'دليل البرامج';

  @override
  String get settingsEpgUrls => 'روابط الدليل';

  @override
  String get settingsEpgOffset => 'فرق توقيت الدليل';

  @override
  String settingsEpgOffsetMinutes(int minutes) {
    return '$minutes دقيقة';
  }

  @override
  String get settingsRefresh => 'تحديث';

  @override
  String get settingsAddSource => 'إضافة مصدر';

  @override
  String get settingsEditSource => 'تعديل المصدر';

  @override
  String get settingsDeleteSource => 'حذف المصدر';

  @override
  String settingsDeleteSourceConfirm(String name) {
    return 'هل تريد حذف «⁨$name⁩»؟ ستُحذف قنواته ومفضلته وسجل المشاهدة من هذا الجهاز.';
  }

  @override
  String settingsDeleteSourceConfirmSynced(String name) {
    return 'هل تريد حذف «⁨$name⁩»؟ ستُحذف قنواته ومفضلته وقوائمه وسجل المشاهدة من هذا الجهاز ومن أجهزتك الأخرى المرتبطة بحسابك.';
  }

  @override
  String get settingsSetActive => 'تعيين كمصدر نشط';

  @override
  String get settingsActive => 'نشط';

  @override
  String settingsAccountExpires(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'ينتهي الاشتراك في $dateString';
  }

  @override
  String get settingsAccountNoExpiry => 'بدون تاريخ انتهاء';

  @override
  String get settingsExpiresSoon => 'اشتراكك سينتهي قريباً';

  @override
  String settingsExpiresInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'ينتهي خلال $days يوم',
      many: 'ينتهي خلال $days يوماً',
      few: 'ينتهي خلال $days أيام',
      two: 'ينتهي خلال يومين',
      one: 'ينتهي خلال يوم واحد',
      zero: 'ينتهي اليوم',
    );
    return '$_temp0';
  }

  @override
  String settingsLastUpdated(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'آخر تحديث $dateString';
  }

  @override
  String get settingsNoSources => 'لا توجد مصادر بعد.';

  @override
  String get settingsHelpLegal => 'المساعدة والمعلومات القانونية';

  @override
  String get settingsDiagnostics => 'التشخيص';

  @override
  String get settingsAbout => 'حول التطبيق';

  @override
  String settingsVersion(String version) {
    return 'الإصدار ⁦$version⁩';
  }

  @override
  String get settingsLicenses => 'تراخيص البرمجيات مفتوحة المصدر';

  @override
  String get settingsCheckForUpdates => 'التحقق من وجود تحديث';

  @override
  String get helpTitle => 'المساعدة والمعلومات القانونية';

  @override
  String get helpAsOf => 'حتى عام 2026';

  @override
  String get helpLegalBody =>
      'التطبيق مشغّل فقط وما فيه أي قنوات؛ أنت تضيف رابط M3U أو بيانات Xtream من مصدر يحق لك استخدامه. مصادر مجانية نظامية: قوائم iptv-org العامة (روابط تنشرها القنوات نفسها، وبعضها يتوقف أو يكون محجوب جغرافياً)، أو جهاز الاستقبال الفضائي حقك إذا يصدّر M3U. تطبيقات رسمية مجانية: «الأولى»، والباقة المجانية في «شاهد»، و«ثمانية». الاشتراكات المدفوعة النظامية (شاهد ⁦VIP⁩، ⁦TOD by beIN⁩، ⁦stc tv⁩، ⁦OSN+⁩) تشتغل من تطبيقاتها الرسمية فقط وما تعطيك رابط M3U أو Xtream. انتبه من «اشتراكات IPTV» الرخيصة اللي تُباع في الواتساب والتلقرام: غالباً غير مرخّصة، ونظام حقوق المؤلف الجديد (نافذ من أغسطس 2026) يشدّد العقوبات، وفيها خطر احتيال وبرمجيات ضارة.';

  @override
  String get helpWarningSignsTitle => 'علامات البائع غير المرخّص';

  @override
  String get helpWarningSigns =>
      '• آلاف القنوات المدفوعة مقابل اشتراك سنوي رخيص\n• البيع عن طريق الواتساب أو التلقرام أو إعلانات مواقع التواصل\n• كود Xtream أو رابط M3U بدل تطبيق رسمي\n• لا يوجد سجل تجاري ولا فاتورة ضريبية';

  @override
  String get helpNotLegalAdvice => 'هذه معلومات عامة وليست استشارة قانونية.';

  @override
  String get diagTitle => 'التشخيص';

  @override
  String get diagDevice => 'الجهاز';

  @override
  String get diagTvSignals => 'مؤشرات التلفزيون';

  @override
  String get diagAbis => 'المعماريات (ABIs)';

  @override
  String get diagMemory => 'الذاكرة';

  @override
  String diagRamMb(int mb) {
    return '$mb ميجابايت من الذاكرة';
  }

  @override
  String get diagDecoders => 'مفكّكات الترميز';

  @override
  String get diagSupported => 'مدعوم';

  @override
  String get diagNotSupported => 'غير مدعوم';

  @override
  String get diagEngineTest => 'اختبار المشغّل';

  @override
  String get diagRunTest => 'تشغيل الاختبار';

  @override
  String diagFirstFrameMs(int ms) {
    return 'أول إطار خلال $ms ملّي ثانية';
  }

  @override
  String get diagTestPassed => 'نجح';

  @override
  String get diagTestFailed => 'فشل';

  @override
  String get diagLog => 'آخر السجلات';

  @override
  String get diagCopyReport => 'نسخ التقرير';

  @override
  String get diagShowQr => 'عرض رمز QR';

  @override
  String get lanScanWithPhone => 'امسح الرمز بجوالك';

  @override
  String get lanSameNetwork =>
      'يجب أن يكون جوالك متصلاً بشبكة الواي فاي نفسها المتصل بها هذا الجهاز.';

  @override
  String lanOrOpen(String url) {
    return 'أو افتح ⁦$url⁩';
  }

  @override
  String get lanWaitingForInput => 'بانتظار الإدخال…';

  @override
  String get lanReceived => 'تم الاستلام';

  @override
  String get lanCodeExpired => 'انتهت صلاحية الرمز. ابدأ من جديد.';

  @override
  String get lanNoNetwork => 'لم يتم العثور على شبكة محلية.';

  @override
  String get favoritesEmpty =>
      'لا توجد مفضلة بعد. اختر «إضافة إلى المفضلة» من خيارات أي قناة.';

  @override
  String searchNoResults(String query) {
    return 'لا توجد نتائج لـ «⁨$query⁩»';
  }

  @override
  String get searchChannels => 'القنوات';

  @override
  String get searchMovies => 'الأفلام';

  @override
  String get searchSeries => 'المسلسلات';

  @override
  String get errorExpiredNoDate => 'انتهى هذا الاشتراك.';

  @override
  String get sourcesEditorType => 'نوع المصدر';

  @override
  String get sourcesKeepPassword =>
      'اتركه فارغاً للاحتفاظ بكلمة المرور المحفوظة.';

  @override
  String get sourcesReenterUrl =>
      'بيانات الدخول المحفوظة مخفية. أدخل الرابط كاملاً مرة أخرى.';

  @override
  String get sourcesXtreamLinkTitle => 'هذا رابط Xtream Codes';

  @override
  String get sourcesXtreamLinkBody =>
      'احفظه كمصدر Xtream Codes لتحصل على تفاصيل الأفلام والمسلسلات، ودليل مختصر لكل قناة، ودليل البرامج من المزوّد.';

  @override
  String get sourcesXtreamLinkConvert => 'التحويل إلى Xtream Codes';

  @override
  String get sourcesXtreamLinkConverted =>
      'تم التحويل إلى Xtream Codes. راجع البيانات ثم اضغط «اختبار وحفظ».';

  @override
  String get sourcesUserAgentDefault => 'الافتراضي';

  @override
  String get sourcesReceivedFromPhone => 'تم الاستلام من جوالك.';

  @override
  String get sourcesNoFilePicker =>
      'لا يتوفر على هذا الجهاز مستعرض للملفات. استخدم «اكتب من جوالك» لإرسال ملف قائمة التشغيل.';

  @override
  String get sourcesImportSaving => 'جارٍ الحفظ…';

  @override
  String get sourcesImportCancelled => 'تم إلغاء الاستيراد.';

  @override
  String get sourcesNeverImported => 'لم يُستورد بعد';

  @override
  String get sourcesDuplicatesTitle => 'مصادر مكررة';

  @override
  String get sourcesDuplicatesBody =>
      'الاشتراك نفسه محفوظ أكثر من مرة. ادمج النسخ للإبقاء على مصدر واحد بكل قوائمك ومفضلاتك.';

  @override
  String get sourcesMergeDuplicates => 'دمج المكرر';

  @override
  String get sourcesMergeTitle => 'دمج المصادر المكررة؟';

  @override
  String sourcesMergeKeep(String name) {
    return 'الإبقاء على «⁨$name⁩»';
  }

  @override
  String sourcesMergeRemove(String name) {
    return 'دمج «⁨$name⁩» ثم حذفه';
  }

  @override
  String get sourcesMergeExplain =>
      'تنتقل القوائم والمفضلة وتقدّم المشاهدة والفئات المخفية إلى المصدر الباقي.';

  @override
  String get sourcesMergeSyncedNote =>
      'ستُحذف النسخ المدموجة من أجهزتك الأخرى أيضاً.';

  @override
  String get sourcesMerge => 'دمج';

  @override
  String get sourcesMergeDone => 'تم دمج المكرر مع الاحتفاظ بقوائمك ومفضلاتك.';

  @override
  String get sourcesRenew => 'تجديد الاشتراك';

  @override
  String get sourcesRenewBody =>
      'أدخل بيانات الدخول الجديدة من المزوّد. تبقى قوائمك ومفضلاتك، والقنوات التي تعود برقم جديد تُربط تلقائياً.';

  @override
  String get sourcesRenewEditLogin => 'تحديث بيانات الدخول';

  @override
  String get sourcesRenewMoveLists => 'نسخ قوائمي إلى مصدر آخر';

  @override
  String sourcesRenewMoveTitle(String name) {
    return 'نسخ قوائم «⁨$name⁩» إلى:';
  }

  @override
  String sourcesRenewMoveDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم نسخ القوائم. $count قناة بلا مطابقة بعد وتظهر غير متاحة.',
      many: 'تم نسخ القوائم. $count قناة بلا مطابقة بعد وتظهر غير متاحة.',
      few: 'تم نسخ القوائم. $count قنوات بلا مطابقة بعد وتظهر غير متاحة.',
      two: 'تم نسخ القوائم. قناتان بلا مطابقة بعد وتظهران غير متاحتين.',
      one: 'تم نسخ القوائم. قناة واحدة بلا مطابقة بعد وتظهر غير متاحة.',
      zero: 'تم نسخ قوائم القنوات. يبقى سجل المشاهدة في المصدر الأصلي.',
    );
    return '$_temp0';
  }

  @override
  String sourcesRelinked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة في قوائمك تغيّرت أرقامها وأُعيد ربطها.',
      many: '$count قناة في قوائمك تغيّرت أرقامها وأُعيد ربطها.',
      few: '$count قنوات في قوائمك تغيّرت أرقامها وأُعيد ربطها.',
      two: 'قناتان في قوائمك تغيّر رقمهما وأُعيد ربطهما.',
      one: 'قناة واحدة في قوائمك تغيّر رقمها وأُعيد ربطها.',
    );
    return '$_temp0';
  }

  @override
  String sourcesUnmatched(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة في قوائمك غير متوفرة حالياً.',
      many: '$count قناة في قوائمك غير متوفرة حالياً.',
      few: '$count قنوات في قوائمك غير متوفرة حالياً.',
      two: 'قناتان في قوائمك غير متوفرتين حالياً.',
      one: 'قناة واحدة في قوائمك غير متوفرة حالياً.',
    );
    return '$_temp0';
  }

  @override
  String get lanNewCode => 'رمز جديد';

  @override
  String get liveShowHiddenCategories => 'إظهار الفئات المخفية';

  @override
  String get liveMoreOptions => 'خيارات أخرى';

  @override
  String get liveRecentEmpty => 'ستظهر هنا القنوات التي تشاهدها.';

  @override
  String get liveAddToList => 'إضافة إلى قائمة…';

  @override
  String get liveAddToListTitle => 'إضافة إلى قائمة';

  @override
  String get liveNewList => 'قائمة جديدة…';

  @override
  String get liveNewListTitle => 'قائمة جديدة';

  @override
  String get liveListName => 'اسم القائمة';

  @override
  String get liveListNameHint => 'مثل: الرياضة';

  @override
  String get liveListCreate => 'إنشاء';

  @override
  String get liveListNameEmpty => 'أدخل اسماً للقائمة.';

  @override
  String get liveListNameTaken => 'لديك قائمة بهذا الاسم مسبقاً.';

  @override
  String liveListAdded(String name) {
    return 'أُضيفت إلى «⁨$name⁩»';
  }

  @override
  String liveListRemoved(String name) {
    return 'أُزيلت من «⁨$name⁩»';
  }

  @override
  String get liveListEmpty =>
      'هذه القائمة فارغة. اختر «إضافة إلى قائمة…» من خيارات أي قناة.';

  @override
  String get liveRenameList => 'إعادة تسمية القائمة';

  @override
  String get liveDeleteList => 'حذف القائمة';

  @override
  String liveDeleteListConfirm(String name) {
    return 'هل تريد حذف قائمة «⁨$name⁩»؟ تُحذف القائمة فقط، وتبقى قنواتها في المصدر.';
  }

  @override
  String get liveMoveUp => 'نقل للأعلى';

  @override
  String get liveMoveDown => 'نقل للأسفل';

  @override
  String liveRemoveFromList(String name) {
    return 'إزالة من «⁨$name⁩»';
  }

  @override
  String liveTimeRange(String start, String end) {
    return '⁨$start⁩ – ⁨$end⁩';
  }

  @override
  String liveNoChannelNumber(int number) {
    return 'لا توجد قناة برقم $number';
  }

  @override
  String get favoritesEmptyMovies => 'لا توجد أفلام مفضلة بعد.';

  @override
  String get favoritesEmptySeries => 'لا توجد مسلسلات مفضلة بعد.';

  @override
  String get player_playNow => 'شغّل الآن';

  @override
  String get player_pause => 'إيقاف مؤقت';

  @override
  String get player_options => 'الخيارات';

  @override
  String get player_noTracks => 'لا توجد مسارات متاحة';

  @override
  String get player_itemUnavailable => 'لا يمكن تشغيل هذا العنصر.';

  @override
  String player_noChannelNumber(int number) {
    return 'لا توجد قناة برقم $number';
  }

  @override
  String get player_favoriteAdded => 'أُضيفت إلى المفضلة';

  @override
  String get player_favoriteRemoved => 'أُزيلت من المفضلة';

  @override
  String player_episodeLabel(int season, int episode) {
    return 'الموسم $season · الحلقة $episode';
  }

  @override
  String get player_statsBuffer => 'التخزين المؤقت';

  @override
  String get player_statsReconnects => 'مرات إعادة الاتصال';

  @override
  String get player_statsVideoOutput => 'عرض الفيديو';

  @override
  String get player_statsFormat => 'صيغة البث';

  @override
  String get player_statsAudioCodec => 'ترميز الصوت';

  @override
  String get diagnostics_app => 'التطبيق';

  @override
  String get diagnostics_platform => 'النظام';

  @override
  String get diagnostics_model => 'الطراز';

  @override
  String get diagnostics_chipset => 'الشريحة';

  @override
  String get diagnostics_cpuCores => 'أنوية المعالج';

  @override
  String get diagnostics_lowRam => 'جهاز بذاكرة منخفضة';

  @override
  String get diagnostics_detectedTv => 'مُكتشَف كتلفزيون';

  @override
  String get diagnostics_touch => 'شاشة لمس';

  @override
  String get diagnostics_layout => 'التخطيط';

  @override
  String get diagnostics_testing => 'جارٍ الاختبار…';

  @override
  String get diagnostics_notRun => 'لم يُشغَّل بعد';

  @override
  String diagnostics_testStream(int n) {
    return 'بث الاختبار $n';
  }

  @override
  String get diagnostics_testStreamsNote =>
      'بثوث اختبار عامة من Apple و Mux. يشغّلها كل مشغّل واحداً تلو الآخر.';

  @override
  String get diagnostics_unknown => 'غير معروف';

  @override
  String get diagnostics_qrHint => 'امسح هذا الرمز بجوالك لمشاركة الملخص.';

  @override
  String get diagnostics_subtitleLanguage => 'لغة الترجمة المفضلة';

  @override
  String get diagnostics_maxConnections => 'الحد الأقصى للاتصالات';

  @override
  String get diagnostics_desktop => 'سطح المكتب';

  @override
  String get diagnostics_runAgain => 'إعادة الاختبار';

  @override
  String get vod_allMovies => 'كل الأفلام';

  @override
  String get vod_allSeries => 'كل المسلسلات';

  @override
  String get vod_noMovies => 'لا توجد أفلام هنا';

  @override
  String get vod_noSeries => 'لا توجد مسلسلات هنا';

  @override
  String get vod_detailsFailed => 'تعذّر تحميل المزيد من التفاصيل.';

  @override
  String vod_cast(String names) {
    return 'البطولة: ⁨$names⁩';
  }

  @override
  String vod_director(String name) {
    return 'الإخراج: ⁨$name⁩';
  }

  @override
  String vod_playEpisode(int season, int episode) {
    return 'تشغيل الموسم $season الحلقة $episode';
  }

  @override
  String vod_resumeEpisode(int season, int episode) {
    return 'استكمال الموسم $season الحلقة $episode';
  }

  @override
  String get vod_pageLoadFailed =>
      'تعذّر تحميل بعض العناوين. ستُعاد المحاولة بعد قليل.';

  @override
  String settings_liteAuto(String state) {
    return 'تلقائي ($state)';
  }

  @override
  String get settings_preferredSubtitleLanguage => 'لغة الترجمة المفضّلة';

  @override
  String get settings_defaultAspect => 'نسبة العرض الافتراضية';

  @override
  String get settings_langArabic => 'العربية';

  @override
  String get settings_langEnglish => 'الإنجليزية';

  @override
  String get settings_langFrench => 'الفرنسية';

  @override
  String get settings_langTurkish => 'التركية';

  @override
  String settings_guideFor(String name) {
    return 'للمصدر ⁨$name⁩';
  }

  @override
  String get settings_epgNoUrls =>
      'لا توجد روابط دليل بعد. حدّث المصدر أو أضف رابطاً.';

  @override
  String get settings_addEpgUrl => 'إضافة رابط دليل';

  @override
  String get settings_epgUrlHint => 'http://example.com/guide.xml.gz';

  @override
  String get settings_epgUrlExists => 'رابط الدليل هذا موجود في القائمة.';

  @override
  String get settings_deleteEpgUrl => 'حذف رابط الدليل';

  @override
  String get settings_deleteEpgUrlBody => 'ستُحذف برامجه من هذا الجهاز.';

  @override
  String get settings_epgOriginXtream => 'من المزوّد';

  @override
  String get settings_epgOriginPlaylist => 'من قائمة التشغيل';

  @override
  String get settings_epgOriginManual => 'أضفته أنت';

  @override
  String get settings_epgStatusNever => 'لم يُحمَّل بعد';

  @override
  String get settings_epgStatusOk => 'تم التحميل';

  @override
  String get settings_epgStatusNotModified => 'محدَّث';

  @override
  String get settings_epgStatusFailed => 'فشل التحميل';

  @override
  String get settings_epgStatusCancelled => 'أُلغي';

  @override
  String settings_programmeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count برنامج',
      many: '$count برنامجاً',
      few: '$count برامج',
      two: 'برنامجان',
      one: 'برنامج واحد',
      zero: 'لا توجد برامج',
    );
    return '$_temp0';
  }

  @override
  String settings_epgLastImport(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName)
        .add_Hm();
    final String dateString = dateDateFormat.format(date);

    return 'آخر تنزيل $dateString';
  }

  @override
  String get settings_epgOffsetHint =>
      'يقدّم أو يؤخّر أوقات دليل هذا المصدر. استخدمه إذا ظهرت البرامج في وقت غير صحيح.';

  @override
  String get settings_epgOffsetNone => 'بدون فرق';

  @override
  String get settings_epgOffsetEarlier => 'تقديم نصف ساعة';

  @override
  String get settings_epgOffsetLater => 'تأخير نصف ساعة';

  @override
  String get settings_epgRefreshNow => 'تنزيل الدليل من جديد الآن';

  @override
  String get settings_epgRefreshInterval => 'فترة تحديث الدليل';

  @override
  String settings_everyHours(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'كل $hours ساعة',
      many: 'كل $hours ساعة',
      few: 'كل $hours ساعات',
      two: 'كل ساعتين',
      one: 'كل ساعة',
      zero: 'كل $hours ساعة',
    );
    return '$_temp0';
  }

  @override
  String get settings_saveFailed => 'تعذّر حفظ التغيير.';

  @override
  String get help_playerOnlyTitle => 'التطبيق مشغّل فقط';

  @override
  String get help_playerOnlyBody =>
      'لا يحتوي التطبيق على أي قنوات أو قوائم تشغيل أو روابط مزوّدين. يشغّل فقط روابط M3U وبيانات دخول Xtream التي تضيفها بنفسك من مصدر يحق لك استخدامه.';

  @override
  String get help_freeSourcesTitle => 'مصادر مجانية نظامية';

  @override
  String get help_freeSourcesBody =>
      'مشروع iptv-org ينشر قوائم عامة بروابط تتيحها القنوات نفسها، مثل العربية والجزيرة وسكاي نيوز عربية وفرانس 24 ودويتشه فيله وبي بي سي عربي. بعض الروابط يتوقف أو يكون محجوباً جغرافياً، والرابط العام لا يعني دائماً أن استخدامه في تطبيقات أخرى مسموح، فالأفضل اختيار القنوات المستضافة على مواقع القنوات نفسها. التطبيق لا يضيف هذه القوائم من تلقاء نفسه: اكتب الرابط بنفسك عند إضافة مصدر.';

  @override
  String get help_iptvOrgSaudi => 'القنوات السعودية';

  @override
  String get help_iptvOrgArabic => 'القنوات الناطقة بالعربية';

  @override
  String get help_addAsSource => 'إضافة كمصدر';

  @override
  String get help_receiverBody =>
      'يمكن لجهاز الاستقبال الفضائي الخاص بك (مثل ⁦Enigma2⁩ مع ⁦OpenWebif⁩ أو ⁦Tvheadend⁩ أو موالف ⁦SAT>IP⁩) تصدير M3U و XMLTV للقنوات المجانية التي تستقبلها أصلاً، وهي أنظف طريقة نظامية للحصول على قائمة تشغيل مع دليل برامج.';

  @override
  String get help_officialAppsTitle => 'التطبيقات الرسمية';

  @override
  String get help_officialAppsBody =>
      'المجانية: «الأولى» (القنوات السعودية)، والباقة المجانية في «شاهد»، و«ثمانية»، و⁦Samsung TV Plus⁩. المدفوعة: شاهد ⁦VIP⁩، و⁦TOD by beIN⁩، و⁦stc tv⁩، و⁦OSN+⁩. هذه الخدمات تعمل من تطبيقاتها الرسمية فقط ولا تعطيك رابط M3U أو بيانات Xtream، لذلك لا يمكن إضافتها هنا. ولا توجد خدمة سعودية مرخّصة تبيع القنوات المدفوعة بصيغة M3U أو Xtream.';

  @override
  String get help_warningSignsMore =>
      '• تجربة مجانية لمدة 24 ساعة\n• الدفع بتحويل لشخص أو ببطاقات هدايا أو عملات رقمية\n• يشترط لتشغيل القنوات تثبيت تطبيقه الخاص أو نسخة معدّلة من تطبيق معروف، أو استخدام ⁦VPN⁩';

  @override
  String get help_legitServices =>
      'الخدمات النظامية تقدّمها قنوات أو شركات اتصالات معروفة، ولها تطبيقات رسمية في المتاجر وفواتير ضريبية ووسائل دفع رسمية.';

  @override
  String get help_updatesTitle => 'طريقة تثبيت التحديثات';

  @override
  String get help_updatesBody =>
      'هذا التطبيق مجاني ولا يُنشر إلا في صفحة الإصدارات الخاصة بالمشروع، ولا يُباع أبداً، فلا تأخذه من أي بائع. نزّل أحدث إصدار من هناك وثبّته فوق النسخة الحالية، وتبقى مصادرك ومفضلتك وسجل المشاهدة كما هي. على أندرويد TV أو ⁦Fire TV⁩ اكتب هذا الرابط في تطبيق ⁦Downloader⁩. على ويندوز أغلق التطبيق وفك ضغط ملف zip الجديد في المجلد نفسه.';

  @override
  String get help_downloadLink => 'رابط التنزيل';

  @override
  String get guideRefreshFailed => 'تعذّر تحديث الدليل';

  @override
  String guideMinutesLeft(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'تبقّت $minutes دقيقة',
      many: 'تبقّت $minutes دقيقة',
      few: 'تبقّت $minutes دقائق',
      two: 'تبقّت دقيقتان',
      one: 'تبقّت دقيقة واحدة',
      zero: 'ينتهي الآن',
    );
    return '$_temp0';
  }

  @override
  String get accountTitle => 'الحساب والمزامنة';

  @override
  String get accountIntro =>
      'استخدم الحساب نفسه على الجوال والتلفزيون وويندوز. تتزامن الاشتراكات وبيانات دخولها والقوائم وترتيب القنوات والمفضلة ومتابعة المشاهدة وإعدادات اللغة تلقائيًا. تُدمج بياناتك الحالية عند تسجيل الدخول.';

  @override
  String get accountEmail => 'البريد الإلكتروني';

  @override
  String get accountPassword => 'كلمة المرور';

  @override
  String get accountConfirmPassword => 'تأكيد كلمة المرور';

  @override
  String get accountSignIn => 'تسجيل الدخول';

  @override
  String get accountCreate => 'إنشاء حساب';

  @override
  String get accountNeedAccount => 'مستخدم جديد؟ أنشئ حسابًا';

  @override
  String get accountHaveAccount => 'لديك حساب؟ سجّل الدخول';

  @override
  String get accountReset => 'استعادة كلمة المرور';

  @override
  String get accountResetSent =>
      'إذا كان هذا البريد مرتبطًا بحساب، فسيصلك رابط لاستعادة كلمة المرور.';

  @override
  String get accountSyncNow => 'المزامنة الآن';

  @override
  String get accountSyncing => 'جارٍ المزامنة…';

  @override
  String get accountSynced => 'بيانات حسابك محدثة';

  @override
  String get accountWaiting => 'جاهز للمزامنة';

  @override
  String get accountStopped => 'المزامنة متوقفة';

  @override
  String get accountSignOut => 'تسجيل الخروج';

  @override
  String get accountLocalData =>
      'تتوقف المزامنة عند تسجيل الخروج. تبقى البيانات المحمّلة على هذا الجهاز ومرتبطة بالحساب نفسه. تبقى إعدادات أداء كل جهاز مستقلة.';

  @override
  String get accountInvalidForm =>
      'أدخل بريدًا صحيحًا وكلمة مرور من 8 أحرف على الأقل، مع تطابق تأكيد كلمة المرور.';

  @override
  String get accountAuthFailed =>
      'تعذّر تسجيل الدخول. تحقق من البريد وكلمة المرور وحاول مجددًا.';

  @override
  String get accountExists => 'يوجد حساب بهذا البريد. استخدم تسجيل الدخول.';

  @override
  String get accountOtherOwner =>
      'بيانات هذا الجهاز مرتبطة بحساب آخر. سجّل الدخول بذلك الحساب لمتابعة مزامنتها، أو انقل هذا الجهاز إلى الحساب الذي أدخلته.';

  @override
  String get accountSyncFailed =>
      'تعذّر إكمال المزامنة. تغييراتك محفوظة على هذا الجهاز؛ أعد المحاولة عند الاتصال.';

  @override
  String get accountStorageFailed =>
      'تعذّر الوصول إلى الحفظ الآمن لتسجيل الدخول. بياناتك الحالية محفوظة؛ حاول تسجيل الدخول مجددًا.';

  @override
  String get accountFileError =>
      'أحد ملفات القنوات مفقود أو حجمه يتجاوز 32 ميجابايت. أعد الملف أو استخدم رابط القائمة ثم أعد المزامنة.';

  @override
  String get accountNotConfigured => 'لم تُجهّز مزامنة الحساب لهذه النسخة بعد.';

  @override
  String get accountInvalidSignIn => 'أدخل بريدًا صحيحًا وكلمة المرور.';

  @override
  String get accountInvalidEmail => 'أدخل بريدًا إلكترونيًا صحيحًا.';

  @override
  String get accountTooManyAttempts =>
      'محاولات كثيرة جدًا. انتظر بضع دقائق أو استعد كلمة المرور.';

  @override
  String get accountServiceUnavailable =>
      'تعذّر الوصول إلى خدمة الحساب. تحقق من الاتصال وحاول مجددًا.';

  @override
  String get accountSessionExpired =>
      'انتهت صلاحية تسجيل الدخول. سجّل الدخول مجددًا لاستئناف المزامنة؛ بياناتك على هذا الجهاز محفوظة.';

  @override
  String get accountSignInAgain => 'سجّل الدخول مجددًا';

  @override
  String accountOtherOwnerNamed(String owner) {
    return 'بيانات هذا الجهاز مرتبطة بالحساب ⁨$owner⁩. سجّل الدخول بذلك الحساب لمتابعة مزامنتها، أو انقل هذا الجهاز إلى الحساب الذي أدخلته.';
  }

  @override
  String get accountSwitch => 'نقل هذا الجهاز إلى هذا الحساب';

  @override
  String get accountSwitchTitle => 'نقل هذا الجهاز إلى حساب آخر؟';

  @override
  String accountSwitchBody(String owner) {
    return 'سيتوقف هذا الجهاز عن المزامنة مع الحساب ⁨$owner⁩. تبقى الاشتراكات وبيانات دخولها والقوائم والمفضلة ومتابعة المشاهدة على هذا الجهاز، وتُدمج في الحساب الذي تسجّل الدخول به، فتحلّ محل نسخه من العناصر نفسها. ويحتفظ الحساب ⁨$owner⁩ بنسخته، ولن يغيّرها هذا الجهاز بعد الآن.';
  }

  @override
  String get accountSwitchBodyUnnamed =>
      'سيتوقف هذا الجهاز عن المزامنة مع الحساب المرتبط به. تبقى الاشتراكات وبيانات دخولها والقوائم والمفضلة ومتابعة المشاهدة على هذا الجهاز، وتُدمج في الحساب الذي تسجّل الدخول به، فتحلّ محل نسخه من العناصر نفسها. ويحتفظ الحساب السابق بنسخته، ولن يغيّرها هذا الجهاز بعد الآن.';

  @override
  String get accountSwitchConfirm => 'نقل';

  @override
  String get accountSyncStopped => 'توقفت المزامنة. افتح الحساب لمعرفة السبب.';

  @override
  String get accountSyncDenied =>
      'توقفت المزامنة: رفضت خدمة الحساب الوصول إلى بياناتك. تغييراتك محفوظة على هذا الجهاز. اضغط «المزامنة الآن» بعد إصلاح إعداد الحساب.';

  @override
  String get accountSyncBlocked =>
      'توقفت المزامنة: تعذّر حفظ تغيير على هذا الجهاز أو في الحساب. تغييراتك محفوظة على هذا الجهاز. اضغط «المزامنة الآن» لإعادة المحاولة، وإن تكرر ذلك فحدّث التطبيق على جميع أجهزتك.';

  @override
  String get guideWatchChannel => 'مشاهدة القناة';

  @override
  String get guideFilterLists => 'قوائمي';

  @override
  String settingsExoViewAuto(String view) {
    return 'تلقائي ($view)';
  }

  @override
  String get playerVideoOutput => 'إخراج الصورة';

  @override
  String playerVideoOutputSwitched(String view) {
    return 'إخراج الصورة: $view';
  }

  @override
  String get playerVideoOutputKeepTitle => 'هل تحفظ طريقة إخراج الصورة؟';

  @override
  String playerVideoOutputKeepBody(String view, int seconds) {
    return 'تم التبديل إلى $view. سيعود للوضع السابق خلال $seconds ثانية إذا لم تتحسّن الألوان أو الصورة.';
  }

  @override
  String get playerVideoOutputKeep => 'حفظ';

  @override
  String get playerVideoOutputRevert => 'رجوع';

  @override
  String get player_statsHdrDisplay => 'شاشة HDR';

  @override
  String get playerSleepTimer => 'مؤقّت النوم';

  @override
  String get playerSleepOff => 'إيقاف';

  @override
  String playerSleepMinutes(int minutes) {
    return '$minutes دقيقة';
  }

  @override
  String get playerSleepEndOfProgramme => 'نهاية البرنامج الحالي';

  @override
  String playerSleepSet(int minutes) {
    return 'تم ضبط مؤقّت النوم على $minutes دقيقة';
  }

  @override
  String get playerSleepSetProgramme =>
      'سيتوقف التشغيل عند نهاية البرنامج الحالي';

  @override
  String get playerSleepCancelled => 'تم إيقاف مؤقّت النوم';

  @override
  String get playerSleepStillWatchingTitle => 'هل ما زلت تشاهد؟';

  @override
  String playerSleepStillWatchingBody(int seconds) {
    return 'سيتوقف التشغيل خلال $seconds ثانية.';
  }

  @override
  String get playerSleepKeepWatching => 'متابعة المشاهدة';

  @override
  String get playerSleepStopNow => 'إيقاف الآن';

  @override
  String get playerSpeed => 'السرعة';

  @override
  String get playerSpeedNormal => 'عادي (1x)';

  @override
  String get multiviewSaveLayout => 'حفظ التوزيع';

  @override
  String get multiviewOpenLayout => 'التوزيعات المحفوظة';

  @override
  String get multiviewSaveLayoutTitle => 'حفظ توزيع المشاهدة المتعددة';

  @override
  String get multiviewLayoutNameHint => 'اسم التوزيع';

  @override
  String get multiviewLayoutSaved => 'تم حفظ التوزيع';

  @override
  String get multiviewLayoutDeleted => 'تم حذف التوزيع';

  @override
  String get multiviewNoSavedLayouts => 'لا توجد توزيعات محفوظة بعد.';

  @override
  String multiviewLayoutChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة',
      many: '$count قناة',
      few: '$count قنوات',
      two: 'قناتان',
      one: 'قناة واحدة',
      zero: 'لا توجد قنوات',
    );
    return '$_temp0';
  }

  @override
  String multiviewLayoutMissingChannels(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة لم تعد متوفرة',
      many: '$count قناة لم تعد متوفرة',
      few: '$count قنوات لم تعد متوفرة',
      two: 'قناتان لم تعودا متوفرتين',
      one: 'قناة واحدة لم تعد متوفرة',
      zero: 'كل القنوات متوفرة',
    );
    return '$_temp0';
  }

  @override
  String get multiviewDeleteLayout => 'حذف التوزيع';

  @override
  String get multiviewLayoutEmpty => 'أضف قناة واحدة على الأقل قبل الحفظ.';

  @override
  String get updateCheckTitle => 'التحقق من التحديثات';

  @override
  String get updateDialogTitle => 'تحديث التطبيق';

  @override
  String get updateChecking => 'جارٍ التحقق من التحديثات…';

  @override
  String get updateUpToDate => 'أنت تستخدم أحدث إصدار رسمي.';

  @override
  String updateAvailableBadge(String version) {
    return 'يتوفر تحديث: ⁨$version⁩';
  }

  @override
  String updateCurrentVersion(String version) {
    return 'الإصدار الحالي: ⁨$version⁩';
  }

  @override
  String updateLatestVersion(String version) {
    return 'أحدث إصدار: ⁨$version⁩';
  }

  @override
  String get updateReleaseNotes => 'الجديد في هذا الإصدار';

  @override
  String get updateNoReleaseNotes => 'لا توجد ملاحظات لهذا الإصدار.';

  @override
  String updatePackageInfo(String file, String size) {
    return 'الحزمة: ⁨$file⁩ (⁨$size⁩)';
  }

  @override
  String get updateDownloadAction => 'تنزيل التحديث';

  @override
  String get updateDownloading => 'جارٍ تنزيل التحديث…';

  @override
  String updateDownloadProgress(String received, String total) {
    return '⁨$received⁩ / ⁨$total⁩';
  }

  @override
  String get updateDownloadCancelled => 'تم إلغاء التنزيل.';

  @override
  String get updateVerifying => 'جارٍ التحقق من بصمة SHA-256…';

  @override
  String get updateReadyTitle => 'تم التحقق من التحديث وهو جاهز للتثبيت';

  @override
  String get updateReadyBody =>
      'تطابقت بصمة الحزمة الرسمية. أكّد أدناه لفتح مثبّت Android. ستبقى مصادرك وقوائمك ومفضلتك وتقدّم المشاهدة كما هي.';

  @override
  String get updateInstallAction => 'تثبيت التحديث';

  @override
  String get updatePermissionTitle => 'السماح بتثبيت التحديثات';

  @override
  String get updatePermissionBody =>
      'يتطلب Android الإذن بتثبيت التحديثات من هذا التطبيق. افتح الإعدادات واسمح بالتثبيت من هذا المصدر، ثم عُد إلى هنا لتأكيد التثبيت.';

  @override
  String get updatePermissionSettingsAction => 'فتح الإعدادات';

  @override
  String get updatePermissionSettingsUnavailable =>
      'تعذّر فتح شاشة الإذن تلقائيًا. فعّل «تثبيت التطبيقات غير المعروفة» لهذا التطبيق من إعدادات الجهاز، ثم اضغط تثبيت التحديث.';

  @override
  String get updatePermissionGrantedNote =>
      'تم منح الإذن. اضغط تثبيت التحديث لفتح مثبّت Android.';

  @override
  String get updateLaunchingInstaller => 'جارٍ فتح مثبّت Android…';

  @override
  String get updateInstallerOpenedBody =>
      'تم فتح مثبّت Android. أكّد نافذة النظام لإكمال التحديث.';

  @override
  String get updateOpenInstallerAgain => 'فتح المثبّت مجددًا';

  @override
  String get updateWindowsNotice =>
      'التثبيت من هنا غير ممكن لأن مجلد التطبيق لا يقبل التعديل (مثل Program Files). نزّل أحدث ملف zip من صفحة الإصدارات الرسمية في GitHub، ثم أغلق التطبيق وفك الضغط في نفس المجلد.';

  @override
  String get updateOfficialReleasesLabel => 'إصدارات GitHub الرسمية';

  @override
  String get updateCheckAgain => 'التحقق مجددًا';

  @override
  String get updateErrorNetwork =>
      'تعذّر الوصول إلى إصدارات GitHub. تحقق من الاتصال وحاول مجددًا.';

  @override
  String get updateErrorRateLimited =>
      'قيّد GitHub طلبات التحقق مؤقتًا. حاول مجددًا بعد بضع دقائق.';

  @override
  String get updateErrorInvalidRelease =>
      'تعذّر التحقق من بيانات الإصدار من GitHub.';

  @override
  String get updateErrorUntrustedUrl =>
      'تم حظر رابط تنزيل أو إعادة توجيه غير موثوق.';

  @override
  String get updateErrorNoCompatibleAsset =>
      'لم يُعثر على ملف APK رسمي متوافق مع هذا الجهاز في أحدث إصدار.';

  @override
  String get updateErrorChecksumMissing =>
      'الإصدار يفتقد بصمة SHA-256 لهذه الحزمة، لذلك تم إيقاف التحديث.';

  @override
  String get updateErrorChecksumMalformed =>
      'ملف التحقق من البصمات تالف، لذلك تم إيقاف التحديث.';

  @override
  String get updateErrorChecksumMismatch =>
      'فشل التحقق من بصمة SHA-256 للملف المنزّل وتم حذفه.';

  @override
  String get updateErrorSizeLimit =>
      'تجاوز حجم ملف التحديث الحد المسموح به وتم رفضه.';

  @override
  String get updateErrorStorage =>
      'تعذّر حفظ ملف التحديث في التخزين المؤقت. تحقق من المساحة الفارغة وحاول مجددًا.';

  @override
  String get updateErrorUnsupported =>
      'التثبيت داخل التطبيق غير مدعوم على هذا النظام.';

  @override
  String get updateErrorPackageMismatch =>
      'ملف APK المنزّل لا يطابق معرّف هذا التطبيق وتم رفضه.';

  @override
  String get updateErrorDowngrade =>
      'رقم بناء ملف APK المنزّل أقدم من الإصدار المثبّت حاليًا.';

  @override
  String get updateErrorInstallFailed =>
      'تعذّر فتح مثبّت حزم Android على هذا الجهاز.';

  @override
  String get multiviewPinAudio => 'تثبيت الصوت على هذه الخانة';

  @override
  String get multiviewPinRelease => 'إلغاء تثبيت الصوت';

  @override
  String multiviewPinSet(int tile) {
    return 'الصوت مثبّت على الخانة $tile';
  }

  @override
  String get multiviewPinCleared => 'الصوت يتبع الخانة المحددة';

  @override
  String get multiviewPinEnded =>
      'توقفت الخانة المثبّتة. الصوت يتبع الخانة المحددة.';

  @override
  String get multiviewPinBeside => 'فتح بجانب القناة الحالية';

  @override
  String get multiviewPinBesideNote =>
      '«فتح بجانب القناة الحالية» يُبقي القناة التي تشاهدها مع صوتها ويعرض هذه القناة بجانبها.';

  @override
  String multiviewPinBesideNoteChannel(String channel) {
    return '«فتح بجانب القناة الحالية» يُبقي ⁨$channel⁩ تعمل مع صوتها ويعرض هذه القناة بجانبها.';
  }

  @override
  String get matchesTitle => 'مبارياتي';

  @override
  String get matchesEditKeywords => 'الفرق والبطولات';

  @override
  String matchesEditKeywordsCount(int count) {
    return 'الفرق والبطولات ($count)';
  }

  @override
  String get matchesKeywordHint => 'اسم فريق أو بطولة';

  @override
  String get matchesKeywordExample =>
      'مثال: الهلال، Al Ittihad، دوري أبطال آسيا';

  @override
  String matchesKeywordRemove(String keyword) {
    return 'إزالة ⁨$keyword⁩';
  }

  @override
  String get matchesKeywordInvalid => 'أدخل اسمًا من حرفين إلى 60 حرفًا.';

  @override
  String get matchesKeywordDuplicate => 'هذا الاسم موجود في قائمتك.';

  @override
  String matchesKeywordFull(int count) {
    return 'يمكنك حفظ $count اسمًا كحد أقصى. أزل اسمًا أولًا.';
  }

  @override
  String get matchesKeywordsEmpty => 'لم تُحفظ أي فرق أو بطولات بعد.';

  @override
  String get matchesLocalNote =>
      'تُحفظ على هذا الجهاز فقط (لا تُزامَن مع حسابك). يُبحث عن المباريات في دليل البرامج المنزَّل لكل مصادرك. تُطابَق الأسماء كما هي مكتوبة في الدليل، فأضف الاسم بالعربية والإنجليزية إن كانت أدلتك تستخدم اللغتين.';

  @override
  String get matchesEmptyKeywords =>
      'أضف فرقك أو بطولاتك المفضلة لعرض مبارياتها من دليل البرامج لكل مصادرك.';

  @override
  String get matchesNoGuide =>
      'لم يُنزَّل دليل البرامج بعد. حدّث الدليل أو أضف رابط دليل من الإعدادات.';

  @override
  String get matchesEmptyResults =>
      'لا توجد مباريات لفرقك وبطولاتك في هذه الفترة.';

  @override
  String get matchesRangeWeek => '7 أيام';

  @override
  String matchesChannelsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة',
      many: '$count قناة',
      few: '$count قنوات',
      two: 'قناتان',
      one: 'قناة واحدة',
      zero: 'لا توجد قنوات',
    );
    return '$_temp0';
  }

  @override
  String get matchesChooseChannel => 'اختر قناة';

  @override
  String get matchesReminderNote => 'التذكيرات تنبّهك فقط والتطبيق مفتوح.';

  @override
  String get matchesTruncated =>
      'تُعرض أقرب المباريات فقط. استخدم أسماء أكثر تحديدًا لتقليص القائمة.';

  @override
  String get matchesReload => 'تحديث القائمة';

  @override
  String get matchesSearchFailed => 'تعذّرت قراءة دليل البرامج.';

  @override
  String get fixturesTitle => 'المباريات';

  @override
  String get fixturesTopCompetitions => 'أهم البطولات';

  @override
  String get fixturesAllCompetitions => 'كل البطولات';

  @override
  String get fixturesRefresh => 'تحديث';

  @override
  String fixturesUpdated(String time) {
    return 'آخر تحديث $time';
  }

  @override
  String get fixturesLoading => 'جارٍ تحميل مباريات الأسبوع…';

  @override
  String get fixturesFailed => 'تعذّر تحديث الجدول. يُعرض آخر جدول محفوظ.';

  @override
  String get fixturesFailedEmpty =>
      'تعذّر تنزيل جدول المباريات. تحقق من اتصال الإنترنت.';

  @override
  String get fixturesEmptyDay => 'لا توجد مباريات في هذا اليوم.';

  @override
  String get fixturesEmptyDayTop =>
      'لا توجد مباريات لأهم البطولات في هذا اليوم.';

  @override
  String get fixturesLive => 'مباشر';

  @override
  String get fixturesFinished => 'انتهت';

  @override
  String get fixturesOff => 'مؤجلة';

  @override
  String get fixturesOtherCompetitions => 'بطولات أخرى';

  @override
  String get fixturesFavoriteSection => 'مباريات فرقك';

  @override
  String get fixturesSourceNote =>
      'الجدول من ESPN ويتحدّث تلقائيًا كل يوم وأثناء المباريات المباشرة. الأوقات بتوقيت هذا الجهاز. تُعرف القنوات من دليل البرامج وأسماء القنوات في اشتراكاتك.';

  @override
  String get fixturesChannelsSearching => 'جارٍ البحث عن القنوات…';

  @override
  String get fixturesChannelsConfirmed =>
      'تعرض المباراة (حسب دليل البرامج أو اسم القناة)';

  @override
  String get fixturesChannelsLikely =>
      'قد تعرضها (ذُكر أحد الفريقين في الدليل)';

  @override
  String get fixturesChannelsInternational =>
      'تنقل البطولة في دول أخرى (غير مؤكد)';

  @override
  String get fixturesChannelsBroadcaster =>
      'الناقل المعتاد في المنطقة (غير مؤكد حتى يذكر دليل البرامج المباراة)';

  @override
  String get fixturesChannelsNone =>
      'لم نجد قناة لهذه المباراة في اشتراكاتك. قد لا يذكر دليل البرامج اسمي الفريقين.';

  @override
  String get fixturesChannelsFailed => 'تعذّر البحث عن القنوات.';

  @override
  String get castTitle => 'اعرض على التلفزيون';

  @override
  String get castSearching =>
      'جارٍ البحث عن أجهزة التلفزيون على نفس شبكة الواي فاي…';

  @override
  String get castNoDevices =>
      'لم نجد أي تلفزيون. تأكد أن التلفزيون يعمل ومتصل بنفس شبكة الواي فاي المتصل بها هذا الجهاز.';

  @override
  String get castSearchAgain => 'ابحث مرة أخرى';

  @override
  String get castKindChromecast => 'Chromecast / Google TV';

  @override
  String get castKindDlna => 'تلفزيون ذكي (DLNA)';

  @override
  String castNowOn(String name) {
    return 'يعرض الآن على $name';
  }

  @override
  String get castNothing => 'انتظر حتى يبدأ البث ثم أرسله إلى التلفزيون.';

  @override
  String castConnecting(String name) {
    return 'جارٍ الاتصال بـ $name…';
  }

  @override
  String get castLoading => 'جارٍ التحميل على التلفزيون…';

  @override
  String castPlayingOn(String name) {
    return 'يعرض الآن على $name';
  }

  @override
  String get castPaused => 'متوقف مؤقتًا';

  @override
  String get castIdle => 'توقف التلفزيون عن العرض';

  @override
  String get castFailed => 'تعذّر على التلفزيون تشغيل هذا البث.';

  @override
  String get castFailedHint =>
      'بعض أجهزة التلفزيون لا تشغّل بعض بثوث IPTV، ويجب أن يصل التلفزيون إلى مزوّد الخدمة مباشرة. حاول مرة أخرى، أو جرّب تلفزيونًا آخر، أو شغّله على هذا الجهاز.';

  @override
  String get castRetry => 'حاول مرة أخرى';

  @override
  String get castPause => 'إيقاف مؤقت';

  @override
  String get castResume => 'تشغيل';

  @override
  String get castVolumeDown => 'خفض الصوت';

  @override
  String get castVolumeUp => 'رفع الصوت';

  @override
  String get castStop => 'إيقاف العرض على التلفزيون';

  @override
  String get castPlayHere => 'شغّل على هذا الجهاز';

  @override
  String get castLeaveNote =>
      'يمكنك الخروج من هذه الصفحة وسيستمر التلفزيون بالعرض، وجوالك يصبح الريموت.';

  @override
  String get castEnded => 'لا يوجد عرض على التلفزيون الآن.';

  @override
  String get updateReadyBodyWindows =>
      'تطابقت بصمة الحزمة الرسمية. اضغط «تثبيت وإعادة تشغيل»: سيُغلق التطبيق ويحدّث نفسه ثم يفتح من جديد خلال ثوانٍ. مصادرك وقوائمك ومفضلتك وتقدّم المشاهدة تبقى كما هي.';

  @override
  String get updateDownloadInstallAction => 'تحميل وتثبيت';

  @override
  String get updateInstallRestartAction => 'تثبيت وإعادة تشغيل';

  @override
  String get updateOpenDownloadPage => 'فتح صفحة التحميل';

  @override
  String get updateWindowsRestartNote =>
      'يحمّل التطبيق التحديث ويتحقق منه، ثم يُغلق ويفتح من جديد على النسخة الجديدة.';
}
