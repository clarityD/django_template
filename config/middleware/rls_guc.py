# app/middleware/rls_guc.py
import hashlib
from django.db import connection

def _sha256_hex(s: str) -> str:
    return hashlib.sha256(s.encode("utf-8")).hexdigest()

class SetPostgresGUCsMiddleware:
    """
    Per-request GUCs for RLS:
      app.user_id     : user.id (text) if authenticated
      app.session_sha : sha256(session_key).hex()
      app.is_admin    : 'true' if staff/superuser
    """
    def __init__(self, get_response):
        self.get_response = get_response

    def __call__(self, request):
        # ensure a session key exists (creates one lazily)
        if request.session.session_key is None:
            request.session.save()

        user_id = str(request.user.id) if request.user.is_authenticated else None
        session_key = request.session.session_key or ""
        session_sha = _sha256_hex(session_key) if session_key else ""
        is_admin = "true" if (request.user.is_authenticated and (request.user.is_staff or request.user.is_superuser)) else None

        with connection.cursor() as cur:
            cur.execute("SET LOCAL app.user_id = %s;", [user_id] if user_id else [])
            if not user_id:
                cur.execute("SET LOCAL app.user_id TO DEFAULT;")
            cur.execute("SET LOCAL app.session_sha = %s;", [session_sha] if session_sha else [])
            if not session_sha:
                cur.execute("SET LOCAL app.session_sha TO DEFAULT;")
            cur.execute("SET LOCAL app.is_admin = %s;", [is_admin] if is_admin else [])
            if not is_admin:
                cur.execute("SET LOCAL app.is_admin TO DEFAULT;")

        return self.get_response(request)

