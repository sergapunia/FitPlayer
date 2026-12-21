from __future__ import annotations

import logging
from typing import Optional, Protocol

from google.api_core.exceptions import AlreadyExists
from google.cloud.firestore_v1 import Increment

from payments.domain.services.firebase_client import get_firestore
from promos.domain.models.promo import PromoActivation, PromoCode

logger = logging.getLogger(__name__)

PROMO_CODES = "PromoCodes"
ACTIVATIONS = "activations"


class PromoRepository(Protocol):
    def get(self, code: str) -> Optional[PromoCode]: ...

    def list_all(self) -> list[PromoCode]: ...

    def save(self, promo: PromoCode) -> None: ...

    def delete(self, code: str) -> None: ...

    def has_activation(self, code: str, user_id: str) -> bool: ...

    def create_activation_if_absent(self, activation: PromoActivation) -> bool: ...

    def save_activation(self, activation: PromoActivation) -> None: ...

    def delete_activation(self, code: str, user_id: str) -> None: ...

    def increment_activations(self, code: str) -> None: ...


class FirestorePromoRepository:
    def get(self, code: str) -> Optional[PromoCode]:
        key = _doc_id(code)
        if not key:
            return None
        snap = get_firestore().collection(PROMO_CODES).document(key).get()
        if not snap.exists:
            return None
        return PromoCode.from_firestore(snap.to_dict() or {}, fallback_code=key)

    def list_all(self) -> list[PromoCode]:
        items: list[PromoCode] = []
        for snap in get_firestore().collection(PROMO_CODES).stream():
            items.append(
                PromoCode.from_firestore(snap.to_dict() or {}, fallback_code=snap.id)
            )
        return items

    def save(self, promo: PromoCode) -> None:
        key = _doc_id(promo.code)
        get_firestore().collection(PROMO_CODES).document(key).set(promo.to_firestore())

    def delete(self, code: str) -> None:
        key = _doc_id(code)
        if not key:
            return
        db = get_firestore()
        promo_ref = db.collection(PROMO_CODES).document(key)
        refs = [snap.reference for snap in promo_ref.collection(ACTIVATIONS).stream()]
        refs.append(promo_ref)
        _delete_refs(db, refs)
        logger.info("Promo deleted code=%s activations=%s", key, len(refs) - 1)

    def has_activation(self, code: str, user_id: str) -> bool:
        ref = self._activation_ref(code, user_id)
        if ref is None:
            return False
        return bool(ref.get().exists)

    def create_activation_if_absent(self, activation: PromoActivation) -> bool:
        ref = self._activation_ref(activation.code, activation.user_id)
        if ref is None:
            return False
        try:
            ref.create(activation.to_firestore())
            return True
        except AlreadyExists:
            return False

    def save_activation(self, activation: PromoActivation) -> None:
        ref = self._activation_ref(activation.code, activation.user_id)
        if ref is None:
            return
        ref.set(activation.to_firestore())

    def delete_activation(self, code: str, user_id: str) -> None:
        ref = self._activation_ref(code, user_id)
        if ref is None:
            return
        ref.delete()

    def increment_activations(self, code: str) -> None:
        key = _doc_id(code)
        get_firestore().collection(PROMO_CODES).document(key).set(
            {"activationsCount": Increment(1)},
            merge=True,
        )

    def _activation_ref(self, code: str, user_id: str):
        key = _doc_id(code)
        uid = (user_id or "").strip()
        if not key or not uid:
            return None
        return (
            get_firestore()
            .collection(PROMO_CODES)
            .document(key)
            .collection(ACTIVATIONS)
            .document(uid)
        )


class MemoryPromoRepository:
    """In-memory репозиторий для автотестов."""

    def __init__(self) -> None:
        self.promos: dict[str, PromoCode] = {}
        self.activations: dict[tuple[str, str], PromoActivation] = {}

    def get(self, code: str) -> Optional[PromoCode]:
        key = _doc_id(code)
        promo = self.promos.get(key)
        if promo is None:
            return None
        return PromoCode(**promo.__dict__)

    def list_all(self) -> list[PromoCode]:
        return [PromoCode(**item.__dict__) for item in self.promos.values()]

    def save(self, promo: PromoCode) -> None:
        self.promos[_doc_id(promo.code)] = PromoCode(**promo.__dict__)

    def delete(self, code: str) -> None:
        key = _doc_id(code)
        self.promos.pop(key, None)
        stale = [item for item in self.activations if item[0] == key]
        for item in stale:
            self.activations.pop(item, None)

    def has_activation(self, code: str, user_id: str) -> bool:
        return (_doc_id(code), user_id) in self.activations

    def create_activation_if_absent(self, activation: PromoActivation) -> bool:
        key = (_doc_id(activation.code), activation.user_id)
        if key in self.activations:
            return False
        self.activations[key] = activation
        return True

    def save_activation(self, activation: PromoActivation) -> None:
        self.activations[(_doc_id(activation.code), activation.user_id)] = activation

    def delete_activation(self, code: str, user_id: str) -> None:
        self.activations.pop((_doc_id(code), user_id), None)

    def increment_activations(self, code: str) -> None:
        key = _doc_id(code)
        promo = self.promos.get(key)
        if promo is None:
            return
        promo.activations_count += 1


def _doc_id(code: str) -> str:
    return (code or "").strip().upper()


def _delete_refs(db, refs: list) -> None:
    """Firestore batch принимает не больше 500 операций."""
    step = 400
    for offset in range(0, len(refs), step):
        batch = db.batch()
        for ref in refs[offset : offset + step]:
            batch.delete(ref)
        batch.commit()
