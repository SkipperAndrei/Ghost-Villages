from flask import Flask
from flask_cors import CORS
from dotenv import load_dotenv

def create_app() -> Flask:
    load_dotenv()
    app = Flask(__name__)

    CORS(app, resources={r"/api/*": {"origins": "http://localhost:4200"}})

    from app.routes.auth import auth_bp
    app.register_blueprint(auth_bp)

    return app