import 'package:fitplayer_flutter/core/domain/services/home_tab_tap_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const policy = HomeTabTapPolicy();

  test('с другой вкладки домик только возвращает на дом', () {
    expect(
      policy.resolve(alreadyOnHome: false, insideFolder: true),
      HomeTabTapAction.switchToHome,
    );
  });

  test('повторный домик в папке ведёт в корень', () {
    expect(
      policy.resolve(alreadyOnHome: true, insideFolder: true),
      HomeTabTapAction.goToRoot,
    );
  });

  test('домик в корне ничего не делает', () {
    expect(
      policy.resolve(alreadyOnHome: true, insideFolder: false),
      HomeTabTapAction.none,
    );
  });
}
