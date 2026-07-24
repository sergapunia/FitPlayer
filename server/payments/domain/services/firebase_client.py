from __future__ import annotations

import logging
from pathlib import Path

import firebase_admin
from firebase_admin import credentials, firestore
from google.cloud.firestore_v1 import Client

from config.settings import settings

logger = logging.getLogger(__name__)
_db: Client | None = None


def init_firebase() -> Client:
    global _db
    if _db is not None:
        return _db

    if not firebase_admin._apps:
        cred_path: Path = settings.firebase_credentials_abs_path
        if not cred_path.exists():
            raise FileNotFoundError(
                f"Firebase service account не найден: {cred_path}. "
                "Скачайте JSON в Firebase Console → Project settings → Service accounts "
                "и положите в server/secrets/firebase-service-account.json "
                "или укажите FIREBASE_CREDENTIALS_PATH в .env"
            )
        cred = credentials.Certificate(str(cred_path))
        firebase_admin.initialize_app(cred)
        logger.info("Firebase Admin initialized from %s", cred_path)

    _db = firestore.client()
    return _db


def get_firestore() -> Client:
    if _db is None:
        return init_firebase()
    return _db
