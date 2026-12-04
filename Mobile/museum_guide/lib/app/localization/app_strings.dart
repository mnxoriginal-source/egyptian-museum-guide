import 'package:flutter/widgets.dart';

import '../../core/errors/app_failure.dart';

enum AppLocale {
  ar('ar'),
  en('en');

  const AppLocale(this.code);
  final String code;

  Locale get locale => Locale(code);
  bool get isRtl => this == AppLocale.ar;

  static AppLocale fromCode(String? code) => code == 'en' ? AppLocale.en : AppLocale.ar;
}

/// All user-facing copy. Each getter carries both languages side by side, so a
/// string cannot exist in one language only.
class AppStrings {
  const AppStrings(this.locale);

  final AppLocale locale;

  static AppStrings of(BuildContext context) =>
      AppStrings(AppLocale.fromCode(Localizations.localeOf(context).languageCode));

  bool get isAr => locale == AppLocale.ar;
  String _(String en, String ar) => isAr ? ar : en;

  /// Picks the localized variant of bilingual content.
  String pick(String en, String ar) => isAr ? (ar.isNotEmpty ? ar : en) : (en.isNotEmpty ? en : ar);

  // ---- Brand & shell ------------------------------------------------------
  String get appName => _('Egyptian Museum Guide', 'دليل المتحف المصري');
  String get tagline => _('History, brought closer', 'التاريخ أقرب إليك');
  String get home => _('Home', 'الرئيسية');
  String get favorites => _('Favorites', 'المفضلة');
  String get map => _('Map', 'الخريطة');
  String get museumMap => _('Museum map', 'خريطة المتحف');
  String get journey => _('My journey', 'رحلتي');
  String get settings => _('Settings', 'الإعدادات');
  String get mainNavigation => _('Main navigation', 'التنقل الرئيسي');
  String get back => _('Back', 'رجوع');
  String get close => _('Close', 'إغلاق');
  String get retry => _('Try again', 'حاول مرة أخرى');
  String get cancel => _('Cancel', 'إلغاء');
  String get save => _('Save', 'حفظ');
  String get delete => _('Delete', 'حذف');
  String get edit => _('Edit', 'تعديل');
  String get add => _('Add', 'إضافة');
  String get confirm => _('Confirm', 'تأكيد');
  String get loading => _('Loading…', 'جارٍ التحميل…');
  String get seeAll => _('See all', 'عرض الكل');
  String get offlineBanner => _('You are offline · saved guide content is still available.', 'أنت غير متصل · يظل محتوى الدليل المحفوظ متاحاً.');
  String get devPreviewBanner => _('Development preview · not a museum visit session', 'معاينة للمطورين · ليست جلسة زيارة متحفية');
  String get switchLanguage => _('العربية', 'English');
  String get languageToggleLabel => _('Switch to Arabic', 'التبديل إلى الإنجليزية');

  // ---- Access ------------------------------------------------------------
  String get accessTitle => _('Welcome to the museum', 'مرحباً بك في المتحف');
  String get accessSubtitle => _('Enter the visit code you received from museum staff at the entrance.', 'أدخل رمز الزيارة الذي حصلت عليه من موظفي المتحف عند المدخل.');
  String get accessCodeLabel => _('Visit code', 'رمز الزيارة');
  String get accessCodeHint => _('e.g. ABCDE-FGHJK', 'مثال: ABCDE-FGHJK');
  String get accessCodeSemantics => _('Ten character museum visit code', 'رمز زيارة المتحف المكون من عشرة أحرف');
  String get enterMuseum => _('Start my visit', 'ابدأ زيارتي');
  String get verifyingCode => _('Verifying your code…', 'جارٍ التحقق من الرمز…');
  String get accessCodeTooShort => _('Visit codes have 10 letters and numbers.', 'يتكون رمز الزيارة من 10 حروف وأرقام.');
  String get accessPrivacyNote => _('Each code works once and opens a visit session that ends automatically.', 'كل رمز يُستخدم مرة واحدة ويفتح جلسة زيارة تنتهي تلقائياً.');
  String get staffSignIn => _('Museum staff sign in', 'دخول موظفي المتحف');
  String get devPreviewEnter => _('Open development preview', 'فتح معاينة المطورين');
  String get visitEnded => _('Your visit session has ended.', 'انتهت جلسة زيارتك.');
  String get endVisit => _('End my visit', 'إنهاء الزيارة');
  String get endVisitConfirm => _('End this visit session on this device? You will need a new code to return.', 'هل تريد إنهاء جلسة الزيارة على هذا الجهاز؟ ستحتاج إلى رمز جديد للعودة.');
  String visitValidUntil(String time) => _('Visit valid until $time', 'الزيارة صالحة حتى $time');

