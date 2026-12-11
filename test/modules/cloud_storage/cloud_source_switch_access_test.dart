import 'package:fitplayer_flutter/modules/cloud_storage/domain/services/cloud_source_switch_access.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/admin_email_matcher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const access = CloudSourceSwitchAccess();
  const matcher = AdminEmailMatcher();

  test('переключатель облака доступен в debug', () {
    expect(access.canSelect(isDebug: true, isAdmin: false), isTrue);
  });

  test('переключатель облака доступен админу в release', () {
    expect(access.canSelect(isDebug: false, isAdmin: true), isTrue);
  });

  test('обычный пользователь в release не видит переключатель', () {
    expect(access.canSelect(isDebug: false, isAdmin: false), isFalse);
  });

  test('почта админа сравнивается без учёта регистра и пробелов', () {
    expect(
      matcher.contains(
        adminEmails: [' Admin@Mail.ru '],
        userEmail: 'admin@mail.ru',
      ),
      isTrue,
    );
    expect(
      matcher.contains(
        adminEmails: ['admin@mail.ru'],
        userEmail: 'user@mail.ru',
      ),
      isFalse,
    );
  });
}
