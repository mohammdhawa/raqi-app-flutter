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
  // Most users update to this straight from 1.0.9+10, the last «الراقي»
  // build, so it covers everything since then. Users on 1.1.3+13 see it too,
  // which repeats a few lines but also tells them about the new name and
  // About page.
  14: WhatsNew(
    version: '1.1.4',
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
        'للمديرين والموارد البشرية: من الحاضر ومن الغائب ومن في إجازة لأي يوم، '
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
