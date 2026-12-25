# ps4-kali-gpu-fix

إصلاح GPU لكالي لينكس على PS4: تفعيل التسريع الحقيقي بدل الرسم البرمجي.
GPU fix for Kali Linux on PS4: enable real hardware acceleration instead of software rendering.

## وش يسوي؟ / What does it do?

1. **Xorg glamor**: إذا كان إعداد Xorg يجبر `AccelMethod "none"` مع ShadowFB
   (رسم برمجي بـllvmpipe والكرت نايم)، يحوّله إلى `glamor`.
   If Xorg forces `AccelMethod "none"` + ShadowFB (software rendering), it switches to `glamor`.
2. **Mesa Liverpool**: يثبّت Mesa 26.1.6 مبنيًا بباتش تعريف Liverpool الصحيح
   في `~/mesa-liverpool-test/` (دون استبدال مكتبات النظام) ويجعله الافتراضي
   لتطبيقات جلسة المستخدم. بدون الباتش يتعرف Mesa على الكرت كأنه Kaveri
   ويقيّد render backends إلى 2 بدل 4، فتتشوه خامات بعض الألعاب.
   Installs Mesa 26.1.6 built with a Liverpool identification patch into
   `~/mesa-liverpool-test/` (system libraries untouched) and makes it the
   user-session default. Without the patch Mesa treats the GPU as Kaveri and
   limits render backends to 2 instead of 4, corrupting textures in some games.

المثبّت نفسه ملف صغير؛ يحمّل الحزمة الجاهزة (~8.2MB مضغوطة) من هذا المستودع
ويتحقق من بصمة SHA-256 قبل الفك.
The installer is one small file; it downloads the prebuilt package (~8.2MB
compressed) from this repository and verifies its SHA-256 before extracting.

## التثبيت / Install

أمر واحد في الطرفية / One command in a terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/tmoath07-svg/ps4-kali-gpu-fix/main/install.sh | bash
```

فحص فقط بدون أي تغيير / Check only, no changes:

```bash
curl -fsSL https://raw.githubusercontent.com/tmoath07-svg/ps4-kali-gpu-fix/main/install.sh | bash -s -- --check
```

التراجع الكامل / Full rollback:

```bash
curl -fsSL https://raw.githubusercontent.com/tmoath07-svg/ps4-kali-gpu-fix/main/install.sh | bash -s -- --uninstall
```

## المتطلبات / Requirements

- Kali Linux (أو Debian متوافق) على PS4 بكرت Liverpool ‏(PCI `1002:9920/9922/9923`)، x86_64.
- glibc ‏2.43 أو أحدث، و`libLLVM.so.21.1`، و`libdrm.so.2` — المثبّت يفحصها ويتوقف برسالة واضحة إن لم تطابق، قبل أي تغيير.
- إنترنت للتحميل، و`curl` أو `wget`، و`tar`/`xz`.
- `sudo` يُطلب فقط إذا احتاج إصلاح ملف Xorg النظامي، ويشرح المثبّت لماذا.

## تحذيرات / Warnings

- **المختبر فعليًا**: PS4 Slim **CUH-2216A** (Belize، PCI 9923) مع Kali rolling فقط.
  موديلات Liverpool الأخرى (9920/9922) يقبلها الفحص لكنها **غير مختبرة**.
  Actually tested only on PS4 Slim CUH-2216A (Belize, PCI 9923) with Kali rolling.
  Other Liverpool IDs (9920/9922) pass the check but are **untested**.
- **الحرارة**: اللعب الثقيل دون قيد فريمات رفع حرارة جهاز الاختبار إلى 77–78°C.
  قيّد FPS عند 60 للجلسات الطويلة.
  Heavy uncapped gaming reached 77–78°C on the test unit. Cap FPS at 60 for long sessions.
- لا إعادة تشغيل تلقائية، لا overclock، لا تغيير Kernel/Bootloader/Payload،
  ولا استبدال لمكتبات نظام Mesa. إصلاح glamor يسري عند إعادة تشغيل مدير العرض
  أو الجهاز باختيارك.
- نسخ احتياطية بتاريخ تُحفظ في `~/.ps4-kali-gpu-fix-backup-*` قبل أي تعديل.
- فكّ فيديو VAAPI على هذا العتاد H.264 فقط؛ لا VP9/AV1 (حدّ عتاد).

## أرقام فعلية من جهاز الاختبار / Measured on the test unit

- Luanti بإعدادات ثقيلة 1080p: من **4 FPS** قبل الإصلاح إلى **68 FPS** متوسطًا
  أثناء تسجيل الشاشة (التسجيل نفسه يضغط على الجهاز)، و77 FPS في اختبار بدون تسجيل.
- OpenArena: خامات نظيفة بعد الباتش (كانت مشوّهة)، 444 FPS عند 1080p.
- glmark2 ‏1080p: نتيجة 958. YouTube ‏1080p H.264 بـVAAPI خفّض CPU حوالي 53%.

هذه أرقام جهاز واحد وإعدادات محددة، ليست وعدًا لكل جهاز.
These are one unit's numbers under specific settings, not a promise for every unit.

## البناء والمصدر / Build and source

- المصدر: Mesa 26.1.6 الرسمي من https://mesa3d.org + `mesa-26.1.6-liverpool.patch` في هذا المستودع.
- خيارات meson وخطة البناء في `BUILD.md`.
- الحزمة الجاهزة في `dist/` مقسّمة base64 (لأنها ثنائية)؛ بصمتها:
  `9971994788f1f23ec974d45e5cf1dc2ffaa684da6c77d72211a8101ad2fc71d6`

## الترخيص / License

Mesa مرخّص أساسًا بـMIT، ومكونات منه بتراخيص أخرى؛ نصوص التراخيص كاملة في
`licenses/` كما جاءت من مصدر Mesa 26.1.6. الباتش والمثبّت في هذا المستودع
تحت MIT أيضًا.
Mesa is primarily MIT-licensed with some components under other licenses;
full texts are in `licenses/` as shipped with the Mesa 26.1.6 source.
The patch and installer in this repository are MIT as well.