  // ---- Server address -------------------------------------------------------
  String get serverAddress => _('Server address', 'عنوان الخادم');
  String get serverNotSet => _('Not set', 'غير محدد');
  String get serverAddressHelp => _(
      'The address of the computer running the museum API, e.g. 192.168.1.20:5080. Phone and computer must be on the same Wi-Fi.',
      'عنوان الكمبيوتر الذي يعمل عليه خادم المتحف، مثل 192.168.1.20:5080. يجب أن يكون الهاتف والكمبيوتر على نفس شبكة الواي فاي.');
  String get invalidServerAddress => _(
      'Use https://… or a local network address such as 192.168.1.20:5080.',
      'استخدم https://… أو عنوان شبكة محلية مثل 192.168.1.20:5080.');
  String get testConnection => _('Test connection', 'اختبار الاتصال');
  String get connectionOk => _('Connected to the museum server.', 'تم الاتصال بخادم المتحف.');
  String get connectionFailed => _(
      'Could not reach the server. Check the address, that the API is running, and that both devices share the Wi-Fi.',
      'تعذر الوصول إلى الخادم. تحقق من العنوان وأن الخادم يعمل وأن الجهازين على نفس الشبكة.');
  String get useDefault => _('Use default', 'استخدام الافتراضي');

  // ---- Staff auth ----------------------------------------------------------
  String get staffTitle => _('Staff sign in', 'دخول الموظفين');
  String get staffSubtitle => _('For authorised museum staff only. Visitors use a visit code.', 'للموظفين المعتمدين فقط. يستخدم الزوار رمز الزيارة.');
  String get email => _('Email', 'البريد الإلكتروني');
  String get password => _('Password', 'كلمة المرور');
  String get showPassword => _('Show password', 'إظهار كلمة المرور');
  String get hidePassword => _('Hide password', 'إخفاء كلمة المرور');
  String get signIn => _('Sign in', 'تسجيل الدخول');
  String get signOut => _('Sign out', 'تسجيل الخروج');
  String get invalidEmail => _('Enter a valid email address.', 'أدخل بريداً إلكترونياً صالحاً.');
  String get passwordTooShort => _('Use at least 8 characters.', 'استخدم 8 أحرف على الأقل.');
  String get notStaff => _('This account does not have staff access.', 'هذا الحساب لا يملك صلاحية الموظفين.');

  // ---- Home ---------------------------------------------------------------
  String get welcomeVisitor => _('Welcome to the Egyptian Museum', 'أهلاً بك في المتحف المصري');
  String get searchHint => _('Search artifacts, periods, collections…', 'ابحث عن أثر أو عصر أو مجموعة…');
  String get scanArtifact => _('Scan an artifact', 'امسح رمز أثر');
  String get featured => _('Featured artifacts', 'آثار مختارة');
  String get collections => _('Explore the collections', 'استكشف المجموعات');
  String get recentlyViewed => _('Recently viewed', 'شاهدتها مؤخراً');
  String get recommended => _('Recommended for you', 'مقترح لك');
  String get historicalPeriods => _('Through the ages', 'عبر العصور');
  String get quickActions => _('Quick actions', 'إجراءات سريعة');
  String get companion => _('Smart companion', 'المرشد الذكي');
  String get audioGuide => _('Audio guide', 'الدليل الصوتي');
  String get donate => _('Support heritage', 'ادعم التراث');
  String get notifications => _('Announcements', 'الإعلانات');
  String get allArtifacts => _('All artifacts', 'كل الآثار');
  String artifactCount(int n) => _('$n artifacts', '$n أثر');
  String get catalogFromCache => _('Showing saved content · could not reach the museum server.', 'يُعرض المحتوى المحفوظ · تعذر الوصول إلى خادم المتحف.');
  String get catalogBundled => _('Showing the built-in preview catalog.', 'يُعرض كتالوج المعاينة المدمج.');

  // ---- Search -------------------------------------------------------------
  String get search => _('Search', 'بحث');
  String get clearSearch => _('Clear search', 'مسح البحث');
  String get noResults => _('No artifacts match your search.', 'لا توجد آثار تطابق بحثك.');
  String get recentSearches => _('Recent searches', 'عمليات البحث الأخيرة');
  String get allCategories => _('All', 'الكل');

