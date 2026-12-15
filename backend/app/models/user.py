from enum import Enum
import re
from werkzeug.security import generate_password_hash, check_password_hash


class UserRole(str, Enum):
    UTILIZATOR = "utilizator"
    MODERATOR = "moderator"
    ADMIN = "admin"


EMAIL_REGEX = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")


def validate_password(password: str) -> str | None:
    if not isinstance(password, str) or len(password) < 8 or len(password) > 64:
        return "Password must be between 8 and 64 characters."
    if any(ch.isspace() for ch in password):
        return "Password must not contain spaces."
    return None


# Store temporar în memorie până la conectarea PostgreSQL
USERS_DB: dict[str, dict] = {
    "admin@example.com": {
        "id": 1,
        "email": "admin@example.com",
        "name": "Administrator",
        "role": UserRole.ADMIN.value,
        "password_hash": generate_password_hash("Admin123!")
    }
}


def serialize_user(user: dict) -> dict:
    return {
        "id": user["id"],
        "email": user["email"],
        "name": user["name"],
        "role": user["role"]
    }


def create_user(email: str, password: str, name: str = "", role: str = UserRole.UTILIZATOR.value) -> tuple[dict | None, str | None]:
    normalized_email = (email or "").lower().strip()
    if not EMAIL_REGEX.match(normalized_email):
        return None, "Invalid email format."

    if normalized_email in USERS_DB:
        return None, "An account with this email already exists."

    pwd_error = validate_password(password)
    if pwd_error:
        return None, pwd_error

    allowed_roles = {r.value for r in UserRole}
    if role not in allowed_roles:
        return None, f"Invalid role. Allowed values: {', '.join(allowed_roles)}."

    new_id = max((u["id"] for u in USERS_DB.values()), default=0) + 1
    display_name = name.strip() or normalized_email.split("@")[0]

    user = {
        "id": new_id,
        "email": normalized_email,
        "name": display_name,
        "role": role,
        "password_hash": generate_password_hash(password)
    }
    USERS_DB[normalized_email] = user
    return serialize_user(user), None


def authenticate_user(email: str, password: str) -> dict | None:
    normalized_email = (email or "").lower().strip()
    user = USERS_DB.get(normalized_email)
    if user and check_password_hash(user["password_hash"], password):
        return serialize_user(user)
    return None