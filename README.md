Проверка

ssh root@179.66.187.247

systemctl status fitplayer_back
curl http://127.0.0.1:8000/health

Снаружи

curl http://179.66.187.247:8000/health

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

---

## Remote Config (Firestore)

Документ: **`config/remote_config`**

При старте приложение читает Remote Config из Firestore и применяет настройки.
Успешный ответ сохраняется в SharedPreferences. Если сети нет или Firestore
недоступен — берётся кэш с прошлого запуска; если кэша нет — встроенные defaults.

### Поля

| Поле | Тип | Пример | Назначение |
|---|---|---|---|
| `is_examination` | bool | `false` | Режим проверки сторов. `false` — всем полный контент. `true` — не-РФ получают `review_content_folder` |
| `backend_base_url` | string | `http://179.66.187.247:8000` | Базовый URL FastAPI (платежи, support). Без `/` в конце |
| `full_content_folder` | string | `LM2` | Корневая папка полного контента на Яндекс/Mail |
| `review_content_folder` | string | `LM` | Корневая папка обрезанного контента для проверки |
| `cloud_storage_mode` | string | `auto` | Источник файлов: `auto` (Яндекс+Mail с дополнением), `yandex`, `mail` |

### Логика папок

- `is_examination = false` → всем `full_content_folder`
- `is_examination = true` + РФ → `full_content_folder`
- `is_examination = true` + не РФ / VPN → `review_content_folder`

### Логика облака

- `auto` — листинг склеивается с обоих дисков; файл качается с того, где есть
- `yandex` — только Яндекс.Диск
- `mail` — только Облако Mail.ru

Debug-кнопка переключения источника в шапке может временно переопределить режим
до следующего запуска (после рестарта снова применится Remote Config).

### Как менять

1. Firebase Console → Firestore → коллекция `config` → документ `remote_config`
2. Правишь нужные поля
3. Пользователи подхватят значения при следующем холодном старте приложения
4. Для офлайна сработает кэш прошлого успешного ответа

### Пример документа

```json
{
  "is_examination": false,
  "backend_base_url": "http://179.66.187.247:8000",
  "full_content_folder": "LM2",
  "review_content_folder": "LM",
  "cloud_storage_mode": "auto"
}
```

### Код

- модель: `lib/modules/remote_config/domain/models/remote_config_model.dart`
- загрузка/кэш: `lib/modules/remote_config/domain/repository/remote_config_repo.dart`
- применение: `lib/modules/remote_config/domain/services/remote_config_applier.dart`
- старт: `lib/main.dart` (`RemoteConfigRepo().fetch()` → `RemoteConfigApplier().apply(...)`)

Приоритет URL API: `--dart-define=API_BASE_URL=...` > Remote Config > встроенный прод.

### Telegram-бот (админы)

Клавиатура команд показывается **только админам**.

Список админов бота — Firestore `Admins/list_admins`:

```json
{
  "admins": ["admin@mail.ru"],
  "telegramUsernames": ["sergapunia", "BorodulinVM"],
  "telegramChatIds": [123456789]
}
```

Дополнительно можно задать env:
- `TELEGRAM_ADMIN_USERNAMES=user1,user2`
- `TELEGRAM_ADMIN_CHAT_IDS=111,222`

Кнопки админа:
- Выдать подписку
- Изменить дату подписки
- Проверка: ВКЛ / Проверка: ВЫКЛ → пишет `config/remote_config.is_examination`
- Статус конфига → текущие поля Remote Config

Команды: `/exam_on`, `/exam_off`, `/status`, `/grant`, `/editdate`, `/cancel`.
