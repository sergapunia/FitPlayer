// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'dart:async';

import 'package:fitplayer_flutter/core/constants/debug_flags.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/auth/domain/repository/auth_repo.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/subscription_user_model.dart';
import 'package:fitplayer_flutter/core/di/app_container.dart';
import 'package:fitplayer_flutter/modules/payment/domain/repository/payment_api_repo.dart';
import 'package:fitplayer_flutter/modules/payment/domain/repository/subscription_catalog_repo.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/admin_email_matcher.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/premium_plan_pricing.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/pending_payment_store.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/subscription_status_service.dart';

final premiumProvider = StateNotifierProvider<PremiumNotifier, PremiumState>(
  (ref) => PremiumNotifier(
    ref: ref,
    api: ref.watch(paymentApiRepoProvider),
  ),
);

class PremiumNotifier extends StateNotifier<PremiumState> {
  Ref ref;
  final PaymentApiRepo? _apiOverride;
  final SubscriptionCatalogRepo _catalog = SubscriptionCatalogRepo();
  final SubscriptionStatusService _status = const SubscriptionStatusService();
  int _serverRefundAmount = 0;
  bool _didInitOnce = false;
  Future<void>? _inFlight;
  Timer? _expiryTicker;

  late final PaymentApiRepo _api = _apiOverride ?? PaymentApiRepo();

  PremiumNotifier({required this.ref, PaymentApiRepo? api})
    : _apiOverride = api,
      super(
        PremiumState(
          isAdmin: false,
          premiumItems: [],
          demoDuration: null,
          premiumDuration: null,
          complitedPremiumDays: null,
          isPremium: false,
          isLoading: true,
        ),
      );


  Future<void> init() {
    return _inFlight ??= _initBody().whenComplete(() => _inFlight = null);
  }

  Future<void> _initBody() async {
    final showLoader = !_didInitOnce;
    if (showLoader) {
      state = state.copyWith(isLoading: true);
    }
    try {
      await _syncSubscriptionWithServer();
      await _chekIsAdmin();
      chekIsPremium();
      await initItems();
      _applyDebugForcePremium();
      _startExpiryTicker();
      log("Status premium:\n$state");
    } finally {
      _didInitOnce = true;
      state = state.copyWith(isLoading: false);
    }
  }

