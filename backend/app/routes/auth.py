import os
from datetime import datetime, timedelta, timezone
from functools import wraps
import jwt
from flask import Blueprint, request, jsonify, g
from app.models.user import authenticate_user, USERS_DB

auth_bp = Blueprint("auth", __name__, url_prefix="/api/auth")

def _get_secret() -> str:
    return os.getenv("JWT_SECRET_KEY", "dev-fallback-secret-key")

def token_required(f):
    @wraps(f)
    def decorated(*args, **kwargs):
        auth_header = request.headers.get("Authorization", "")
        if not auth_header.startswith("Bearer "):
            return jsonify({"message": "Token lipsă sau invalid."}), 401

        token = auth_header.split(" ", 1)[1]
        try:
            payload = jwt.decode(token, _get_secret(), algorithms=["HS256"])
            g.current_user = payload
        except jwt.ExpiredSignatureError:
            return jsonify({"message": "Sesiunea a expirat. Autentifică-te din nou."}), 401
        except jwt.InvalidTokenError:
            return jsonify({"message": "Token invalid."}), 401

        return f(*args, **kwargs)
    return decorated

@auth_bp.post("/login")
def login():
    data = request.get_json(silent=True) or {}
    email = data.get("email", "")
    password = data.get("password", "")

    if not email or not password:
        return jsonify({"message": "Email-ul și parola sunt obligatorii."}), 400

    user = authenticate_user(email, password)
    if not user:
        return jsonify({"message": "Email sau parolă incorectă."}), 401

    now = datetime.now(timezone.utc)
    payload = {
        "sub": str(user["id"]),
        "email": user["email"],
        "role": user["role"],
        "iat": now,
        "exp": now + timedelta(hours=8)
    }
    token = jwt.encode(payload, _get_secret(), algorithm="HS256")

    return jsonify({
        "access_token": token,
        "user": user
    }), 200

@auth_bp.get("/me")
@token_required
def me():
    email = g.current_user.get("email")
    user = USERS_DB.get(email)
    if not user:
        return jsonify({"message": "Utilizator negăsit."}), 404
    return jsonify({
        "id": user["id"],
        "email": user["email"],
        "name": user["name"],
        "role": user["role"]
    }), 200