from typing import Any, Optional

from pydantic import BaseModel, ConfigDict, Field


class TraceLogEntry(BaseModel):
    model_config = ConfigDict(populate_by_name=True, serialize_by_alias=True)

    level: str
    step: str
    message: str
    timestamp_ms: int = Field(..., alias="timestampMs")
    data: Optional[dict[str, Any]] = None


class InitPaymentRequest(BaseModel):
    model_config = ConfigDict(populate_by_name=True)

    user_id: str = Field(..., alias="userId", min_length=1)
    subscription_id: str = Field(..., alias="subscriptionId", min_length=1)
    email: Optional[str] = None
    phone: Optional[str] = None
    is_debug: bool = Field(False, alias="isDebug")
    # Переопределение длительности для тестов (мс). null = из тарифа (обычно месяц).
    duration_ms: Optional[int] = Field(None, alias="durationMs", ge=1)


class InitPaymentResponse(BaseModel):
    model_config = ConfigDict(populate_by_name=True, serialize_by_alias=True)

    success: bool
    payment_id: str = Field(..., alias="paymentId")
    order_id: str = Field(..., alias="orderId")
    amount: int
    status: str
    payment_url: str = Field(..., alias="paymentURL")
    error_code: str = Field("", alias="errorCode")
    message: str = ""
    logs: list[TraceLogEntry] = Field(default_factory=list)
    details: dict[str, Any] = Field(default_factory=dict)


class ConfirmPaymentRequest(BaseModel):
    model_config = ConfigDict(populate_by_name=True)

    user_id: str = Field(..., alias="userId", min_length=1)
    payment_id: str = Field(..., alias="paymentId", min_length=1)
    is_debug: bool = Field(False, alias="isDebug")


class SubscriptionData(BaseModel):
    """Каноническая модель подписки в Users/{uid}.subscription."""

    model_config = ConfigDict(populate_by_name=True, serialize_by_alias=True)

    id_subscription: str = Field(..., alias="idSubscription")
    id_user: str = Field(..., alias="idUser")
    payment_id: str = Field(..., alias="paymentId")
    date_start: int = Field(..., alias="dateStart")
    date_end: int = Field(..., alias="dateEnd")
    amount: int
    name: str
    duration_days: int = Field(0, alias="durationDays")
    is_active: bool = Field(True, alias="isActive")
    updated_at_ms: int = Field(0, alias="updatedAtMs")
    rebill_id: str = Field("", alias="rebillId")
    auto_renew: bool = Field(True, alias="autoRenew")
    customer_key: str = Field("", alias="customerKey")
    last_charge_at_ms: int = Field(0, alias="lastChargeAtMs")
    last_charge_status: str = Field("", alias="lastChargeStatus")
    renew_attempts: int = Field(0, alias="renewAttempts")
    is_debug: bool = Field(False, alias="isDebug")
    # Если > 0 — фактический период подписки/продления в мс (тест: 1 минута).
    duration_ms: int = Field(0, alias="durationMs")


class PaymentStatusResponse(BaseModel):
    model_config = ConfigDict(populate_by_name=True, serialize_by_alias=True)

    success: bool
    status: str
    payment_id: str = Field(..., alias="paymentId")
    order_id: str = Field("", alias="orderId")
    amount: int = 0
    error_code: str = Field("", alias="errorCode")
    message: str = ""
    subscription: Optional[SubscriptionData] = None
    subscription_applied: bool = Field(False, alias="subscriptionApplied")
    logs: list[TraceLogEntry] = Field(default_factory=list)
    details: dict[str, Any] = Field(default_factory=dict)


class CancelSubscriptionRequest(BaseModel):
    model_config = ConfigDict(populate_by_name=True)

    user_id: str = Field(..., alias="userId", min_length=1)
    is_debug: bool = Field(False, alias="isDebug")


