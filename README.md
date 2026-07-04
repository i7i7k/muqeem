# مقيم — Muqeem

منصة الحجز الفندقي العكسي — نموذج أولي تفاعلي (Front-end) مربوط بـ Supabase.

## هيكل المشروع

```
muqeem-app/
├── index.html          # التطبيق كامل (واجهة العميل + لوحة المنشأة)
├── config.js            # بيانات الاتصال بـ Supabase (Project URL + anon key)
├── lib/
│   └── supabase.js      # عميل Supabase مصغّر مبني بـ fetch فقط (بدون CDN)
├── sql/
│   └── schema.sql        # كل الجداول + سياسات RLS + بيانات تجريبية
└── README.md
```

لا يوجد build step — التطبيق يفتح مباشرة بالمتصفح أو عبر أي استضافة ثابتة (Vercel، GitHub Pages، Netlify).

---

## 1) إعداد Supabase

1. أنشئ مشروع جديد على [supabase.com](https://supabase.com).
2. روح **SQL Editor** → افتح استعلام جديد → الصق محتوى `sql/schema.sql` بالكامل → **Run**.
   هذا ينشئ الجداول التالية: `profiles, properties, rooms, bookings, invoices, reviews, tasks, messages` مع سياسات RLS وبيانات تجريبية لفندق واحد و3 غرف.
3. روح **Authentication → Providers → Phone** وفعّله. تسجيل الدخول الحالي يعتمد على رمز تحقق SMS، وهذا يحتاج ربط مزود رسائل مثل **Twilio** من نفس الصفحة (Supabase يطلب منك Account SID + Auth Token + Messaging Service).
   - **إذا ما تبي تفعّل SMS فعلي الآن (تكلفة):** فعّل وضع **Test OTP numbers** من نفس الصفحة أثناء التطوير، أو اترك `config.js` بقيمه الافتراضية — التطبيق يعمل تلقائياً بوضع تجريبي (أي رقم / أي رمز يدخل).
4. روح **Project Settings → API** وانسخ:
   - `Project URL`
   - `anon public` key
5. افتح `config.js` وحطهم مكان `YOUR_PROJECT` و `YOUR_ANON_PUBLIC_KEY`.

> **ملاحظة أمان:** الـ `anon key` مصمم أصلاً ليكون ظاهراً بالمتصفح — هذا طبيعي وآمن طالما سياسات RLS مفعّلة (وهي مفعّلة في `schema.sql`). لا تضع أبداً `service_role key` في أي ملف يوصل للمتصفح.

---

## 2) الرفع على GitHub

```bash
cd muqeem-app
git init
git add .
git commit -m "أول نسخة: تطبيق مقيم + ربط Supabase"

# أنشئ مستودع فاضي على GitHub أولاً من الموقع، ثم:
git remote add origin https://github.com/USERNAME/muqeem-app.git
git branch -M main
git push -u origin main
```

---

## 3) النشر (اختياري)

بما إنه Front-end بدون build، يشتغل فوراً على:

- **Vercel:** `vercel` من داخل المجلد (أو ربط المستودع من لوحة Vercel مباشرة) — لا حاجة لأي إعداد Build Command.
- **GitHub Pages:** من إعدادات المستودع → Pages → اختر الفرع `main` والمجلد الجذر.

---

## 4) حالة الربط الحالية

| الجزء | الحالة |
|---|---|
| تسجيل الدخول (OTP) | ✅ مربوط فعلياً — يحتاج تفعيل Phone Provider في Supabase |
| قائمة الغرف (لوحة المنشأة) | ✅ مربوطة — تُجلب من جدول `rooms` |
| إنشاء حجز (تأكيد الدفع) | ✅ مربوط — يُكتب صف جديد في جدول `bookings` |
| الدفع الفعلي | ⏳ نموذج بطاقة شكلي فقط — يحتاج ربط Stripe أو مدى |
| الطلبات الواردة / المهام / المحادثة الحية | ⏳ لا تزال بيانات وهمية — جاهزة بالسكيما (`bookings/tasks/messages`) لكن غير مربوطة بالواجهة بعد |
| رفع صورة الهوية / مسح QR بالكاميرا | ⏳ محاكاة بصرية فقط — يحتاج `getUserMedia` + تخزين ملفات (Supabase Storage) |

كل جزء غير مربوط بعد يشتغل تلقائياً بوضع تجريبي (Mock) حتى تربطه — لا شيء يتعطل إذا `config.js` فاضي.

---

## 5) الخطوات التالية المقترحة

1. ربط باقي الشاشات (الطلبات، المهام، المحادثة) بنفس نمط `renderRooms()` الموجود بالكود.
2. تفعيل Supabase Storage لتخزين صور الهوية وصور الغرف.
3. تفعيل Supabase Realtime على جدول `messages` بدل الرد التلقائي المؤقت للمحادثة الحية.
4. ربط بوابة دفع فعلية (Stripe / مدى) في شاشة الدفع.
