from werkzeug.security import generate_password_hash, check_password_hash

# Utilizator demo: admin@example.com / Admin123!
USERS_DB = {
    "admin@example.com": {
        "id": 1,
        "email": "admin@example.com",
        "name": "Administrator",
        "role": "admin",
        "password_hash": generate_password_hash("Admin123!")
    }
}

def authenticate_user(email: str, password: str) -> dict | None:
    user = USERS_DB.get(email.lower().strip())
    if user and check_password_hash(user["password_hash"], password):
        return {
            "id": user["id"],
            "email": user["email"],
            "name": user["name"],
            "role": user["role"]
        }
    return None