# نگهداری و پایش محلی

## اجرای دستی

```bash
./scripts/status.sh
./scripts/certificate-check.sh
./scripts/health-check.sh
```

وضعیت محلی سلامت ظرف‌ها، پاسخ HTTPS، اتصال PostgreSQL و قابلیت نوشتن در محل رسانه با کاربر Synapse را می‌سنجد. هشدار مصرف دیسک از ۸۰ درصد و وضعیت بحرانی از ۹۰ درصد شروع می‌شود. سن جدیدترین فایل پشتیبان کامل با BACKUP_MAX_HOURS سنجیده می‌شود و پیش‌فرض ۳۶ ساعت است. این بررسی سلامت محتوای آرشیو را اثبات نمی‌کند. بازیابی آزمایشی دوره‌ای انجام دهید.

گواهی در بازه‌های ۳۰، ۱۴ و ۷ روز هشدار دارد. از هفت روز یا کمتر، فرمان با خطا خارج می‌شود. برای نصب گواهی جدید از `./scripts/setup-ssl.sh /path/fullchain.pem /path/privkey.pem` استفاده کنید. اسکریپت زنجیرهٔ اعتماد، هر دو نام و تطابق کلید را می‌سنجد، سپس Nginx را بازخوانی و اثر انگشت گواهی ارائه‌شده را بررسی می‌کند. در صورت شکست، جفت قبلی بازمی‌گردد. نسخهٔ قبلی در مسیر خصوصی TLS با نام previous.pem باقی می‌ماند. اگر برق هنگام جایگزینی قطع شد، اجرای مجدد نصب یا setup-ssl تراکنش باقی‌مانده را برمی‌گرداند.

## زمان‌بندی اختیاری با systemd

نمونه‌ها برای پروژه در /opt/private-matrix و اجرا با دسترسی ریشه تعریف شده‌اند. اگر پروژه جای دیگری است، WorkingDirectory و ExecStart را قبل از نصب واحدها به مسیر خود تغییر دهید. ابتدا کلید عمومی گیرندهٔ معتبر را با راهنمای پشتیبان در حلقهٔ کلید GPG ریشه وارد و اثر انگشت آن را مستقل بررسی کنید. بدون گیرنده، پشتیبان اجرا نمی‌شود.

```bash
install -d -m 0700 /etc/private-matrix
read -rp 'Backup recipient fingerprint: ' FPR
(umask 077; printf 'BACKUP_TO=%s\nBACKUP_MAX_HOURS=36\n' "$FPR" > /etc/private-matrix/maintenance.env)
install -m 0644 config/systemd/private-matrix-*.service config/systemd/private-matrix-*.timer /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now private-matrix-{backup,status,certificate-check}.timer
systemctl list-timers 'private-matrix-*'
journalctl -u private-matrix-status.service -u private-matrix-backup.service -u private-matrix-certificate-check.service
```

پایش هر ۱۵ دقیقه اجرا می‌شود. پشتیبان هر روز ساعت ۰۳:۰۷ به وقت سرور اجرا می‌شود و وقفهٔ کوتاه سرویس دارد. پایش ممکن است در زمان پشتیبان‌گیری موقتاً خطا بدهد. نتیجه را در journal بررسی کنید. مسیر جدا با BACKUP_DIR و حذف اختیاری با PRUNE=yes و KEEP_DAYS قابل تنظیم است. فایل تنظیم زمان‌بندی کلید خصوصی یا رمز نمی‌خواهد.