  // ---- Artifact -----------------------------------------------------------
  String get artifactDetails => _('Artifact details', 'تفاصيل الأثر');
  String get artifactNotFound => _('This artifact is not in the guide.', 'هذا الأثر غير موجود في الدليل.');
  String get about => _('About this artifact', 'عن هذا الأثر');
  String get period => _('Period', 'العصر');
  String get discovery => _('Discovery', 'الاكتشاف');
  String get museumLocation => _('Location in the museum', 'الموقع في المتحف');
  String get locationNotVerified => _('Location not verified', 'الموقع غير موثق');
  String get qrIdentifier => _('QR identifier', 'معرّف QR');
  String get noQrAssigned => _('No QR label assigned yet', 'لم يُخصص ملصق QR بعد');
  String get references => _('Authoritative reference', 'مرجع موثوق');
  String get openReference => _('Open reference', 'فتح المرجع');
  String get relatedArtifacts => _('Related artifacts', 'آثار ذات صلة');
  String get addFavorite => _('Add to favorites', 'إضافة إلى المفضلة');
  String get removeFavorite => _('Remove from favorites', 'إزالة من المفضلة');
  String get view3d => _('View in 3D / AR', 'عرض ثلاثي الأبعاد / واقع معزز');
  String get no3dModel => _('No 3D model yet', 'لا يتوفر نموذج ثلاثي الأبعاد بعد');
  String get showOnMap => _('Show on map', 'عرض على الخريطة');
  String get askCompanion => _('Ask the companion', 'اسأل المرشد');
  String get illustrativeImage => _('Illustrative image · not a museum photograph', 'صورة توضيحية · ليست صورة متحفية');
  String get verified => _('Verified', 'موثق');
  String get unverified => _('Not yet verified', 'غير موثق بعد');
  String get illustrative => _('Illustrative content', 'محتوى توضيحي');
  String get verifiedExplain => _('Checked by museum staff against official records.', 'تمت مراجعته من موظفي المتحف وفق السجلات الرسمية.');
  String get unverifiedExplain => _('Preview text that museum staff have not yet confirmed.', 'نص تمهيدي لم يؤكده موظفو المتحف بعد.');
  String get illustrativeExplain => _('A teaching example, not a specific catalogued object.', 'مثال تعليمي وليس قطعة مسجلة بعينها.');

  // ---- Audio --------------------------------------------------------------
  String get listen => _('Listen', 'استمع');
  String get play => _('Play', 'تشغيل');
  String get pause => _('Pause', 'إيقاف مؤقت');
  String get resume => _('Resume', 'استئناف');
  String get stop => _('Stop', 'إيقاف');
  String get playbackSpeed => _('Playback speed', 'سرعة التشغيل');
  String get narrationLanguage => _('Narration language', 'لغة السرد');
  String get arabic => _('Arabic', 'العربية');
  String get english => _('English', 'الإنجليزية');
  String get transcript => _('Transcript', 'النص المكتوب');
  String get showTranscript => _('Show transcript', 'إظهار النص');
  String get hideTranscript => _('Hide transcript', 'إخفاء النص');
  String get recordedNarration => _('Recorded narration', 'سرد مسجل');
  String get ttsNarration => _('Device text-to-speech · no recorded narration yet', 'قراءة آلية من الجهاز · لا يوجد سرد مسجل بعد');
  String get downloadAudio => _('Download for offline', 'تنزيل للاستماع دون اتصال');
  String get downloaded => _('Available offline', 'متاح دون اتصال');
  String get downloading => _('Downloading…', 'جارٍ التنزيل…');
  String get removeDownload => _('Remove download', 'حذف التنزيل');
  String get narrationOff => _('Narration is turned off in settings.', 'السرد الصوتي متوقف من الإعدادات.');
  String get audioError => _('Audio could not be played.', 'تعذر تشغيل الصوت.');
  String audioPosition(String pos, String total) => _('$pos of $total', '$pos من $total');

  // ---- Favorites ----------------------------------------------------------
  String get noFavorites => _('No saved artifacts yet', 'لا توجد آثار محفوظة بعد');
  String get noFavoritesHint => _('Tap the heart on any artifact to keep it here.', 'اضغط على القلب في أي أثر لحفظه هنا.');
  String get favoritesSynced => _('Synced with your visit', 'متزامنة مع زيارتك');
  String get favoritesLocal => _('Saved on this device', 'محفوظة على هذا الجهاز');
  String get favoritesPending => _('Will sync when online', 'ستُزامن عند الاتصال');
  String get exploreArtifacts => _('Explore artifacts', 'استكشف الآثار');

