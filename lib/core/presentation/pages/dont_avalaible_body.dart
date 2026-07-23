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
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            "Этот функционал пока недоступен.",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          Text(
            "попробуйте отключить впн и перезапустить приложение. или обновить приложение",
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade400),
          ),
        ],
      ),
    );
  }
}
