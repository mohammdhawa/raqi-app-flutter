/// "What's new" content, bundled with the build it describes so it shows
/// offline and always matches what the user actually installed.
///
/// Add an entry keyed by the new build number (the integer after `+` in
/// pubspec.yaml) when a release has something worth telling users. A build
/// with no entry shows nothing. Keep it in step with `notes` in the backend's
/// config/app_release.php, which the download page shows.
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
  11: WhatsNew(
    version: '1.1.0',
    title: 'أهلاً بك في «صنع»',
    intro: 'أصبح تطبيق «الراقي» باسم «صنع» وبشعار جديد. '
        'حسابك وبياناتك وسجلاتك كلها كما هي.',
    items: [
      WhatsNewItem(
        'هوية جديدة',
        'اسم وشعار وألوان وخطوط جديدة في كل الشاشات.',
      ),
      WhatsNewItem(
        'تحديثات أسهل',
        'سيُعلمك التطبيق عند صدور إصدار جديد، ويفتح لك صفحة التنزيل مع شرح خطوات التحديث.',
      ),
      WhatsNewItem(
        'الأجهزة المسجّل دخولها',
        'من «من نحن» يمكنك رؤية الأجهزة التي سجّلت الدخول بحسابك وتسجيل الخروج من أي جهاز لا تعرفه.',
      ),
      WhatsNewItem(
        'حضور أكثر موثوقية',
        'إذا أُغلق التطبيق أثناء التقاط صورة الحضور أو الانصراف يُستعاد التسجيل تلقائياً.',
      ),
      WhatsNewItem(
        'إصلاحات',
        'الإجازة الملغاة لم تعد تظهر كأنها قيد الانتظار.',
      ),
    ],
  ),
};