  void _startExpiryTicker() {
    _expiryTicker?.cancel();
    _expiryTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      chekTimeForDemo();
      chekTimeForSubscription();
    });
  }

  void _applyDebugForcePremium() {
    if (!DebugFlags.unlockPremium) return;
    state = state.copyWith(
      isPremium: true,
      premiumDuration: const Duration(days: 365),
    );
    log('DEBUG: forcePremium — контент разблокирован');
  }


  Future<void> _syncSubscriptionWithServer() async {
    final userId = ref.read(uidUserFirebase);
    if (userId == null) return;
    try {
      final sync = await _api.syncSubscription(
        userId: userId,
        pendingPaymentIds: PendingPaymentStore.readIds(),
      );
      if (sync == null) return;


      if (sync.errorCode == 'USER_NOT_FOUND') {
        log('syncSubscription: USER_NOT_FOUND (user not ready yet)');
        return;
      }
      _serverRefundAmount = sync.refundAmount;
      await _applySyncedUser(
        userId: userId,
        subscription: sync.subscription,
      );
      if (sync.expiredAndCleared ||
          (sync.subscription == null && !sync.active)) {
        state = state.copyWith(
          premiumDuration: null,
          isPremium: false,
        );
      } else if (sync.active && sync.remainingMs > 0) {
        state = state.copyWith(
          premiumDuration: Duration(milliseconds: sync.remainingMs),
          isPremium: true,
        );
      } else {

        state = state.copyWith(
          premiumDuration: null,
          isPremium: false,
        );
      }
    } catch (e) {
      log('syncSubscription skipped: $e');
    }
  }


  Future<void> _applySyncedUser({
    required String userId,
    required SubscriptionUserModel? subscription,
  }) async {
    UserModel? user;
    try {
      user = await AuthRepo.userExist('Users', userId);
    } catch (e) {
      log('reload user after sync failed: $e');
    }
    user ??= ref.read(userDataProvider);
    if (user != null) {
      user = user.copyWith(subscription: subscription);
      ref.read(userDataProvider.notifier).update((_) => user);
    }
  }

  Future<void> _chekIsAdmin() async {
    try {
      final admins = await _catalog.fetchAdminEmails();
      final email = ref.read(userDataProvider)?.email ??
          FirebaseAuth.instance.currentUser?.email;
      state = state.copyWith(
        isAdmin: const AdminEmailMatcher().contains(
          adminEmails: admins,
          userEmail: email,
        ),
      );
    } catch (e) {
      log('checkIsAdmin skipped: $e');
    }
  }

  Future<void> initItems() async {
    List<PremiumItem> raw = const [];
    try {
      raw = await _catalog.fetchPremiumItems();
    } catch (e) {
      log('initPremiumItems firestore skipped: $e');
    }
    if (raw.isEmpty) {
      try {
        raw = await _api.fetchPremiumItems();
      } catch (e) {
        log('initPremiumItems api skipped: $e');
      }
    }
    if (raw.isEmpty) {
      raw = PremiumItem.fallbackCatalog();
      log('initPremiumItems using fallback catalog (${raw.length})');
    }
    state = state.copyWith(
      premiumItems: PremiumPlanPricing.sortedByDuration(raw),
    );
  }

  Future<void> chekIsPremium() async {
    UserModel? user = ref.read(userDataProvider);
    if (user == null) return;

    chekTimeForDemo();
    if (user.subscription != null) {
      chekTimeForSubscription();
      chekPremiumComplitedDays();
      return;
    }



    final kept = _status.resolvePremiumRemaining(
      localRemaining: null,
      alreadyConfirmed: state.premiumDuration,
      hasLocalSubscription: false,
    );
    if (kept != null) {
      log('chekIsPremium: keep server-confirmed premium');
      state = state.copyWith(premiumDuration: kept, isPremium: true);
      return;
    }

    state = state.copyWith(
      premiumDuration: null,
      complitedPremiumDays: null,
      isPremium: false,
    );
  }

  bool isActive() {
    if (DebugFlags.unlockPremium) return true;
    return _status.isContentUnlocked(
      premiumDuration: state.premiumDuration,
      demoDuration: state.demoDuration,
      isAdmin: state.isAdmin,
    );
  }

  void chekPremiumComplitedDays() {
    UserModel? user = ref.read(userDataProvider);
    final days = _status.completedPremiumDays(user?.subscription);
    if (days != null) {
      state = state.copyWith(complitedPremiumDays: days);
    }
    if (user?.subscription != null) {
      log('С момента покупки подписки прошло: ${days ?? 0} дней');
    }
  }

  void chekTimeForSubscription() {
    UserModel? user = ref.read(userDataProvider);
    final remaining = _status.resolvePremiumRemaining(
      localRemaining: _status.premiumRemaining(user?.subscription),
      alreadyConfirmed: state.premiumDuration,
      hasLocalSubscription: user?.subscription != null,
    );
    if (remaining != null) {
      state = state.copyWith(premiumDuration: remaining, isPremium: true);
      log(
        'Осталось времени до конца подписки: '
        '${remaining.inDays}д ${remaining.inHours % 24}ч '
        '${remaining.inMinutes % 60}м ${remaining.inSeconds % 60}с',
      );
    } else {
      state = state.copyWith(premiumDuration: null, isPremium: false);
      if (user?.subscription != null && user!.subscription!.dateEnd > 0) {
        final end =
            DateTime.fromMillisecondsSinceEpoch(user.subscription!.dateEnd);
        final rem = end.difference(DateTime.now());
        log(
          'Осталось времени до конца подписки: '
          '${rem.inDays}д ${rem.inHours % 24}ч '
          '${rem.inMinutes % 60}м ${rem.inSeconds % 60}с',
        );
      }
    }
  }

  void chekTimeForDemo() {
    UserModel? user = ref.read(userDataProvider);
    if (user == null) return;
    final remaining = _status.demoRemaining(user);
    if (remaining != null) {
      state = state.copyWith(demoDuration: remaining);
      log(
        'Осталось времени Demo: '
        '${remaining.inDays}д ${remaining.inHours % 24}ч '
        '${remaining.inMinutes % 60}м',
      );
    } else {
      state = state.copyWith(demoDuration: null);
      final timeCreated = DateTime.fromMillisecondsSinceEpoch(
        user.createDate?.millisecondsSinceEpoch ??
            DateTime.now().millisecondsSinceEpoch,
      );
      final rem =
          timeCreated.add(const Duration(days: 3)).difference(DateTime.now());
      log(
        'Demo истекло (createDate=$timeCreated, остаток ${rem.inHours} ч)',
      );
    }
  }

  int chekDurationSubscription() {
    return _status.subscriptionDurationDays(
      ref.read(userDataProvider)?.subscription,
    );
  }

  int calculateRemainingAmountForCancel() {
    final user = ref.read(userDataProvider);
    return _status.refundAmount(
      serverRefundAmount: _serverRefundAmount,
      premiumDuration: state.premiumDuration,
      totalDurationDays: chekDurationSubscription(),
      totalAmount: user?.subscription?.amount ?? 0,
    );
  }

  @override
  void dispose() {
    _expiryTicker?.cancel();
    super.dispose();
  }
}

class PremiumState {
  final List<PremiumItem> premiumItems;
  final Duration? demoDuration;
  final Duration? premiumDuration;
  final int? complitedPremiumDays;
  final bool isPremium;
  final bool isAdmin;
  final bool isLoading;
  PremiumState({
    required this.isAdmin,
    required this.complitedPremiumDays,
    required this.premiumItems,
    required this.demoDuration,
    required this.premiumDuration,
    required this.isPremium,
    this.isLoading = false,
  });


  static const Object _unset = Object();

  PremiumState copyWith({
    bool? isAdmin,
    Object? complitedPremiumDays = _unset,
    List<PremiumItem>? premiumItems,
    Object? demoDuration = _unset,
    Object? premiumDuration = _unset,
    bool? isPremium,
    bool? isLoading,
  }) {
    return PremiumState(
      isAdmin: isAdmin ?? this.isAdmin,
      complitedPremiumDays: identical(complitedPremiumDays, _unset)
          ? this.complitedPremiumDays
          : complitedPremiumDays as int?,
      premiumItems: premiumItems ?? this.premiumItems,
      demoDuration: identical(demoDuration, _unset)
          ? this.demoDuration
          : demoDuration as Duration?,
      premiumDuration: identical(premiumDuration, _unset)
          ? this.premiumDuration
          : premiumDuration as Duration?,
      isPremium: isPremium ?? this.isPremium,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  @override
  String toString(){
    return "isAdmin: $isAdmin\nisLoading: $isLoading\ncomplitedPremiumDays:$complitedPremiumDays\npremiumItems:$premiumItems\ndemoDuration:$demoDuration\npremiumDuration:$premiumDuration\nisPremium:$isPremium";
  }
}