  // ---- Scanner ------------------------------------------------------------
  String get scannerTitle => _('Scan a QR code', 'امسح رمز QR');
  String get scannerHint => _('Point the camera at the QR label next to an artifact or hall.', 'وجّه الكاميرا إلى ملصق QR بجانب الأثر أو القاعة.');
  String get cameraPermissionDenied => _('Camera access is off. Allow it in system settings, or search manually below.', 'الوصول إلى الكاميرا متوقف. اسمح به من إعدادات النظام أو ابحث يدوياً أدناه.');
  String get cameraUnavailable => _('The camera is not available on this device.', 'الكاميرا غير متاحة على هذا الجهاز.');
  String get qrNotRecognized => _('This code is not a museum guide label.', 'هذا الرمز ليس ملصقاً من دليل المتحف.');
  String get qrArtifactMissing => _('This label points to an artifact that is not in the guide.', 'يشير هذا الملصق إلى أثر غير موجود في الدليل.');
  String hallConfirmed(String hall) => _('Location confirmed: $hall', 'تم تأكيد موقعك: $hall');
  String get manualSearch => _('Search manually', 'البحث اليدوي');
  String get manualSearchHint => _('Artifact name or ID', 'اسم الأثر أو المعرّف');
  String get toggleTorch => _('Toggle flashlight', 'تشغيل/إيقاف الكشاف');
  String get switchCamera => _('Switch camera', 'تبديل الكاميرا');

  // ---- Map ----------------------------------------------------------------
  String get mapNoOfficialPlan => _('No official floor plan has been imported yet.', 'لم يتم استيراد مخطط رسمي للطوابق بعد.');
  String get mapNoOfficialPlanBody => _('Museum staff can import floors, halls and verified paths from the admin area. Until then, artifact locations are listed below exactly as recorded.', 'يمكن لموظفي المتحف استيراد الطوابق والقاعات والمسارات الموثقة من لوحة الإدارة. حتى ذلك الحين تُعرض مواقع الآثار أدناه كما سُجلت.');
  String get floor => _('Floor', 'الطابق');
  String get hall => _('Hall', 'القاعة');
  String get halls => _('Halls', 'القاعات');
  String get searchInHalls => _('Search halls and artifacts', 'ابحث في القاعات والآثار');
  String get youAreHere => _('You are here', 'أنت هنا');
  String get confirmLocationQr => _('Confirm my location with QR', 'تأكيد موقعي عبر QR');
  String get routeTo => _('Route', 'المسار');
  String get accessibleRouteOnly => _('Step-free route only', 'مسار بدون درج فقط');
  String get noVerifiedRoute => _('No verified route between these halls yet.', 'لا يوجد مسار موثق بين هاتين القاعتين بعد.');
  String get chooseStartHall => _('Scan a hall QR or choose your current hall to get a route.', 'امسح رمز القاعة أو اختر قاعتك الحالية للحصول على مسار.');
  String get currentHall => _('Current hall', 'القاعة الحالية');
  String walkingDistance(int m) => _('About $m m walk', 'نحو $m متر سيراً');
  String get distanceUnknown => _('Walking distance not available for this route', 'مسافة المشي غير متاحة لهذا المسار');
  String get planNotToScale => _('Plan drawn from recorded hall coordinates', 'مخطط مرسوم من إحداثيات القاعات المسجلة');
  String get unverifiedHall => _('Unverified hall data', 'بيانات قاعة غير موثقة');
  String get artifactsInHall => _('Artifacts here', 'الآثار هنا');
  String get noLocationRecorded => _('No location recorded', 'لا يوجد موقع مسجل');

  // ---- Journey & achievements ---------------------------------------------
  String get planJourney => _('Plan a visit', 'خطط لزيارتك');
  String get journeySubtitle => _('Pick your time and interests and we will suggest an order.', 'اختر وقتك واهتماماتك وسنقترح ترتيباً للزيارة.');
  String get availableTime => _('Available time', 'الوقت المتاح');
  String minutes(int m) => _('$m min', '$m دقيقة');
  String get yourInterests => _('Your interests', 'اهتماماتك');
  String get suggestedOrder => _('Suggested order', 'الترتيب المقترح');
  String get journeyNotVerifiedNote => _('Suggested order only · not based on verified walking distances.', 'ترتيب مقترح فقط · لا يعتمد على مسافات مشي موثقة.');
  String get journeyRoutedNote => _('Ordered by recorded hall locations.', 'مرتب حسب مواقع القاعات المسجلة.');
  String get startJourney => _('Start this journey', 'ابدأ هذه الرحلة');
  String get customJourney => _('Build my own', 'أنشئ رحلتي الخاصة');
  String get resumeJourney => _('Resume journey', 'استئناف الرحلة');
  String get currentJourney => _('Current journey', 'الرحلة الحالية');
  String get nextStop => _('Next stop', 'المحطة التالية');
  String get markVisited => _('Mark as seen', 'تمت المشاهدة');
  String get finishJourney => _('Finish journey', 'إنهاء الرحلة');
  String get abandonJourney => _('Cancel journey', 'إلغاء الرحلة');
  String get journeyComplete => _('Journey complete — well done!', 'اكتملت الرحلة — أحسنت!');
  String stopOf(int i, int n) => _('Stop $i of $n', 'المحطة $i من $n');
  String get selectAtLeastOne => _('Choose at least one artifact.', 'اختر أثراً واحداً على الأقل.');
  String get explorationProgress => _('Exploration progress', 'تقدم الاستكشاف');
  String exploredOf(int a, int b) => _('$a of $b explored', 'تمت مشاهدة $a من $b');
  String get achievements => _('Achievements', 'الإنجازات');
  String get unlocked => _('Unlocked', 'تم الحصول عليها');
  String get keepExploring => _('Keep exploring', 'واصل الاستكشاف');
  String achievementUnlocked(String name) => _('Achievement unlocked: $name', 'إنجاز جديد: $name');
  String get startExploring => _('Start exploring', 'ابدأ الاستكشاف');

