# Django Project Template (HTTPS-ready, .env-driven)

This repo is a minimal, security-sane Django template to spin up new projects 
fast without redoing setup. 

## Features: 
1. `.env` config.
2. optional HTTPS dev. 
3. optional postgres or SQLite.
 

---

## Requirements

- Python 3.11 (recommend **pyenv**)
- pip / venv
- macOS or Linux
- (Optional) `django-extensions` for `runserver_plus` (see `requirements.txt`)
- SQLite or postgres (bundled with Python)

---

## Quick start

### 1) Create & activate a virtualenv

Using **pyenv** (recommended):
```bash
pyenv install -s 3.11.10
pyenv virtualenv 3.11.10 "$(basename "$PWD")"
pyenv activate "$(basename "$PWD")"
```

Or with the built-in venv:
```bash
python3 -m venv .venv
source .venv/bin/activate
```

Install deps:
```bash
pip install --upgrade pip
pip install -r requirements.txt
```

### 2) Create your `.env`

Copy the example and fill it:
```bash
cp .env.example .env
```

- Generate and **quote** a secret key:
  ```bash
  python -c "from django.core.management.utils import get_random_secret_key as g; print(g())"
  ```

  Put it in `.env`:
  ```dotenv
  DJANGO_SECRET_KEY='paste_generated_key_here'
  ```

- Typical local values:
  ```dotenv
  DJANGO_DEBUG=True
  DJANGO_SECURE="0"            # set to "1" if you run HTTPS locally
  DJANGO_ALLOWED_HOSTS=localhost,127.0.0.1
  CSRF_TRUSTED_ORIGINS=https://localhost,https://127.0.0.1
  TIME_ZONE=America/Los_Angeles
  LANGUAGE_CODE=en-us
  ```

- (Optional HTTPS) Place or symlink dev certs:
  ```bash
  certs/localhost.crt
  certs/localhost.key
  ```
  And set:
  ```dotenv
  CERTS_SOURCE=./certs
  CERT_FILE=localhost.crt
  KEY_FILE=localhost.key
  ```

- (Optional) preseed a superuser (used by the one-liner below):
  ```dotenv
  DJANGO_SUPERUSER_USERNAME=admin
  DJANGO_SUPERUSER_EMAIL=admin@example.com
  DJANGO_SUPERUSER_PASSWORD='replace-password'
  ```

### 3) Initialize the database
```bash
python manage.py migrate --noinput
python manage.py collectstatic --noinput
```

Create a superuser (pick **one** approach):

- Interactive:
  ```bash
  python manage.py createsuperuser
  ```

- **Or** from `.env` values (one-liner):
  ```bash
  python - <<'PY'
import os
from django.contrib.auth import get_user_model
u=os.getenv("DJANGO_SUPERUSER_USERNAME"); e=os.getenv("DJANGO_SUPERUSER_EMAIL"); 
p=os.getenv("DJANGO_SUPERUSER_PASSWORD")
if u and e and p:
    U=get_user_model()
    if not U.objects.filter(username=u).exists():
        U.objects.create_superuser(u, e, p); print(f"superuser created: {u}")
    else:
        print(f"superuser exists: {u}")
else:
    print("DJANGO_SUPERUSER_* not fully set; skipping")
PY
  ```

### 4) Run the server

- **HTTPS (preferred if you set certs):**
  ```bash
  python manage.py runserver_plus --cert-file certs/localhost.crt --key-file 
  certs/localhost.key 127.0.0.1:8000
  ```

- **HTTP (fallback):**
  ```bash
  python manage.py runserver 127.0.0.1:8000
  ```

---

## Environment variables (used by `config/settings.py`)

- `DJANGO_SECRET_KEY` — **required**; **quote it** in `.env`.
- `DJANGO_DEBUG` — `"True"` / `"False"`.
- `DJANGO_SECURE` — `"1"` enables secure cookies + `SECURE_SSL_REDIRECT`; `"0"` disables.
- `DJANGO_ALLOWED_HOSTS` — CSV (no scheme), e.g. `localhost,127.0.0.1`.
- `CSRF_TRUSTED_ORIGINS` — CSV **with scheme**, e.g. `https://localhost,https://127.0.0.1`.
- `TIME_ZONE` — e.g. `America/Los_Angeles`.
- `LANGUAGE_CODE` — e.g. `en-us`. 
- `CERTS_SOURCE`, `CERT_FILE`, `KEY_FILE` — for HTTPS dev.

### Superuser seeding (optional):

- `DJANGO_SUPERUSER_USERNAME`, 
  `DJANGO_SUPERUSER_EMAIL`, 
  `DJANGO_SUPERUSER_PASSWORD`.

---

## Project structure

```
.
├── apps/             # your Django apps (add here, e.g. apps/core/)
├── certs/            # dev TLS certs/keys (do not commit secrets)
├── config/           # Django settings/urls/wsgi/asgi
├── media/            # user uploads (ignored)
├── staticfiles/      # collected static files (ignored)
├── templates/        # Django templates
├── .env.example      # safe example env (copy to .env)
├── manage.py
├── requirements.txt
└── README.md
```

PyCharm: the repo includes project settings (e.g., `.idea/*.iml`) to preserve 
folder tagging (Sources/Excluded/Templates). You’ll still select the interpreter 
for each clone. The *.iml files only work on the poseidon host computer. Pycharm
project reset (reinitialization) is necessary on a new box.

---

## Common tasks

- Fresh DB (dev):
  ```bash
  rm -f db.sqlite3
  python manage.py migrate --noinput
  ```

- Show migrations:
  ```bash
  python manage.py showmigrations
  ```

- Django checks / tests:
  ```bash
  python manage.py check
  python manage.py test -v 2
  ```

---

## Git notes

- Default branch: **master**.
- `.env`, SQLite DB, and certs directory/files are ignored.
- If you deleted/rotated sensitive data, remember that removing a file in a 
  later commit does **not** purge history; use `git filter-repo` if needed.

---

## Security

This template avoids committing secrets by design. Treat any real keys/certs 
placed under `certs/` and `.env` as **private** and never commit them. When 
enabling `DJANGO_SECURE="1"`, cookies are marked secure and HTTP→HTTPS redirect 
is enabled.

It also has TLS set between postgres and django.

---


## Disclaimer

This project is provided for educational and research purposes only.

The author makes no representations or warranties regarding the accuracy,
completeness, or suitability of the information or code contained in this
repository. Use at your own risk.
