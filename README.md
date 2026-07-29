Проверка

ssh root@83.222.26.36
5QWxoc%L%Flz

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