  // ---- Companion ----------------------------------------------------------
  String get companionTitle => _('Museum companion', 'المرشد المتحفي');
  String get companionIntro => _('Ask about an artifact, a period, or what to see next. Answers come only from this guide\'s catalog.', 'اسأل عن أثر أو عصر أو ما تشاهده بعد ذلك. تعتمد الإجابات على كتالوج هذا الدليل فقط.');
  String get companionDisclaimer => _('AI answers can be wrong. Check unverified details with museum staff.', 'قد تخطئ إجابات الذكاء الاصطناعي. تحقق من التفاصيل غير الموثقة مع موظفي المتحف.');
  String get companionHint => _('Type your question…', 'اكتب سؤالك…');
  String get send => _('Send', 'إرسال');
  String get thinking => _('Thinking…', 'جارٍ التفكير…');
  List<String> get companionSuggestions => isAr
      ? const ['ما أهمية حجر رشيد؟', 'اقترح رحلة لمدة 30 دقيقة', 'حدثني عن الدولة الحديثة']
      : const ['Why is the Rosetta Stone important?', 'Suggest a 30-minute visit', 'Tell me about the New Kingdom'];

  // ---- AR / 3D ------------------------------------------------------------
  String get viewer3d => _('3D viewer', 'العارض ثلاثي الأبعاد');
  String get loadingModel => _('Loading 3D model…', 'جارٍ تحميل النموذج…');
  String get noModelTitle => _('No 3D scan for this artifact', 'لا يوجد مسح ثلاثي الأبعاد لهذا الأثر');
  String get noModelBody => _('The museum has not published a 3D model for this object yet. We will not show a stand-in model, so you are only ever looking at the real scan.', 'لم ينشر المتحف نموذجاً ثلاثي الأبعاد لهذه القطعة بعد. لن نعرض نموذجاً بديلاً حتى تشاهد المسح الحقيقي فقط.');
  String get viewInRoom => _('View in your space (AR)', 'اعرضه في مكانك (واقع معزز)');
  String get arUnsupported => _('AR is not supported on this device; the 3D view still works.', 'الواقع المعزز غير مدعوم على هذا الجهاز؛ يظل العرض ثلاثي الأبعاد متاحاً.');
  String get modelGestures => _('Drag to rotate · pinch to zoom', 'اسحب للتدوير · قرّب بإصبعين للتكبير');

  // ---- Donations ----------------------------------------------------------
  String get donationTitle => _('Support heritage preservation', 'ساهم في الحفاظ على التراث');
  String get donationSubtitle => _('Your gift helps conserve and protect Egyptian heritage.', 'تبرعك يساعد في صيانة وحماية الآثار المصرية.');
  String get amountEgp => _('Amount (EGP)', 'المبلغ (جنيه مصري)');
  String get customAmount => _('Other amount', 'مبلغ آخر');
  String get donationPurpose => _('Purpose', 'الغرض');
  String get purposeHeritage => _('Heritage preservation', 'حفظ التراث');
  String get purposeEducation => _('Education', 'التعليم');
  String get purposeConservation => _('Conservation', 'الصيانة والترميم');
  String get continueToPayment => _('Continue to secure payment', 'متابعة إلى الدفع الآمن');
  String get invalidAmount => _('Enter a whole amount between 1 and 1,000,000 EGP.', 'أدخل مبلغاً صحيحاً بين 1 و1,000,000 جنيه.');
  String get sandboxTitle => _('Sandbox mode — no payment was taken', 'وضع تجريبي — لم يتم أي دفع');
  String get sandboxBody => _('No payment provider is connected yet. A pending record was saved so the flow can be tested; it will never be marked as paid.', 'لم يتم ربط مزود دفع بعد. حُفظ سجل معلق لاختبار المسار، ولن يُعتبر مدفوعاً أبداً.');
  String get openCheckout => _('Open secure checkout', 'فتح صفحة الدفع الآمن');
  String get checkPaymentStatus => _('I have paid — check status', 'لقد دفعت — تحقق من الحالة');
  String get paymentConfirmed => _('Thank you! Your donation is confirmed.', 'شكراً لك! تم تأكيد تبرعك.');
  String get paymentPending => _('Payment not confirmed yet. Confirmation comes from the payment provider, not this app.', 'لم يتم تأكيد الدفع بعد. يأتي التأكيد من مزود الدفع وليس من هذا التطبيق.');
  String get paymentFailed => _('The payment did not go through. No money was taken.', 'لم تتم عملية الدفع. لم يُخصم أي مبلغ.');
  String get donationHistory => _('My donations', 'تبرعاتي');
  String get noDonations => _('No donations yet', 'لا توجد تبرعات بعد');
  String get statusPending => _('Pending', 'معلق');
  String get statusConfirmed => _('Confirmed', 'مؤكد');
  String get statusFailed => _('Failed', 'فشل');
  String get statusRefunded => _('Refunded', 'مسترد');
  String get sandboxLabel => _('Sandbox', 'تجريبي');
  String get receipt => _('Receipt', 'إيصال');
  String get donationNeedsIdentity => _('Donations need an active museum visit.', 'تحتاج التبرعات إلى زيارة متحفية نشطة.');

