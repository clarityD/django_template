#!/bin/zsh
set -Eeuo pipefail

TRAPERR() {
  echo "ERROR at ${(%):-%N}:${LINENO}: ${ZSH_DEBUG_CMD} (exit $?)" >&2
}

die() { echo "[bootstrap] ⛔️ ERROR: $*" >&2; exit 1; }
warn() { echo "[bootstrap] ⚠️ WARN: $*" >&2; }

# ===============================
# Step 0: Load external variables
# ===============================
VARS_FILE="./certs/bootstrap.vars"
[[ -f "$VARS_FILE" ]] || die "Missing bootstrap.vars"
set -a
source "$VARS_FILE"
set +a

# ===============================
# Step 1: Project folder creation
# ===============================
read "NEW_FOLDER?Enter a name for the new project folder: "
[[ -d "../django_template" ]] || die "'django_template' folder not found"

cd ..
mv django_template "$NEW_FOLDER"
cd "$NEW_FOLDER" || die "Could not cd into $NEW_FOLDER"

read "NEW_DB?Enter the Postgres database name for the new project: "

PYTHON_VERSION="3.11.10"
PROJECT_NAME="$(basename "$(pwd)")"

_sed() { sed -i '' "$@"; }

echo "ℹ️ Step 1: Preflight checks"

[[ -f manage.py ]] || die "manage.py missing"
[[ -f requirements.txt ]] || die "requirements.txt missing"
[[ -f config/settings.py ]] || die "config/settings.py missing"
[[ -d certs ]] || die "certs directory missing"

[[ -d templates ]] || warn "templates missing"
[[ -d staticfiles ]] || warn "staticfiles missing"
[[ -d media ]] || warn "media missing"
[[ -d static ]] || warn "static missing"

command -v pyenv >/dev/null 2>&1 || die "pyenv not installed"

eval "$(PYENV_SHELL=zsh pyenv init -)"
eval "$(PYENV_SHELL=zsh pyenv virtualenv-init -)"

[[ -w . ]] || die "Directory not writable"

echo "✅ Preflight complete"

# ===============================
# Step 2: Virtual environment
# ===============================
echo "ℹ️ Step 2: Virtualenv setup"

if ! pyenv versions --bare | grep -qx "$PROJECT_NAME"; then
  pyenv virtualenv "$PYTHON_VERSION" "$PROJECT_NAME"
fi

pyenv activate "$PROJECT_NAME"
pyenv local "$PROJECT_NAME"

# ===============================
# Step 3: Install requirements
# ===============================
echo "ℹ️ Step 3: Installing requirements"
pyenv exec python -m pip install --upgrade pip
pyenv exec pip install -r requirements.txt

# ===============================
# Step 4: Ensure .env
# ===============================
echo "ℹ️ Step 4: .env setup"
[[ -f .env ]] || cp .env.example .env

# ===============================
# Step 5: Django secret key
# ===============================
echo "ℹ️ Step 5: Django secret key"

if grep -q '^DJANGO_SECRET_KEY=CHANGE_ME' .env; then
  KEY=$(python - <<'PY'
from django.core.management.utils import get_random_secret_key
print(get_random_secret_key())
PY
)
  ESC=$(printf '%s' "$KEY" | sed "s/'/'\"'\"'/g")
  _sed "s|^DJANGO_SECRET_KEY=CHANGE_ME|DJANGO_SECRET_KEY='${ESC}'|" .env
fi

# ===============================
# Step 6: Inject env vars
# ===============================
echo "ℹ️ Step 6: Writing environment variables"

ensure_kv() {
  local k="$1" v="$2"
  local q
  q=$(printf '%s' "$v" | sed "s/'/'\"'\"'/g")
  q="'$q'"
  if grep -q "^${k}=" .env; then
    _sed "s|^${k}=.*|${k}=${q}|" .env
  else
    printf "%s=%s\n" "$k" "$q" >> .env
  fi
}

