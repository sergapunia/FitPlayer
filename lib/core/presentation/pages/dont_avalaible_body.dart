import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DontAvalaibleBody extends ConsumerStatefulWidget {
  const DontAvalaibleBody({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _DontAvalaibleBodyState();
}

class _DontAvalaibleBodyState extends ConsumerState<DontAvalaibleBody> {
  @override
  Widget build(BuildContext context) {
    return const AppEmptyState(
      icon: Icons.lock_outline_rounded,
      message:
          'Этот функционал пока недоступен.\n'
          'Попробуйте отключить VPN и перезапустить приложение, '
          'или обновить приложение.',
    );
  }
}