  // ---- Settings & accessibility -------------------------------------------
  String get language => _('Language', 'اللغة');
  String get appearance => _('Appearance', 'المظهر');
  String get themeSystem => _('System', 'حسب النظام');
  String get themeLight => _('Light', 'فاتح');
  String get themeDark => _('Dark', 'داكن');
  String get accessibility => _('Accessibility', 'إمكانية الوصول');
  String get textSize => _('Text size', 'حجم النص');
  String get highContrast => _('High contrast', 'تباين عالٍ');
  String get highContrastHint => _('Stronger colours and borders for easier reading.', 'ألوان وحدود أقوى لقراءة أسهل.');
  String get reduceMotion => _('Reduce motion', 'تقليل الحركة');
  String get narrationEnabled => _('Audio narration', 'السرد الصوتي');
  String get audioDescriptions => _('Read image descriptions aloud', 'قراءة أوصاف الصور بصوت عالٍ');
  String get visit => _('Visit', 'الزيارة');
  String get offlineContent => _('Offline content', 'المحتوى دون اتصال');
  String get refreshCatalog => _('Refresh guide content', 'تحديث محتوى الدليل');
  String get catalogUpdated => _('Guide content updated.', 'تم تحديث محتوى الدليل.');
  String get help => _('Help & about', 'المساعدة وحول التطبيق');
  String get adminArea => _('Staff administration', 'إدارة الموظفين');
  String get profile => _('Profile', 'الملف الشخصي');
  String get aboutContent => _('Content in this guide is labelled verified, unverified or illustrative. Locations, dates and provenance are only shown when recorded by museum staff.', 'يُصنف محتوى هذا الدليل إلى موثق أو غير موثق أو توضيحي. لا تُعرض المواقع والتواريخ والمصادر إلا إذا سجلها موظفو المتحف.');

  // ---- Notifications ------------------------------------------------------
  String get noNotifications => _('No announcements right now', 'لا توجد إعلانات حالياً');