class CancelSubscriptionResponse(BaseModel):
    model_config = ConfigDict(populate_by_name=True, serialize_by_alias=True)

    success: bool
    refund_amount: int = Field(0, alias="refundAmount")
    error_code: str = Field("", alias="errorCode")
    message: str = ""
    logs: list[TraceLogEntry] = Field(default_factory=list)
    details: dict[str, Any] = Field(default_factory=dict)


class SubscriptionPlanItem(BaseModel):
    model_config = ConfigDict(populate_by_name=True, serialize_by_alias=True)

    id: str
    name: str
    amount: int
    duration_days: int = Field(..., alias="durationDays")


class SubscriptionPlansResponse(BaseModel):
    model_config = ConfigDict(populate_by_name=True, serialize_by_alias=True)

    items: list[SubscriptionPlanItem] = Field(default_factory=list)


class SubscriptionStatusResponse(BaseModel):
    model_config = ConfigDict(populate_by_name=True, serialize_by_alias=True)

    active: bool
    expired_and_cleared: bool = Field(False, alias="expiredAndCleared")
    renewed: bool = False
    remaining_ms: int = Field(0, alias="remainingMs")
    refund_amount: int = Field(0, alias="refundAmount")
    subscription: Optional[SubscriptionData] = None
    message: str = ""
    error_code: str = Field("", alias="errorCode")
    auto_renew: bool = Field(False, alias="autoRenew")
    logs: list[TraceLogEntry] = Field(default_factory=list)
    details: dict[str, Any] = Field(default_factory=dict)


class BootstrapResult(BaseModel):
    model_config = ConfigDict(populate_by_name=True, serialize_by_alias=True)

    scanned: int = 0
    active: int = 0
    expired: int = 0
    migrated: int = 0
    invalid: int = 0
    renewed: int = 0
    logs: list[TraceLogEntry] = Field(default_factory=list)
    details: dict[str, Any] = Field(default_factory=dict)


class RenewCycleResult(BaseModel):
    model_config = ConfigDict(populate_by_name=True, serialize_by_alias=True)

    checked: int = 0
    renewed: int = 0
    cleared: int = 0
    failed: int = 0
    skipped: int = 0
    logs: list[TraceLogEntry] = Field(default_factory=list)
    details: dict[str, Any] = Field(default_factory=dict)


class PendingPayment(BaseModel):
    payment_id: str
    order_id: str
    user_id: str
    subscription_id: str
    name: str
    amount: int
    duration_days: int
    email: Optional[str] = None
    created_at_ms: int
    recurrent: bool = True
    is_debug: bool = False
    duration_ms: int = 0

    def to_firestore(self) -> dict[str, Any]:
        return {
            "paymentId": self.payment_id,
            "orderId": self.order_id,
            "userId": self.user_id,
            "subscriptionId": self.subscription_id,
            "name": self.name,
            "amount": self.amount,
            "durationDays": self.duration_days,
            "email": self.email,
            "createdAtMs": self.created_at_ms,
            "recurrent": self.recurrent,
            "isDebug": self.is_debug,
            "durationMs": self.duration_ms,
        }

    @classmethod
    def from_firestore(cls, data: dict[str, Any]) -> "PendingPayment":
        raw_debug = data.get("isDebug", False)
        if isinstance(raw_debug, str):
            is_debug = raw_debug.strip().lower() in {"1", "true", "yes", "y"}
        else:
            is_debug = bool(raw_debug)
        return cls(
            payment_id=str(data.get("paymentId", "")),
            order_id=str(data.get("orderId", "")),
            user_id=str(data.get("userId", "")),
            subscription_id=str(data.get("subscriptionId", "")),
            name=str(data.get("name", "")),
            amount=int(data.get("amount", 0) or 0),
            duration_days=int(data.get("durationDays", 0) or 0),
            email=data.get("email"),
            created_at_ms=int(data.get("createdAtMs", 0) or 0),
            recurrent=bool(data.get("recurrent", True)),
            is_debug=is_debug,
            duration_ms=int(data.get("durationMs", 0) or 0),
        )
