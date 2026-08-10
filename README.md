Проверка

ssh root@83.222.26.36

systemctl status fitplayer_back
curl http://127.0.0.1:8000/health

Снаружи

curl http://83.222.26.36:8000/health

Перезапуск

cd /opt/fitplayer_backend
systemctl daemon-reload
systemctl enable fitplayer_back
systemctl restart fitplayer_back
systemctl status fitplayer_back
journalctl -u fitplayer_back -n 80 --no-pager

# Цикл автопродления: раз в сутки (86400 сек). Переопределение в .env:
# SUBSCRIPTION_CLEANUP_INTERVAL_SEC=86400

Tinkoff SSL (НУЦ Минцифры)

# На сервере один раз:
bash /opt/fitplayer_backend/deploy/install_russian_trusted_ca.sh
# или вручную скопировать скрипт и выполнить.
# Затем:
systemctl daemon-reload
systemctl restart fitplayer_back

# Проверка:
echo | openssl s_client -connect securepay.tinkoff.ru:443 -servername securepay.tinkoff.ru 2>&1 | grep "Verify return code"
# ожидается: Verify return code: 0 (ok)
