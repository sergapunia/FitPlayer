import 'package:fitplayer_flutter/core/domain/services/connectivity_service.dart';
import 'package:fitplayer_flutter/core/domain/services/location_service.dart';
import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/firebase_options.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

bool isConnectInterner = false;
bool isAppTest = false;
String baseFolderYandex = "LM";
late BuildContext globalContext;
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  isConnectInterner = await ConnectivityService.isConnectedToInternet();
  await SharedService.init();
  bool isRu = await LocationService.isRu();
  if (!isRu) {
    baseFolderYandex = "LM2";
  }
  await SharedService.pref.setBool("isRu", isRu);
  await SharedService.pref.setBool("isDow", isRu);
  await SharedService.init();
  runApp(ProviderScope(child: FitPlayerApp()));
}

class FitPlayerApp extends StatelessWidget {
  const FitPlayerApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      routerConfig: router,
    );
  }
}