ensure_kv DJANGO_SECURE "$DJANGO_SECURE"
ensure_kv DJANGO_DEBUG "$DJANGO_DEBUG"
ensure_kv DJANGO_ALLOWED_HOSTS "$DJANGO_ALLOWED_HOSTS"
ensure_kv CSRF_TRUSTED_ORIGINS "$CSRF_TRUSTED_ORIGINS"
ensure_kv TIME_ZONE "$TIME_ZONE"
ensure_kv LANGUAGE_CODE "$LANGUAGE_CODE"
ensure_kv CERTS_SOURCE "$CERTS_SOURCE"
ensure_kv CERT_FILE "$CERT_FILE"
ensure_kv KEY_FILE "$KEY_FILE"
ensure_kv DJANGO_SUPERUSER_USERNAME "$DJANGO_SUPERUSER_USERNAME"
ensure_kv DJANGO_SUPERUSER_EMAIL "$DJANGO_SUPERUSER_EMAIL"
ensure_kv DB_ENGINE "$DB_ENGINE"
ensure_kv DB_NAME "${DB_NAME:-$NEW_DB}"
ensure_kv DB_USER "$DB_USER"
ensure_kv DB_PASSWORD "$DB_PASSWORD"
ensure_kv DB_HOST "$DB_HOST"
ensure_kv DB_PORT "$DB_PORT"
ensure_kv DB_SSL_ROOT_CERT "$DB_SSL_ROOT_CERT"
ensure_kv DB_SSL_MODE "$DB_SSL_MODE"
ensure_kv DB_ROLE "$DB_ROLE"
ensure_kv DB_DEV_USER "$DB_DEV_USER"
ensure_kv DB_DEV_PASSWORD "$DB_DEV_PASSWORD"
ensure_kv ENV "$ENV"

# ===============================
# Step 7: Load env
# ===============================
echo "ℹ️ Step 7: Loading .env"
set -a; source .env; set +a

# ===============================
# Step 8: Link certs
# ===============================
echo "ℹ️ Step 8: Linking certs"

ln -sf "$REAL_CERT_DIR/$CERT_FILE" "$CERTS_SOURCE/$CERT_FILE"
ln -sf "$REAL_CERT_DIR/$KEY_FILE" "$CERTS_SOURCE/$KEY_FILE"
ln -sf "$REAL_CA_DIR/$DB_SSL_ROOT_CERT" "$CERTS_SOURCE/$DB_SSL_ROOT_CERT"

# ===============================
# Step 9: Database reset
# ===============================
echo "ℹ️ Step 9: Database setup"

[[ -f db.sqlite3 ]] && rm -f db.sqlite3
python manage.py migrate --noinput
python manage.py collectstatic --noinput

# ===============================
# Step 10: Superuser
# ===============================
echo "ℹ️ Step 10: Superuser creation"

python manage.py shell <<'PY'
import os
from django.contrib.auth import get_user_model
u=os.getenv("DJANGO_SUPERUSER_USERNAME")
e=os.getenv("DJANGO_SUPERUSER_EMAIL")
p=os.getenv("DJANGO_SUPERUSER_PASSWORD")
User=get_user_model()
if u and e and p and not User.objects.filter(username=u).exists():
    User.objects.create_superuser(u,e,p)
    print("Superuser created")
PY

# ===============================
# Step 11: Git reset
# ===============================
echo "ℹ️ Step 11: Git reinit"

rm -rf .git
git init
git add .
git commit -m "Initial commit"

echo "✅ Bootstrap complete"
echo ""
echo "After opening the project in PyCharm, it will need to be renamed."
echo ""
echo "1. Configure the interpreter to use the newly created virtualenv: ${PROJECT_NAME}"
echo ""
echo "2. In PyCharm, go to:"
echo "   Run → Edit Configurations… → + → Python"
echo "      Name: Django (HTTPS)"
echo "      Script path: ${PYCHARM_PROJECTS_ROOT}/${PROJECT_NAME}/manage.py"
echo "      Script parameters: runserver_plus --cert-file certs/$(basename "${CERT_FILE}") --key-file certs/$(basename "${KEY_FILE}") ${DJANGO_RUNSERVER_HOST}:${DJANGO_RUNSERVER_PORT}"
echo "      Working directory: ${PYCHARM_PROJECTS_ROOT}/${PROJECT_NAME}"
echo ""
