// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';

final premiumProvider = StateNotifierProvider<PremiumNotifier, PremiumState>(
  (ref) => PremiumNotifier(ref: ref),
);

class PremiumNotifier extends StateNotifier<PremiumState> {
  Ref ref;
  PremiumNotifier({required this.ref})
    : super(
        PremiumState(
          isAdmin: false,
          premiumItems: [],
          demoDuration: null,
          premiumDuration: null,
          complitedPremiumDays: null,
          isPremium: false,
        ),
      );
  Future<void> init() async {
    await _chekIsAdmin();
    chekIsPremium();
    await initItems();
    log("Status premium:\n$state");
  }

  Future<void> _chekIsAdmin()async{
   await FirebaseFirestore.instance.collection('Admins').doc("list_admins").get().then((value){
     List<String> data= List<String>.from((value.data() as Map<String,dynamic>)["admins"]??[]);
     state = state.copyWith(isAdmin: data.contains(ref.read(userDataProvider)?.email));
    });
  }

  Future<void> initItems() async {
    state = state.copyWith(
      premiumItems:
          (await FirebaseFirestore.instance.collection("Subscriptions").get())
              .docs
              .map((e) => PremiumItem.fromMap(e.data()))
              .toList(),
    );
  }

  Future<void> chekIsPremium() async {
    UserModel? user = ref.read(userDataProvider);
    if (user != null) {
      chekTimeForDemo();
      if (user.subscription != null) {
        chekTimeForSubscription();
        chekPremiumComplitedDays();
      } else {
        state = state.copyWith(
          demoDuration: null,
          premiumDuration: null,
          complitedPremiumDays: null,
          isPremium: false,
        );
      }
    }
  }

  bool isActive() {
    return state.premiumDuration != null || state.demoDuration != null || state.isAdmin;
  }

  void chekPremiumComplitedDays() {
    UserModel? user = ref.read(userDataProvider);
    if (user?.subscription != null) {
      DateTime? timeStartSubscription =
          user?.subscription?.dateStart == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(
                user!.subscription!.dateStart,
              );

      if (timeStartSubscription != null) {
        DateTime currentDate = DateTime.now();
        int daysPassed = currentDate.difference(timeStartSubscription).inDays;
        if (daysPassed > 0) {
          state = state.copyWith(complitedPremiumDays: daysPassed);
        }
        log('С момента покупки подписки прошло: $daysPassed дней');
      }
    }
  }

  void chekTimeForSubscription() {
    UserModel? user = ref.read(userDataProvider);
    if (user?.subscription != null) {
      DateTime? timeEndSubscription =
          user?.subscription?.dateEnd == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(
                user!.subscription!.dateEnd,
              );

      DateTime currentDate = DateTime.now();
      if (timeEndSubscription != null) {
        Duration remaining = timeEndSubscription.difference(currentDate);
        if (remaining.inMinutes > 0) {
          state = state.copyWith(premiumDuration: remaining, isPremium: true);
        }
        log(
          'Осталось времени до конца подписки: ${remaining.inDays} дней, ${remaining.inHours % 24} часов',
        );
      }
    }
  }

  void chekTimeForDemo() {
    UserModel? user = ref.read(userDataProvider);
    if (user != null) {
      DateTime currentDate = DateTime.now();
      DateTime timeCreated = DateTime.fromMillisecondsSinceEpoch(
        user.createDate?.millisecondsSinceEpoch??DateTime.now().millisecondsSinceEpoch,
      );
      DateTime finishDemoDate = timeCreated.add(Duration(days: 3));
      Duration remaining = finishDemoDate.difference(currentDate);
      if (remaining.inMinutes > 0) {
        state = state.copyWith(demoDuration: remaining);
      }
      log('Осталось времени Demo: ${remaining.inHours} часов');
    }
  }

  int chekDurationSubscription() {
    UserModel? user = ref.read(userDataProvider);
    if (user?.subscription != null) {
      int? startMillis = user!.subscription!.dateStart;
      int? endMillis = user.subscription!.dateEnd;
      if (startMillis != null && endMillis != null) {
        DateTime start = DateTime.fromMillisecondsSinceEpoch(startMillis);
        DateTime end = DateTime.fromMillisecondsSinceEpoch(endMillis);
        DateTime startDate = DateTime(start.year, start.month, start.day);
        DateTime endDate = DateTime(end.year, end.month, end.day);
        int days = endDate.difference(startDate).inDays;
        return days > 0 ? days : 0;
      }
    }
    return 0;
  }

  int calculateRemainingAmountForCancel() {
    if (state.premiumDuration != null) {
      int remainDays = state.premiumDuration!.inDays;
      int totalDurationDays = chekDurationSubscription();
      int totalAmount = ref.read(userDataProvider)!.subscription!.amount;
      if (remainDays <= 0 || totalDurationDays <= 0) {
        return 0;
      }
      if (remainDays >= totalDurationDays) {
        return totalAmount;
      }
      double amountPerDay = totalAmount / totalDurationDays;
      int remainingAmount = (amountPerDay * remainDays).round();
      return remainingAmount;
    }
    return 0;
  }
}

class PremiumState {
  final List<PremiumItem> premiumItems;
  final Duration? demoDuration;
  final Duration? premiumDuration;
  final int? complitedPremiumDays;
  final bool isPremium;
  final bool isAdmin;
  PremiumState({
    required this.isAdmin,
    required this.complitedPremiumDays,
    required this.premiumItems,
    required this.demoDuration,
    required this.premiumDuration,
    required this.isPremium,
  });
  PremiumState copyWith({
    bool? isAdmin,
    int? complitedPremiumDays,
    List<PremiumItem>? premiumItems,
    Duration? demoDuration,
    Duration? premiumDuration,
    bool? isPremium,
  }) {
    return PremiumState(
      isAdmin: isAdmin??this.isAdmin,
      complitedPremiumDays: complitedPremiumDays ?? this.complitedPremiumDays,
      premiumItems: premiumItems ?? this.premiumItems,
      demoDuration: demoDuration ?? this.demoDuration,
      premiumDuration: premiumDuration ?? this.premiumDuration,
      isPremium: isPremium ?? this.isPremium,
    );
  }

  @override
  String toString(){
    return "isAdmin: $isAdmin\ncomplitedPremiumDays:$complitedPremiumDays\npremiumItems:$premiumItems\ndemoDuration:$demoDuration\npremiumDuration:$premiumDuration\nisPremium:$isPremium";
  }
}
