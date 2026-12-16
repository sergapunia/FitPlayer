import 'package:dio/dio.dart';
import 'package:fitplayer_flutter/core/network/app_dio_factory.dart';
import 'package:fitplayer_flutter/core/network/firebase_token_provider.dart';
import 'package:fitplayer_flutter/core/network/token_provider.dart';
import 'package:fitplayer_flutter/modules/payment/domain/repository/payment_api_repo.dart';
import 'package:fitplayer_flutter/modules/payment/domain/use_case/confirm_payment_use_case.dart';
import 'package:fitplayer_flutter/modules/support/domain/repository/support_api_repo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final tokenProvider = Provider<TokenProvider>(
  (ref) => FirebaseTokenProvider(),
);

final appDioFactoryProvider = Provider<AppDioFactory>(
  (ref) => AppDioFactory.setInstance(
    AppDioFactory(tokenProvider: ref.watch(tokenProvider)),
  ),
);

final backendDioProvider = Provider<Dio>(
  (ref) => ref.watch(appDioFactoryProvider).backend,
);

final publicDioProvider = Provider<Dio>(
  (ref) => ref.watch(appDioFactoryProvider).publicClient,
);

final paymentApiRepoProvider = Provider<PaymentApiRepo>(
  (ref) => PaymentApiRepo(dio: ref.watch(backendDioProvider)),
);

final confirmPaymentUseCaseProvider = Provider<ConfirmPaymentUseCase>(
  (ref) => ConfirmPaymentUseCase(api: ref.watch(paymentApiRepoProvider)),
);

final supportApiRepoProvider = Provider<SupportApiRepo>(
  (ref) => SupportApiRepo(dio: ref.watch(backendDioProvider)),
);
