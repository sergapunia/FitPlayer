import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fitplayer_flutter/core/domain/services/connectivity_service.dart';
import 'package:fitplayer_flutter/core/domain/services/location_service.dart';
import 'package:fitplayer_flutter/core/riverpod/connectivity_provider.dart';
import 'package:fitplayer_flutter/core/domain/services/orientation_service.dart';
import 'package:fitplayer_flutter/core/domain/services/session_log_service.dart';
import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_theme.dart';
import 'package:fitplayer_flutter/firebase_options.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/services/payment_result_dialog.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/payment_tinkof_state.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:fitplayer_flutter/modules/remote_config/domain/repository/remote_config_repo.dart';
import 'package:fitplayer_flutter/modules/remote_config/domain/services/feature_access_resolver.dart';
import 'package:fitplayer_flutter/modules/remote_config/domain/services/remote_config_applier.dart';
import 'package:fitplayer_flutter/modules/support/domain/services/critical_log_reporter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:media_kit/media_kit.dart';
import 'package:permission_handler/permission_handler.dart';

String baseFolderYandex = "LM2";

Future<void> _bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    MediaKit.ensureInitialized();
  } catch (e, st) {
    debugPrint('MediaKit.ensureInitialized failed: $e\n$st');
  }
  await SessionLogService.instance.init();
  SessionLogService.instance.onCriticalError = (reason) {
    CriticalLogReporter.instance.schedule(reason: reason);
  };
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.example.fitplayer_flutter.audio',
      androidNotificationChannelName: 'Воспроизведение',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    );
  } on MissingPluginException catch (e) {
    // Hot restart не подхватывает новые native-плагины — нужен полный rebuild.
    debugPrint(
      'JustAudioBackground.init skipped ($e). '
      'Остановите приложение и сделайте полный flutter run.',
    );
  }
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  appLog('App starting', name: 'main');
  isConnectInterner = await ConnectivityService.isConnectedToInternet();
  await SharedService.init();
  final isRu = await LocationService.isRu();
  final remoteConfig = await RemoteConfigRepo().fetch();
  final root = const RemoteConfigApplier().apply(
    config: remoteConfig,
    isRu: isRu,
  );
  // Полный UI (премиум/оплата/загрузки) — тем же правилом, что и корень контента.
  final fullAccess = const FeatureAccessResolver().isFullAccess(
    isExamination: remoteConfig.isExamination,
    isRu: isRu,
  );
  appLog(
    'Content root: $root (isRu=$isRu, fullAccess=$fullAccess, config=$remoteConfig)',
    name: 'main',
  );
  await SharedService.pref.setBool('isRu', isRu);
  await SharedService.pref.setBool(
    'isExamination',
    remoteConfig.isExamination,
  );
  await SharedService.pref.setBool('isDow', fullAccess);
  await SharedService.init();
  // Приложение всегда вертикально; landscape только на fullscreen-видео.
  await OrientationService.lockPortrait();
  // Android 13+: разрешение на медиа-уведомление в шторке.
  try {
    await Permission.notification.request();
  } catch (_) {}
  runApp(ProviderScope(child: FitPlayerApp()));
}

void main() {
  runZonedGuarded(
    () {
      // Перехват print() в зоне
      runZoned(
        () {
          unawaited(_bootstrap());
        },
        zoneSpecification: ZoneSpecification(
          print: (self, parent, zone, line) {
            SessionLogService.instance.write(
              line,
              name: 'print',
              level: 'debug',
              mirrorToDeveloper: false,
            );
            parent.print(zone, line);
          },
        ),
      );
    },
    (error, stack) {
      SessionLogService.instance.write(
        'Uncaught zone error: $error',
        name: 'zone',
        level: 'error',
        error: error,
        stackTrace: stack,
      );
    },
  );
}

class FitPlayerApp extends ConsumerStatefulWidget {
  const FitPlayerApp({super.key});

  @override
  ConsumerState<FitPlayerApp> createState() => _FitPlayerAppState();
}

class _FitPlayerAppState extends ConsumerState<FitPlayerApp>
    with WidgetsBindingObserver {
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any(
        (result) =>
            result == ConnectivityResult.mobile ||
            result == ConnectivityResult.wifi ||
            result == ConnectivityResult.other,
      );
      isConnectInterner = online;
      if (!mounted) return;
      ref.read(isOnlineProvider.notifier).update((_) => online);
    });
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_onAppResumed());
    }
  }

  Future<void> _onAppResumed() async {
    // T-Pay: после банка дожимаем confirm, затем обычный sync премиума.
    final confirmed = await ref
        .read(paymentTinkofProvider.notifier)
        .resumePendingPaymentIfNeeded();
    await ref.read(premiumProvider.notifier).init();
    if (!mounted) return;
    final pendingDialog = ref
        .read(paymentTinkofProvider.notifier)
        .takeResultDialogPending();
    if (!confirmed && !pendingDialog) return;
    await PaymentResultDialog.show();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      builder: (context, child) => appThemeBinder(child: child),
      routerConfig: router,
    );
  }
}
