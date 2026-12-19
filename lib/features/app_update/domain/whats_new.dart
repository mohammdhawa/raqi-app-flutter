/// "What's new" content, bundled with the build it describes so it shows
/// offline and always matches what the user actually installed.
///
/// Add an entry keyed by the new build number (the integer after `+` in
/// pubspec.yaml) when a release has something worth telling users. On launch
/// the newest entry the user hasn't seen, up to the installed build, is shown
/// — so a build without its own entry still shows what came before it, once.
/// Keep it in step with `notes` in the backend's config/app_release.php, which
/// the download page shows.
class WhatsNew {
  const WhatsNew({
    required this.version,
    required this.title,
    required this.items,
    this.intro,
  });

  final String version;
  final String title;
  final String? intro;
  final List<WhatsNewItem> items;
}

class WhatsNewItem {
  const WhatsNewItem(this.title, this.body);

  final String title;
  final String body;
}

const Map<int, WhatsNew> kWhatsNew = {
  16: WhatsNew(
    version: '1.2.0',
    title: 'تصميم جديد لـ«SUNAA»',
    intro: 'أعدنا تصميم التطبيق ليصل كل ما تحتاجه يومياً بلمسة واحدة. '
        'حسابك وبياناتك وسجلاتك كلها كما هي.',
    items: [
      WhatsNewItem(
        'واجهة جديدة',
        'شريط سفلي يجمع الرئيسية والطلبات والحضور وحسابك، مع زر الحضور في '
            'المنتصف، ومظهر داكن تختاره من «أنا».',
      ),
      WhatsNewItem(
        'الصفحة الرئيسية',
        'حالة يومك وما ينتظرك وإجراءات سريعة في مكان واحد، وللمدراء ملخص '
            '«فريقي اليوم»: الحاضرون والغائبون ومن في إجازة.',
      ),
      WhatsNewItem(
        'الطلبات والموافقات',
        'كل ما ينتظر قرارك في صفحة «الطلبات»، مع موافقة سريعة على طلبات '
            'الإجازة.',
      ),
      WhatsNewItem(
        'مديرك المباشر',
        'يظهر مديرك المباشر في «أنا»، وتُرسل طلبات الإجازة إلى مديرك المباشر '
            'ثم مدير إدارتك تلقائياً.',
      ),
      WhatsNewItem(
        'الحضور والتبريرات',
        'سجل الحضور الكامل بكل التواريخ. وإن لم يُقبل تسجيل حضورك يمكنك إرسال '
            'تبرير له أو سحبه والتسجيل من جديد.',
      ),
      WhatsNewItem(
        'اختصارات سريعة',
        'اضغط مطولاً على أيقونة التطبيق لتفتح مباشرة صفحة الحضور أو طلب إجازة '
            'أو ما ينتظر قرارك.',
      ),
    ],
  ),
  // Most users update to this straight from 1.0.9+10, the last «الراقي»
  // build, so it covers everything since then. Users on 1.1.3/1.1.4 see it
  // too, which repeats a few lines.
  15: WhatsNew(
    version: '1.1.5',
    title: 'أهلاً بك في «SUNAA»',
    intro: 'أصبح تطبيق «الراقي» باسم «SUNAA» من صُنع للإنشاءات. '
        'هذه أبرز التغييرات منذ الإصدار 1.0.9، وحسابك وبياناتك وسجلاتك كلها كما هي.',
    items: [
      WhatsNewItem(
        'هوية جديدة',
        'الاسم والشعار والألوان وخطوط الهوية الرسمية في كل الشاشات، '
            'ونبذة جديدة عن الشركة في «من نحن».',
      ),
      WhatsNewItem(
        'شاشة الفريق',
        'للمدراء والموارد البشرية: الحضور والغياب ومن في إجازة لأي يوم، '
            'مع تسجيل عودة الموظف من إجازته قبل انتهائها وإعادة الأيام المتبقية '
            'إلى رصيده.',
      ),
      WhatsNewItem(
        'الأجهزة المسجّل دخولها',
        'من «من نحن» يمكنك رؤية الأجهزة التي سجّلت الدخول بحسابك وتسجيل الخروج '
            'من أي جهاز لا تعرفه.',
      ),
      WhatsNewItem(
        'تحديثات أسهل',
        'يُعلمك التطبيق عند صدور إصدار جديد ويفتح لك صفحة التنزيل مع شرح الخطوات، '
            'ويعرض لك بعد كل تحديث ما الجديد فيه.',
      ),
      WhatsNewItem(
        'حساب أكثر أماناً',
        'تُحدَّث صلاحيات حسابك من الخادم عند كل تشغيل، وينبّهك التطبيق حين تعمل '
            'دون اتصال.',
      ),
      WhatsNewItem(
        'حضور أكثر موثوقية',
        'إذا أُغلق التطبيق أثناء التقاط صورة الحضور أو الانصراف يُستعاد التسجيل '
            'تلقائياً.',
      ),
      WhatsNewItem(
        'إصلاحات',
        'الإجازة الملغاة تظهر الآن «ملغاة» بدل «قيد الانتظار».',
      ),
    ],
  ),
};
