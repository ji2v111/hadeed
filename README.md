<div align="center">

# حديد · Hadeed

**تطبيق لتسجيل تمارين الحديد، للآيفون وللويب. عربي وإنجليزي، داكن وفاتح، ويشتغل كامل بدون إنترنت.**

**[افتح الموقع](https://hadeed-6v5.pages.dev)** · [حمّل للآيفون](https://github.com/ji2v111/hadeed/releases/latest) · [English](README.en.md) · [التشغيل والتركيب](التشغيل.md) · [وش تغيّر](التغييرات.txt)

<img src="docs/moves.webp" width="820" alt="شخصية واحدة تؤدي عشرة تمارين مختلفة والعضلات الشغالة ملونة">

</div>

<div dir="rtl">

## نظرة سريعة

- **911 تمرين** بشخص واقعي لابس ملابس رياضية يؤدي كل حركة، والعضلات الشغالة تتلون فوق القماش
- **تطبيق آيفون أصلي** مكتوب بـ SwiftUI، و**نسخة ويب كاملة** تتثبت كتطبيق (PWA) بنفس التصميم والحركات
- **بدون حساب وبدون إعلانات.** بياناتك على جهازك
- **كونيكتر لـ Claude** اختياري على سيرفرك الخاص: يقرأ تمارينك ويجهز لك روتينات

## الآيفون

<table>
<tr><td><img src="docs/ios/ar-dark-home.webp" alt="الرئيسية"></td><td><img src="docs/ios/ar-dark-live.webp" alt="التمرين الحي"></td><td><img src="docs/ios/ar-dark-exercise.webp" alt="صفحة التمرين"></td><td><img src="docs/ios/ar-dark-stats.webp" alt="الإحصائيات"></td></tr>
<tr align="center"><td>الرئيسية</td><td>التسجيل أثناء التمرين</td><td>صفحة التمرين</td><td>الإحصائيات</td></tr>
<tr><td><img src="docs/ios/ar-light-home.webp" alt="الرئيسية بالوضع الفاتح"></td><td><img src="docs/ios/ar-light-plates.webp" alt="حاسبة الصفائح"></td><td><img src="docs/ios/ar-light-calendar.webp" alt="التقويم"></td><td><img src="docs/ios/ar-light-month.webp" alt="التقرير الشهري"></td></tr>
<tr align="center"><td>الوضع الفاتح</td><td>حاسبة الصفائح</td><td>التقويم</td><td>التقرير الشهري</td></tr>
<tr><td><img src="docs/ios/ar-dark-timer.webp" alt="مؤقت الراحة"></td><td><img src="docs/ios/ar-dark-share.webp" alt="بطاقة المشاركة"></td><td><img src="docs/ios/ar-dark-done.webp" alt="نهاية التمرين"></td><td><img src="docs/ios/ar-dark-sync.webp" alt="حالة الإنترنت والمزامنة"></td></tr>
<tr align="center"><td>مؤقت الراحة</td><td>بطاقة المشاركة</td><td>نهاية التمرين</td><td>الإنترنت والمزامنة</td></tr>
</table>

الصور من التطبيق نفسه على محاكي آيفون، والبيانات فيها تجريبية

## الويب

<img src="docs/web/wide.webp" alt="نسخة الويب على الكمبيوتر">

<table>
<tr><td><img src="docs/web/dark-home.webp" alt="الويب على الجوال، داكن"></td><td><img src="docs/web/dark-live.webp" alt="تسجيل التمرين بالويب"></td><td><img src="docs/web/light-home.webp" alt="الويب على الجوال، فاتح"></td><td><img src="docs/web/light-exercise.webp" alt="صفحة التمرين بالويب"></td></tr>
</table>

تفتحها مرة، وبعدها تشتغل بدون إنترنت في أي متصفح حديث. حركات التمارين (100 ميغا تقريباً) تنحفظ على الجهاز بهدوء، وتقدر توقفها من الإعدادات

## المزايا

| القسم | وش فيه |
|---|---|
| **التسجيل** | وزن، تكرارات، وقت، مسافة، RPE، إحماء، دروب سيت، حتى الفشل، سوبرست، ملاحظات مثبتة، أداء المرة السابقة أمامك |
| **الأدوات** | مؤقت راحة لكل تمرين، ساعة إيقاف، حاسبة صفائح، حاسبة إحماء، تنبيه الرقم القياسي لحظتها |
| **الروتينات** | مجلدات، ترتيب بالسحب، نطاق تكرارات، برامج جاهزة، ومدرب يبني برنامج على مقاسك بحساب ثابت |
| **التقدّم** | أرقام قياسية، 1RM، رسوم لكل تمرين، خريطة عضلات، توزيع العضلات، تقرير شهري وسنوي، تقويم |
| **القياسات** | الوزن والدهون ومحيطات الجسم، وصور تقدّم تبقى على جهازك مع مقارنة |
| **بياناتك** | استيراد من Hevy و Strong، تصدير CSV، حذف كامل |

## الإنترنت والمزامنة

العلامة فوق توضح دائماً إذا في إنترنت. اضغطها تشوف: هل كل شي متزامن، كم تغيير ينتظر، ومتى كانت آخر مزامنة، ومعها زر **زامن الآن**

كل شي ينحفظ على الجهاز أول. إذا ربطت سيرفرك، ترتفع التغييرات لحالها أول ما يرجع الإنترنت. لو ربطت الآيفون والويب بنفس السيرفر، تشوف نفس التمارين بالاثنين

## كونيكتر Claude

مكانه: **الإعدادات ← إعدادات متقدمة ← كونيكتر Claude**

</div>

```mermaid
flowchart LR
  A["📱 iPhone"] <--> S["Cloudflare Worker<br/>D1"]
  B["🌐 Web<br/>Cloudflare Pages"] <--> S
  S <--> C["Claude"]
```

<div dir="rtl">

فيه 11 أداة: ملخص التدريب، التمارين، تاريخ كل حركة، الأرقام القياسية، مجموعات العضلات، القياسات، والروتينات (قراءة وإضافة وتعديل)

**ما يطلع من جهازك أبداً:** الصور، الفيديو، والتمارين الخاصة. الدخول بـ OAuth ومفتاح من عندك، وتقدر تمنع Claude من التعديل وقت الربط

## التركيب

الخطوات كاملة في [التشغيل.md](التشغيل.md):

1. **الآيفون:** ملف IPA يبنيه GitHub لحاله، وتركّبه من ويندوز بـ AltStore و Apple ID مجاني
2. **الويب:** على Cloudflare Pages
3. **الكونيكتر والمزامنة:** على Cloudflare Worker. تربط المستودع مرة وحدة، وبعدها كل تحديث ينزل لحاله

## للمطورين

</div>

| Folder | |
|---|---|
| `App/` | SwiftUI app (iOS 18+). `Core/` is plain Swift and runs its tests anywhere: `swift test` |
| `web/` | React + Vite PWA, published on Cloudflare Pages. `npm test`, `npm run build` |
| `server/` | Cloudflare Worker: sync, OAuth and the MCP connector. `npm test` runs the real Worker locally |
| `figure/` | Draws the person and every movement |

```bash
cd web && npm ci && npm run build      # web app
cd ../server && npm ci && npm test     # server and connector, end to end
cd ../App && swift test                # app logic and sync
xcodegen && open Hadeed.xcodeproj          # iOS app, on a Mac
```

<div dir="rtl">

## المصادر

- قائمة التمارين مبنية على [free-exercise-db](https://github.com/yuhonas/free-exercise-db) (ملكية عامة)، والأسماء العربية من عندنا
- جسم الشخصية وملابسها وشعرها من [MakeHuman](https://github.com/makehumancommunity/makehuman) (CC0). الحركات والمعدات من عندنا، والرسم ببرنامج [Blender](https://www.blender.org)
- الخطوط: Readex Pro و Barlow Condensed (OFL). أيقونات الويب: Lucide (ISC)
- المشروع مستقل وما له علاقة بـ Hevy أو Strong

</div>
