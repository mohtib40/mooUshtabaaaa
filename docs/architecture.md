# معماری و سازگاری

کاربر ← HTTPS روی ۴۴۳ ← Nginx ← یکی از دو مقصد داخلی

* دامنهٔ ماتریکس به Synapse روی ۸۰۰۸ می‌رسد. احراز هویت، همگام‌سازی، کلیدهای عمومی و رسانه محلی‌اند. پایگاه PostgreSQL فقط داخل شبکه روی ۵۴۳۲ کار می‌کند.
* دامنهٔ وب فایل‌های آمادهٔ Element Web را از پورت داخلی ۸۰ می‌گیرد. ورودی تصویر هنگام اجرا این پورت را تنظیم می‌کند. فایل تنظیمات را پراکسی می‌دهد. فونت، اسکریپت و فایل‌های رابط از تصویر محلی می‌آیند. سیاست مرورگر ارتباط اصلی را به همین دو میزبان محدود می‌کند.
* فقط پراکسی عضو شبکهٔ بیرونی است. شبکهٔ داخلی میان چهار سرویس مشترک است. دسترسی به میزبان یا Docker معادل دسترسی مدیریتی است. تماس، پل، سرور هویت، سرویس تحلیل و پراکسی همگام‌سازی جداگانه نداریم.

نسخه‌ها برای لینوکس amd64 با شناسهٔ محتوا و چکیدهٔ رجیستری در images.lock ثبت شده‌اند. منابع بررسی:

- [نصب Synapse نسخهٔ ۱٫۱۶۷٫۱](https://github.com/element-hq/synapse/blob/v1.167.1/docs/setup/installation.md)، [پایگاه داده](https://github.com/element-hq/synapse/blob/v1.167.1/docs/postgres.md)، [پراکسی](https://github.com/element-hq/synapse/blob/v1.167.1/docs/reverse_proxy.md) و [گزینه‌ها](https://github.com/element-hq/synapse/blob/v1.167.1/docs/usage/configuration/config_documentation.md). پایگاه UTF8 با ترتیب C و نقش مستقل ساخته می‌شود.
- [تنظیمات Element Web نسخهٔ ۱٫۱۲٫۳۸](https://github.com/element-hq/element-web/blob/v1.12.38/docs/config.md). برای موبایل از همگام‌سازی بومی Synapse و ورود با گذرواژه استفاده می‌شود. سازگاری نسخهٔ نصب‌شدهٔ Element X را روی هر دو گوشی بررسی کنید.
- فهرست رسمی [PostgreSQL 16.16](https://github.com/docker-library/official-images/blob/master/library/postgres) و [Nginx 1.30.9](https://github.com/docker-library/official-images/blob/master/library/nginx). نسخهٔ اصلی پایگاه را با تغییر سادهٔ برچسب ارتقا ندهید.

این استقرار تک‌سروری است. با خرابی دیسک یا قطع شبکهٔ دیتاسنتر سرویس متوقف می‌شود. رشد رسانه و تاریخچه محدودیت کل دیسک دارد. فضای آزاد را هفتگی بررسی و پیش از رسیدن به ۸۰ درصد مصرف، ظرفیت را افزایش دهید.
