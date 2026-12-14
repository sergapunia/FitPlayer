import 'package:fitplayer_flutter/core/ui_kit/app_theme.dart';
import 'package:fitplayer_flutter/core/ui_kit/widgets/app_snack.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('снек показывается сверху экрана', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return TextButton(
                onPressed: () => AppSnack.show(context, 'Кэш сброшен'),
                child: const Text('show'),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('show'));
    await tester.pump();

    final snack = tester.getTopLeft(find.text('Кэш сброшен'));
    final screenHeight = tester.getSize(find.byType(MaterialApp)).height;
    expect(snack.dy, lessThan(screenHeight / 3));

    await tester.pump(AppSnack.duration);
    expect(find.text('Кэш сброшен'), findsNothing);
  });
}