  // ---- Admin --------------------------------------------------------------
  String get adminDashboard => _('Dashboard', 'لوحة التحكم');
  String get adminArtifacts => _('Artifacts', 'الآثار');
  String get adminCategories => _('Categories', 'المجموعات');
  String get adminCodes => _('Visit codes', 'رموز الزيارة');
  String get adminMap => _('Floors & halls', 'الطوابق والقاعات');
  String get adminDonations => _('Donations', 'التبرعات');
  String get adminActivity => _('Access activity', 'نشاط الدخول');
  String get adminNotifications => _('Announcements', 'الإعلانات');
  String get adminStaff => _('Staff roles', 'أدوار الموظفين');
  String get statArtifacts => _('Artifacts', 'الآثار');
  String get statActiveVisits => _('Active visits', 'زيارات نشطة');
  String get statUnusedCodes => _('Unused codes', 'رموز غير مستخدمة');
  String get statRedemptions => _('Entries (24h)', 'دخول (24 ساعة)');
  String get statFailedAttempts => _('Failed attempts (24h)', 'محاولات فاشلة (24 ساعة)');
  String get statDonationsPending => _('Pending donations', 'تبرعات معلقة');
  String get statDonationsConfirmed => _('Confirmed donations', 'تبرعات مؤكدة');
  String get generateCodes => _('Generate codes', 'إنشاء رموز');
  String get codeCount => _('How many codes', 'عدد الرموز');
  String get codeValidHours => _('Code valid for (hours)', 'صلاحية الرمز (ساعات)');
  String get sessionMinutes => _('Visit length (minutes)', 'مدة الزيارة (دقائق)');
  String get codeLabel => _('Label (e.g. school group)', 'وصف (مثل: مجموعة مدرسية)');
  String get generatedCodesNote => _('Copy or print these now. For security they are not stored and cannot be shown again.', 'انسخها أو اطبعها الآن. لأسباب أمنية لا تُخزن ولا يمكن عرضها مرة أخرى.');
  String get copyAll => _('Copy all', 'نسخ الكل');
  String get copied => _('Copied', 'تم النسخ');
  String get revoke => _('Revoke', 'إلغاء');
  String get revokeCodeConfirm => _('Revoke this code? Any visit it opened ends immediately.', 'هل تريد إلغاء هذا الرمز؟ ستنتهي أي زيارة فتحها فوراً.');
  String get codeUnused => _('Unused', 'غير مستخدم');
  String get codeUsedLabel => _('Used', 'مستخدم');
  String get codeExpiredLabel => _('Expired', 'منتهي');
  String get codeRevokedLabel => _('Revoked', 'ملغى');
  String get newArtifact => _('New artifact', 'أثر جديد');
  String get artifactId => _('ID (lowercase-with-dashes)', 'المعرّف (حروف إنجليزية صغيرة وشرطات)');
  String get nameEn => _('Name (English)', 'الاسم (بالإنجليزية)');
  String get nameAr => _('Name (Arabic)', 'الاسم (بالعربية)');
  String get category => _('Collection', 'المجموعة');
  String get periodEn => _('Period (English)', 'العصر (بالإنجليزية)');
  String get periodAr => _('Period (Arabic)', 'العصر (بالعربية)');
  String get summaryEn => _('Summary (English)', 'الملخص (بالإنجليزية)');
  String get summaryAr => _('Summary (Arabic)', 'الملخص (بالعربية)');
  String get descriptionEn => _('Description (English)', 'الوصف (بالإنجليزية)');
  String get descriptionAr => _('Description (Arabic)', 'الوصف (بالعربية)');
  String get discoveryEn => _('Discovery (English)', 'الاكتشاف (بالإنجليزية)');
  String get discoveryAr => _('Discovery (Arabic)', 'الاكتشاف (بالعربية)');
  String get locationEn => _('Location text (English)', 'نص الموقع (بالإنجليزية)');
  String get locationAr => _('Location text (Arabic)', 'نص الموقع (بالعربية)');
  String get sourceUrl => _('Reference URL', 'رابط المرجع');
  String get verificationStatus => _('Verification status', 'حالة التوثيق');
  String get featuredToggle => _('Featured on home', 'مميز في الرئيسية');
  String get qrCodeField => _('QR label code (EMSG:…)', 'رمز ملصق QR (EMSG:…)');
  String get uploadImage => _('Upload image', 'رفع صورة');
  String get uploadAudioAr => _('Upload Arabic audio', 'رفع صوت عربي');
  String get uploadAudioEn => _('Upload English audio', 'رفع صوت إنجليزي');
  String get upload3d => _('Upload 3D model (.glb)', 'رفع نموذج ثلاثي الأبعاد (.glb)');
  String get transcriptAr => _('Arabic transcript', 'النص العربي');
  String get transcriptEn => _('English transcript', 'النص الإنجليزي');
  String get assignHall => _('Hall', 'القاعة');
  String get locationVerified => _('Location verified by staff', 'الموقع موثق من الموظفين');
  String get uploaded => _('Uploaded', 'تم الرفع');
  String get saved => _('Saved', 'تم الحفظ');
  String get required => _('Required', 'مطلوب');
  String get invalidId => _('Use 2–80 lowercase letters, numbers and dashes.', 'استخدم من 2 إلى 80 حرفاً إنجليزياً صغيراً أو رقماً أو شرطة.');
  String get newFloor => _('New floor', 'طابق جديد');
  String get newHall => _('New hall', 'قاعة جديدة');
  String get newConnection => _('New path', 'مسار جديد');
  String get distanceMeters => _('Distance (m)', 'المسافة (م)');
  String get stepFree => _('Step-free', 'بدون درج');
  String get verifiedToggle => _('Verified against the official plan', 'موثق وفق المخطط الرسمي');
  String get coordinatesHint => _('Rectangle on the plan, in metres (x, y, width, height)', 'مستطيل على المخطط بالأمتار (س، ص، العرض، الارتفاع)');
  String get newAnnouncement => _('New announcement', 'إعلان جديد');
  String get titleEn => _('Title (English)', 'العنوان (بالإنجليزية)');
  String get titleAr => _('Title (Arabic)', 'العنوان (بالعربية)');
  String get bodyEn => _('Message (English)', 'الرسالة (بالإنجليزية)');
  String get bodyAr => _('Message (Arabic)', 'الرسالة (بالعربية)');
  String get publishNow => _('Publish now', 'نشر الآن');
  String get draft => _('Draft', 'مسودة');
  String get published => _('Published', 'منشور');
  String get grantRole => _('Grant role', 'منح دور');
  String get roleAdmin => _('Administrator', 'مسؤول');
  String get roleStaff => _('Staff', 'موظف');
  String get staffEmailHint => _('A new account is created with this password if none exists.', 'يُنشأ حساب جديد بكلمة المرور هذه إن لم يكن موجوداً.');
  String get adminOnly => _('Administrators only', 'للمسؤولين فقط');
  String get adminNeedsBackend => _('Administration needs the museum server. Start the API and set API_BASE_URL.', 'تتطلب الإدارة خادم المتحف. شغّل الـ API واضبط API_BASE_URL.');

