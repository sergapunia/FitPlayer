import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PremiumItem.fromMap', () {
    test('parses canonical Firestore ints', () {
      final item = PremiumItem.fromMap({
        'id': 'NsycKuSZi0R1AkofknST',
        'name': '1 Месяц',
        'amount': 30000,
        'durationDays': 30,
      });
      expect(item.id, 'NsycKuSZi0R1AkofknST');
      expect(item.amount, 30000);
      expect(item.durationDays, 30);
    });

    test('parses doubles, strings and list-wrapped numbers', () {
      final item = PremiumItem.fromMap({
        'id': 123,
        'name': '3 Месяца',
        'amount': 79900.0,
        'durationDays': ['90'],
      }, documentId: 'RpHtgkeECgUdDz3nvx7q');
      expect(item.id, '123');
      expect(item.amount, 79900);
      expect(item.durationDays, 90);
    });

    test('uses document id when id field is missing', () {
      final item = PremiumItem.fromMap({
        'name': '1 Год',
        'amount': '299900',
        'durationDays': 365.0,
      }, documentId: 'HrcmldkLFY0MckNfaLUp');
      expect(item.id, 'HrcmldkLFY0MckNfaLUp');
      expect(item.amount, 299900);
    });
  });

  group('PremiumItem.tryFromMap / parseList', () {
    test('skips a broken document instead of failing the catalog', () {
      final items = PremiumItem.parseList([
        {
          'id': 'good',
          'name': '1 Месяц',
          'amount': 30000,
          'durationDays': 30,
        },
        {
          'name': 'broken',
          'amount': 'not-a-number',
          'durationDays': 0,
        },
        {
          'id': 'year',
          'name': '1 Год',
          'amount': [299900],
          'durationDays': '365',
        },
      ]);
      expect(items, [
        PremiumItem(
          id: 'good',
          name: '1 Месяц',
          amount: 30000,
          durationDays: 30,
        ),
        PremiumItem(
          id: 'year',
          name: '1 Год',
          amount: 299900,
          durationDays: 365,
        ),
      ]);
    });

    test('parsePlansResponse reads API payload', () {
      final items = PremiumItem.parsePlansResponse({
        'items': [
          {
            'id': 'NsycKuSZi0R1AkofknST',
            'name': '1 Месяц',
            'amount': 30000,
            'durationDays': 30,
          },
        ],
      });
      expect(items, hasLength(1));
      expect(items.first.amount, 30000);
    });

    test('fallback catalog has three payable plans', () {
      final items = PremiumItem.fallbackCatalog();
      expect(items, hasLength(3));
      expect(items.every((e) => e.id.isNotEmpty && e.amount > 0), isTrue);
    });
  });
}
