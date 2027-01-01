# بستهٔ نصب بدون اینترنت

## پیش از قطع ارتباط

روی لینوکس amd64 با Docker و Compose، از نسخهٔ بررسی‌شده و تمیز پروژه استفاده کنید. مسیر خروجی باید جدید باشد.

```bash
./scripts/prepare-offline.sh /tmp/matrix-bundle
cd /tmp
tar -cf matrix-bundle-v1.0.0.tar matrix-bundle
sha256sum matrix-bundle-v1.0.0.tar
```

چکیدهٔ نهایی را از کانال مطمئن جداگانه نگه دارید. محتوای بسته شامل پروژه، تصاویر، آزمون‌ها و فهرست چکیده‌هاست. تنظیمات شخصی، گواهی، داده و بسته‌های سیستم‌عامل جدا هستند. از ارسال پوشهٔ کاری سرور خودداری کنید.

**طرح تأمین سیستم‌عامل:** راه ترجیحی، آماده‌سازی و نگهداری تصویر ماشین Ubuntu 24.04 amd64 با ابزارهای [نصب](installation.md) و سرویس Docker فعال، پیش از ورود هر راز است. بازیابی تصویر را روی ماشین جدا بدون اینترنت تمرین کنید. اگر از بسته‌های محلی استفاده می‌کنید، روی کپی دقیق سیستم پایه با مخازن امضاشده، پیش از نصب، فرمان زیر را اجرا و همهٔ debها و چکیدهٔ مورد اعتماد را منتقل کنید. بسته‌های از قبل نصب‌شده در حافظهٔ نهان دانلود نمی‌شوند، پس یکسان بودن پایه ضروری است.

```bash
apt-get --download-only install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin ca-certificates curl gnupg openssl python3 util-linux tar coreutils diffutils findutils
mkdir /tmp/matrix-debs
cp /var/cache/apt/archives/*.deb /tmp/matrix-debs/
cd /tmp/matrix-debs
sha256sum *.deb > SHA256SUMS
sha256sum SHA256SUMS
```

## روی مقصد آفلاین

پس از تطبیق چکیدهٔ فهرست با نسخهٔ مطمئن، در صورت نیاز در پوشهٔ بسته‌های سیستم اجرا کنید:

```bash
sha256sum --strict -c SHA256SUMS
apt-get --no-download install ./*.deb
systemctl enable --now docker
```

در صورت کمبود وابستگی توقف کنید. از مخزن آنلاین استفاده نکنید. بستهٔ پروژه را به /opt منتقل و پیش از استخراج چکیدهٔ آن را با مقدار مستقل مقایسه کنید. مسیر مقصد باید جدید باشد.

```bash
cd /opt
sha256sum matrix-bundle-v1.0.0.tar
tar -xf matrix-bundle-v1.0.0.tar
cd matrix-bundle
sha256sum --strict -c SHA256SUMS
./scripts/install-offline.sh
```

برای بازیابی به جای نصب، فقط `./scripts/install-offline.sh --load-only` را اجرا کنید. بارگذاری Docker می‌تواند برچسب‌های محلی یکسان را جابه‌جا کند. فقط روی میزبان اختصاصی اجرا کنید. فرایند آفلاین از بارگیری شبکه‌ای استفاده نمی‌کند. گواهی معتبر و کلید هر دو نام را از محل امن جداگانه بیاورید. برای کار روزمره وجود بسته، فروشگاه یا رجیستری لازم نیست.
