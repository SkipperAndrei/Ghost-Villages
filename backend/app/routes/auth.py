import os
from datetime import datetime, timedelta, timezone
from functools import wraps
import jwt
from flask import Blueprint, request, jsonify, g
from app.models.user import (
    authenticate_user,
    create_user,
    validate_password,
    serialize_user,
    USERS_DB,
    EMAIL_REGEX,
)

auth_bp = Blueprint("auth", __name__, url_prefix="/api/auth")


def _get_secret() -> str:
    secret = os.getenv("JWT_SECRET_KEY")
    if not secret:
        raise RuntimeError("JWT_SECRET_KEY is not set in environment variables.")
    return secret


def _issue_token(user: dict) -> str:
    now = datetime.now(timezone.utc)
    payload = {
        "sub": str(user["id"]),
        "email": user["email"],
        "role": user["role"],
        "iat": now,
        "exp": now + timedelta(hours=8),
    }
    return jwt.encode(payload, _get_secret(), algorithm="HS256")


def token_required(f):
    @wraps(f)
    def decorated(*args, **kwargs):
        auth_header = request.headers.get("Authorization", "")
        if not auth_header.startswith("Bearer "):
            return jsonify({"message": "Missing or invalid authorization token."}), 401

        token = auth_header.split(" ", 1)[1]
        try:
            payload = jwt.decode(token, _get_secret(), algorithms=["HS256"])
            g.current_user = payload
        except jwt.ExpiredSignatureError:
            return jsonify({"message": "Token has expired."}), 401
        except jwt.InvalidTokenError:
            return jsonify({"message": "Invalid token."}), 401

        return f(*args, **kwargs)
    return decorated


@auth_bp.post("/check-email")
def check_email():
    data = request.get_json(silent=True) or {}
    email = (data.get("email") or "").lower().strip()

    if not EMAIL_REGEX.match(email):
        return jsonify({"message": "Please enter a valid email address."}), 400

    return jsonify({"email": email, "valid": True}), 200


@auth_bp.post("/register")
def register():
    data = request.get_json(silent=True) or {}
    email = data.get("email", "")
    password = data.get("password", "")
    name = data.get("name", "")

    user, error = create_user(email=email, password=password, name=name)
    if error:
        status = 409 if "already exists" in error else 400
        return jsonify({"message": error}), status

    token = _issue_token(user)
    return jsonify({"access_token": token, "user": user}), 201


@auth_bp.post("/login")
def login():
    data = request.get_json(silent=True) or {}
    email = data.get("email", "")
    password = data.get("password", "")

    if not email or not password or validate_password(password) is not None:
        return jsonify({"message": "Invalid email or password."}), 401

    user = authenticate_user(email, password)
    if not user:
        return jsonify({"message": "Invalid email or password."}), 401

    token = _issue_token(user)
    return jsonify({"access_token": token, "user": user}), 200


@auth_bp.get("/me")
@token_required
def me():
    email = g.current_user.get("email")
    user = USERS_DB.get(email)
    if not user:
        return jsonify({"message": "User not found."}), 404
    return jsonify(serialize_user(user)), 200