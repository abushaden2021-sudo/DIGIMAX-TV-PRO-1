# 🚀 دليل الحصول على رابط اللوحة الحي + ملف APK في 5 دقائق (بدون تثبيت أي برامج)

## الخطوة 1: رفع المشروع على GitHub
1. أنشئ مستودعاً جديداً (Repository) على **GitHub** (مثلاً باسم `digimax-tv-pro`).
2. ارفع جميع ملفات ومجلدات هذا المشروع (`admin-panel-backend`، `flutter-app`، `.github`، `render.yaml`) إلى المستودع.

---

## الخطوة 2: الحصول على رابط لوحة التحكم الحي (خلال دقيقتين)
اختر إحدى المنصتين (كلاهما جاهز بملفات الإعداد المرفقة):

### الخيار أ — عبر Railway:
1. افتح **Railway** واضغط **New Project → Deploy from GitHub repo** واختر مستودع `digimax-tv-pro`.
2. من إعدادات الخدمة (**Settings → Root Directory**) اكتب: `admin-panel-backend`.
3. من **Settings → Networking** اضغط **Generate Domain** لتحصل فوراً على رابط لوحتك (مثال: `https://digimax-tv-pro.up.railway.app`).
4. ادخل اللوحة عبر: `https://YOUR-DOMAIN/admin` (بيانات الدخول: `admin` / `digimax2026`).
5. وجرّب التطبيق مباشرة عبر المتصفح: `https://YOUR-DOMAIN/player` (كود التجربة: `DIGI-2026-VIP`).

### الخيار ب — عبر Render:
1. افتح **Render** واختر **New → Blueprint** واربط المستودع؛ سيقرأ ملف `render.yaml` تلقائياً ويعطيك رابط اللوحة مباشرة.

---

## الخطوة 3: استخراج ملف DIGIMAX-TV-PRO.apk تلقائياً (بدون Android Studio أو Flutter)
1. افتح مستودعك على **GitHub** واضغط على تبويب **Actions** في الأعلى.
2. من القائمة اليسرى اختر **Build DIGIMAX TV PRO APK**.
3. اضغط زر **Run workflow** وضع **رابط لوحة التحكم** الذي حصلت عليه من الخطوة 2 (مثال: `https://digimax-tv-pro.up.railway.app`).
4. انتظر 3 إلى 4 دقائق حتى تتحول العلامة إلى الأخضر ✅.
5. افتح العملية المكتملة وستجد في الأسفل قسم **Artifacts** وبداخله ملف **`DIGIMAX-TV-PRO-APK`** — اضغط لتحميله وتثبيته مباشرة على جوالك أو شاشة Android TV!
