#!/usr/bin/env bash
# Установка корневых сертификатов НУЦ Минцифры (Russian Trusted CA).
# Нужны для HTTPS к securepay.tinkoff.ru и другим сервисам с РФ-сертификатами.
set -euo pipefail

DIR=/usr/local/share/ca-certificates/russian_trusted
mkdir -p "$DIR"
cd "$DIR"

curl -fsSL -o russian_trusted_root_ca_pem.crt \
  https://gu-st.ru/content/lending/russian_trusted_root_ca_pem.crt
curl -fsSL -o russian_trusted_sub_ca_pem.crt \
  https://gu-st.ru/content/lending/russian_trusted_sub_ca_pem.crt

update-ca-certificates -v

echo "--- verify openssl ---"
echo | openssl s_client -connect securepay.tinkoff.ru:443 \
  -servername securepay.tinkoff.ru 2>&1 | grep -E 'Verify return code|Russian Trusted' || true

# Python httpx/certifi в venv не всегда берёт системный store —
# дописываем НУЦ и в certifi bundle сервиса, если venv есть.
VENV_CERTIFI=/opt/fitplayer_backend/.venv/bin/python
if [[ -x "$VENV_CERTIFI" ]]; then
  "$VENV_CERTIFI" - <<'PY'
import pathlib
import certifi
bundle = pathlib.Path(certifi.where())
root = pathlib.Path("/usr/local/share/ca-certificates/russian_trusted/russian_trusted_root_ca_pem.crt")
sub = pathlib.Path("/usr/local/share/ca-certificates/russian_trusted/russian_trusted_sub_ca_pem.crt")
text = bundle.read_text(encoding="utf-8")
extra = "\n".join(p.read_text(encoding="utf-8") for p in (root, sub) if p.exists())
if "Russian Trusted Root CA" not in text and extra.strip():
    bundle.write_text(text.rstrip() + "\n" + extra + "\n", encoding="utf-8")
    print(f"Appended Russian Trusted CA to {bundle}")
else:
    print(f"certifi already has Russian Trusted CA or nothing to append: {bundle}")
PY
fi

echo "Done. Restart: systemctl restart fitplayer_back"
