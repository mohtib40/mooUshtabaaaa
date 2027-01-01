# نصب روی اوبونتو ۲۴٫۰۴

## ضروری

۱. سرور اختصاصی این سرویس، IPv4 ثابت و دسترسی کنسول نجات فراهم کنید. در DNS دو رکورد A مانند matrix.example.ir و chat.example.ir به همان نشانی بسازید. اگر IPv6 سالم ندارید رکورد AAAA نسازید. نام اول بخشی دائمی از شناسهٔ کاربران است. فایروال را مطابق [امنیت](security.md) تنظیم کنید.

۲. در زمان اتصال از [مخزن رسمی Docker](https://docs.docker.com/engine/install/ubuntu/) استفاده کنید. روی سرور تازه و بدون نصب متداخل، فایل private-matrix-v1.0.0.zip و فایل متناظر با پسوند .sha256 را در /tmp بگذارید. چکیده را از مسیر معتبر تهیه کنید. برای ورود به پوستهٔ ریشه ابتدا دستور زیر را جداگانه اجرا کنید.

```bash
sudo -i
```

سپس دستورهای زیر را روی سرور تازه اجرا کنید. در صورت خطا پوسته متوقف می‌شود.

```bash
set -e
cd /tmp
sha256sum -c private-matrix-v1.0.0.zip.sha256
apt-get update
apt-get install -y unzip
install -d -m 0700 /opt/private-matrix
unzip -n private-matrix-v1.0.0.zip -d /opt/private-matrix
cd /opt/private-matrix
apt-get install -y ca-certificates curl gnupg openssl python3 util-linux tar coreutils diffutils findutils
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
echo 'deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu noble stable' > /etc/apt/sources.list.d/docker.list
apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable --now docker
docker version
docker compose version
```

۳. یک گواهی عمومی معتبر شامل هر دو نام و کلید خصوصی متناظر بدون گذرواژه تهیه کنید. برای نمونه با دسترسی به DNS و اتصال بین‌المللی، نام‌ها را تغییر دهید، رکوردهای TXT خواسته‌شده را بسازید و تا انتشار صبر کنید.

```bash
apt-get install -y certbot
read -rp "Matrix domain: " MATRIX_DOMAIN
read -rp "Element domain: " WEB_DOMAIN
certbot certonly --manual --preferred-challenges dns -d "$MATRIX_DOMAIN" -d "$WEB_DOMAIN"
./scripts/install.sh
```

نام‌ها را بدون طرح یا پورت، مدیر را با حروف کوچک انگلیسی و مسیر خالی را ترجیحاً /srv/private-matrix وارد کنید. مسیر کامل fullchain.pem و privkey.pem اعلام‌شده توسط Certbot را بدهید. برای مدیر گذرواژهٔ بلند یکتا بسازید. این روش صدور دستی است. پیش از انقضا دوباره صادر کنید و نسخهٔ تازه را نصب کنید:

```bash
./scripts/setup-ssl.sh /etc/letsencrypt/live/"$MATRIX_DOMAIN"/fullchain.pem /etc/letsencrypt/live/"$MATRIX_DOMAIN"/privkey.pem
./scripts/create-user.sh sara
./tests/config-validation.sh
./tests/integration-test.sh
./scripts/status.sh
```

اجرای مجدد نصب تنظیمات ذخیره‌شده را می‌خواند. فایل .env را از دسترس کاربران دیگر خارج کنید. مسیر داده باید خارج از پروژه و در مالکیت ریشه باشد. از تغییر دستی نام سرور و حذف کلید خودداری کنید. نصب را همزمان با عملیات نگهداری اجرا نکنید.

## اختیاری، ارتقای کنترل‌شده

در نسخهٔ فعلی پشتیبان بگیرید. انتشار بعدی را جداگانه آزمایش کنید، یادداشت‌های مهاجرت و شناسه‌های تصاویر را بررسی کنید و فایل‌های پروژه را با حفظ .env جایگزین کنید. سپس اجرا کنید:

```bash
./scripts/update.sh
./tests/integration-test.sh
```

برای ارتقای بدون اینترنت ابتدا تصاویر نسخهٔ جدید را از بستهٔ معتبر بار کنید و گزینهٔ --offline بدهید. برای بازگشت پس از تغییر ساختار پایگاه، کل نسخهٔ قبلی و پشتیبان هم‌زمان آن را بازیابی کنید.

## ادامهٔ نصب پس از وقفه

نصب، تنظیم، پشتیبان، بازیابی، ارتقا، تعویض TLS و ایجاد حساب در یک checkout قفل مشترک دارند. برای یک استقرار از یک مسیر پروژه استفاده کنید. پس از قطع فرایند همان دستور را تکرار کنید. اسکریپت فایل‌های کامل اسرار و کلید امضای موجود را نگه می‌دارد. اگر PostgreSQL راه افتاده ولی ساخت نقش یا پایگاه نیمه‌تمام مانده باشد، نصب SQL اولیه را دوباره به صورت تکرارپذیر اجرا می‌کند. اگر خود initdb قطع شده و مسیر pg ناقص و غیرقابل راه‌اندازی است، نصب را متوقف و نسخهٔ مسیر داده را حفظ کنید. ابتدا علت را بررسی کنید و با دادهٔ واقعی از نسخهٔ پشتیبان بازیابی کنید. پوشهٔ pg را خودکار پاک نکنید.

برای مهاجرت از نسخهٔ قبلی طبق مراحل ارتقا عمل کنید. configure جفت TLS قدیمی را حفظ و فایل واحد جدید را می‌سازد. پس از بازسازی Nginx با update، اسکریپت setup-ssl می‌تواند گواهی تازه را با برگشت خودکار نصب کند.
