import os
from flask import Flask
from flask_cors import CORS
from dotenv import load_dotenv


def create_app():
    load_dotenv()
    app = Flask(__name__)
    CORS(app, origins=[os.getenv("FRONTEND_ORIGIN", "http://localhost:4200")])

    from .routes.health import bp as health_bp
    app.register_blueprint(health_bp, url_prefix="/api")

    return app
