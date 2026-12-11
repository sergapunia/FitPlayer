import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/subscription_user_model.dart';

/// Чистые расчёты статуса demo/premium и refund.
class SubscriptionStatusService {
  const SubscriptionStatusService();

  /// Демо: 3 дня с даты создания аккаунта. null если истекло или нет createDate.
  Duration? demoRemaining(UserModel user, {DateTime? now}) {
    final created = user.createDate;
    if (created == null) return null;
    final currentDate = now ?? DateTime.now();
    final timeCreated = DateTime.fromMillisecondsSinceEpoch(
      created.millisecondsSinceEpoch,
    );
    final finishDemoDate = timeCreated.add(const Duration(days: 3));
    final remaining = finishDemoDate.difference(currentDate);
    if (remaining.inMilliseconds > 0) return remaining;
    return null;
  }

  /// Остаток платной подписки. null если истекла / нет даты.
  Duration? premiumRemaining(SubscriptionUserModel? subscription, {DateTime? now}) {
    if (subscription == null || subscription.dateEnd <= 0) return null;
    final currentDate = now ?? DateTime.now();
    final timeEnd = DateTime.fromMillisecondsSinceEpoch(subscription.dateEnd);
    final remaining = timeEnd.difference(currentDate);
    if (remaining.inMilliseconds > 0) return remaining;
    return null;
  }

  /// Контент доступен при платной подписке, демо или админе.
  bool isContentUnlocked({
    required Duration? premiumDuration,
    required Duration? demoDuration,
    required bool isAdmin,
  }) {
    return premiumDuration != null || demoDuration != null || isAdmin;
  }

  /// Локальный Users.subscription может быть пустым после ручной выдачи,
  /// пока Firebase/парсер не подтянулся. Серверный remaining не затираем.
  Duration? resolvePremiumRemaining({
    required Duration? localRemaining,
    required Duration? alreadyConfirmed,
    bool hasLocalSubscription = false,
  }) {
    if (localRemaining != null && localRemaining.inMilliseconds > 0) {
      return localRemaining;
    }
    if (hasLocalSubscription) return null;
    if (alreadyConfirmed != null && alreadyConfirmed.inMilliseconds > 0) {
      return alreadyConfirmed;
    }
    return null;
  }

  /// Дней с момента старта подписки (> 0) или null.
  int? completedPremiumDays(
    SubscriptionUserModel? subscription, {
    DateTime? now,
  }) {
    if (subscription?.dateStart == null) return null;
    final currentDate = now ?? DateTime.now();
    final start = DateTime.fromMillisecondsSinceEpoch(subscription!.dateStart);
    final daysPassed = currentDate.difference(start).inDays;
    return daysPassed > 0 ? daysPassed : null;
  }

  /// Полная длительность подписки в календарных днях.
  int subscriptionDurationDays(SubscriptionUserModel? subscription) {
    if (subscription == null) return 0;
    final startMillis = subscription.dateStart;
    final endMillis = subscription.dateEnd;
    final start = DateTime.fromMillisecondsSinceEpoch(startMillis);
    final end = DateTime.fromMillisecondsSinceEpoch(endMillis);
    final startDate = DateTime(start.year, start.month, start.day);
    final endDate = DateTime(end.year, end.month, end.day);
    final days = endDate.difference(startDate).inDays;
    return days > 0 ? days : 0;
  }

  int daysRemainingFromEnd(int? dateEndMs, {DateTime? now}) {
    if (dateEndMs == null) return 0;
    final difference = DateTime.fromMillisecondsSinceEpoch(dateEndMs)
        .difference(now ?? DateTime.now())
        .inDays;
    return difference > 0 ? difference : 0;
  }

  int allDaysInSubscription(SubscriptionUserModel? subscription) {
    if (subscription == null) return 0;
    return DateTime.fromMillisecondsSinceEpoch(subscription.dateEnd)
        .difference(DateTime.fromMillisecondsSinceEpoch(subscription.dateStart))
        .inDays;
  }

  /// Refund: серверный приоритетнее локального пропорционального.
  int refundAmount({
    required int serverRefundAmount,
    required Duration? premiumDuration,
    required int totalDurationDays,
    required int totalAmount,
  }) {
    if (serverRefundAmount > 0) return serverRefundAmount;
    if (premiumDuration == null) return 0;
    final remainDays = premiumDuration.inDays;
    if (remainDays <= 0 || totalDurationDays <= 0) return 0;
    if (remainDays >= totalDurationDays) return totalAmount;
    final amountPerDay = totalAmount / totalDurationDays;
    return (amountPerDay * remainDays).round();
  }
}