  // ---- Generic states -----------------------------------------------------
  String get somethingWrong => _('Something went wrong', 'حدث خطأ ما');
  String get nothingHere => _('Nothing here yet', 'لا يوجد شيء هنا بعد');

  String failure(FailureCode code) {
    switch (code) {
      case FailureCode.network:
        return _('No connection. Check your internet and try again.', 'لا يوجد اتصال. تحقق من الإنترنت وحاول مرة أخرى.');
      case FailureCode.timeout:
        return _('The museum server took too long to respond.', 'استغرق خادم المتحف وقتاً طويلاً للرد.');
      case FailureCode.backendNotConfigured:
        return _('This build is not connected to the museum server.', 'هذا الإصدار غير متصل بخادم المتحف.');
      case FailureCode.invalidCode:
        return _('That code is not valid. Check it with museum staff.', 'هذا الرمز غير صالح. تحقق منه مع موظفي المتحف.');
      case FailureCode.codeUsed:
        return _('This code has already been used. Each code opens one visit.', 'تم استخدام هذا الرمز من قبل. كل رمز يفتح زيارة واحدة.');
      case FailureCode.codeExpired:
        return _('This code has expired. Please ask staff for a new one.', 'انتهت صلاحية هذا الرمز. اطلب رمزاً جديداً من الموظفين.');
      case FailureCode.codeRevoked:
        return _('This code was cancelled by museum staff.', 'تم إلغاء هذا الرمز من قِبل موظفي المتحف.');
      case FailureCode.rateLimited:
        return _('Too many attempts. Please wait a few minutes.', 'محاولات كثيرة جداً. يرجى الانتظار بضع دقائق.');
      case FailureCode.sessionMissing:
      case FailureCode.sessionInvalid:
        return _('Please enter your visit code to continue.', 'يرجى إدخال رمز الزيارة للمتابعة.');
      case FailureCode.sessionExpired:
        return _('Your visit session has expired. Thank you for visiting!', 'انتهت جلسة زيارتك. شكراً لزيارتك!');
      case FailureCode.sessionRevoked:
        return _('Your visit session was ended by museum staff.', 'تم إنهاء جلسة زيارتك من قِبل موظفي المتحف.');
      case FailureCode.signInRequired:
        return _('Please sign in to continue.', 'يرجى تسجيل الدخول للمتابعة.');
      case FailureCode.invalidCredentials:
        return _('Email or password is incorrect.', 'البريد الإلكتروني أو كلمة المرور غير صحيحة.');
      case FailureCode.accountLocked:
        return _('Too many wrong passwords. Try again in 15 minutes.', 'محاولات خاطئة كثيرة. حاول مرة أخرى بعد 15 دقيقة.');
      case FailureCode.forbidden:
        return _('You do not have permission to do that.', 'ليست لديك صلاحية للقيام بذلك.');
      case FailureCode.notFound:
        return _('We could not find that.', 'لم نتمكن من العثور على ذلك.');
      case FailureCode.invalidInput:
        return _('Please check the information you entered.', 'يرجى التحقق من المعلومات المدخلة.');
      case FailureCode.qrUnrecognized:
        return qrNotRecognized;
      case FailureCode.aiUnavailable:
        return _('The companion is unavailable right now. Try again shortly.', 'المرشد غير متاح حالياً. حاول بعد قليل.');
      case FailureCode.aiNotConfigured:
        return _('The AI companion has not been enabled on the server yet.', 'لم يتم تفعيل المرشد الذكي على الخادم بعد.');
      case FailureCode.paymentUnavailable:
        return _('The payment provider is unavailable. No money was taken.', 'مزود الدفع غير متاح. لم يُخصم أي مبلغ.');
      case FailureCode.storage:
        return _('Could not save on this device.', 'تعذر الحفظ على هذا الجهاز.');
      case FailureCode.unknown:
        return _('Something went wrong. Please try again.', 'حدث خطأ ما. يرجى المحاولة مرة أخرى.');
    }
  }

  String failureOf(Object error) =>
      failure(error is AppFailure ? error.code : FailureCode.unknown);
}
