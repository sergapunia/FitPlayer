import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/subscription_user_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/subscription_status_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const status = SubscriptionStatusService();
  final now = DateTime.utc(2026, 10, 22, 15);

  SubscriptionUserModel sub({required int dateEnd, int? dateStart}) {
    return SubscriptionUserModel(
      idSubscription: 'plan',
      idUser: 'user',
      paymentId: 'pay',
      dateStart: dateStart ?? now.millisecondsSinceEpoch,
      dateEnd: dateEnd,
      amount: 79900,
      name: '3 Месяца',
      durationDays: 90,
    );
  }

  group('premiumRemaining', () {
    test('returns remaining when dateEnd is in the future', () {
      final remaining = status.premiumRemaining(
        sub(dateEnd: now.add(const Duration(days: 19, hours: 22)).millisecondsSinceEpoch),
        now: now,
      );
      expect(remaining, isNotNull);
      expect(remaining!.inDays, 19);
    });

    test('returns null for expired, missing or zero dateEnd', () {
      expect(
        status.premiumRemaining(
          sub(dateEnd: now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch),
          now: now,
        ),
        isNull,
      );
      expect(status.premiumRemaining(null, now: now), isNull);
      expect(status.premiumRemaining(sub(dateEnd: 0), now: now), isNull);
    });
  });

  group('resolvePremiumRemaining', () {
    test('keeps server remaining when local subscription is empty', () {
      final kept = status.resolvePremiumRemaining(
        localRemaining: null,
        alreadyConfirmed: const Duration(days: 19, hours: 22),
      );
      expect(kept, const Duration(days: 19, hours: 22));
    });

    test('prefers local remaining when it is still active', () {
      final kept = status.resolvePremiumRemaining(
        localRemaining: const Duration(days: 5),
        alreadyConfirmed: const Duration(days: 19),
      );
      expect(kept, const Duration(days: 5));
    });

    test('does not keep expired server remaining', () {
      expect(
        status.resolvePremiumRemaining(
          localRemaining: null,
          alreadyConfirmed: Duration.zero,
        ),
        isNull,
      );
    });

    test('local expired subscription is not kept by in-memory remaining', () {
      expect(
        status.resolvePremiumRemaining(
          localRemaining: null,
          alreadyConfirmed: const Duration(days: 3),
          hasLocalSubscription: true,
        ),
        isNull,
      );
    });
  });

  group('isContentUnlocked', () {
    test('unlocks by premium, demo or admin', () {
      expect(
        status.isContentUnlocked(
          premiumDuration: const Duration(days: 1),
          demoDuration: null,
          isAdmin: false,
        ),
        isTrue,
      );
      expect(
        status.isContentUnlocked(
          premiumDuration: null,
          demoDuration: const Duration(hours: 2),
          isAdmin: false,
        ),
        isTrue,
      );
      expect(
        status.isContentUnlocked(
          premiumDuration: null,
          demoDuration: null,
          isAdmin: true,
        ),
        isTrue,
      );
      expect(
        status.isContentUnlocked(
          premiumDuration: null,
          demoDuration: null,
          isAdmin: false,
        ),
        isFalse,
      );
    });
  });

  group('demoRemaining', () {
    test('no createDate — no demo', () {
      final user = UserModel(email: 'a@b.c', subscription: null);
      expect(status.demoRemaining(user, now: now), isNull);
    });
  });

  group('SubscriptionUserModel.fromMap', () {
    test('parses string/double dates from manual grant payloads', () {
      final parsed = SubscriptionUserModel.fromMap({
        'idSubscription': 'RpHtgkeECgUdDz3nvx7q',
        'idUser': 'uid',
        'paymentId': 'manual_1',
        'dateStart': '${now.millisecondsSinceEpoch}',
        'dateEnd': now.add(const Duration(days: 90)).millisecondsSinceEpoch.toDouble(),
        'amount': '79900',
        'name': '3 Месяца',
        'durationDays': 90.0,
        'isActive': 'true',
        'autoRenew': false,
      });
      expect(parsed.amount, 79900);
      expect(parsed.durationDays, 90);
      expect(
        status.premiumRemaining(parsed, now: now),
        isNotNull,
      );
    });
  });
}
