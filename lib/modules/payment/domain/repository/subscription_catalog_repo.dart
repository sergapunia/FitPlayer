import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';

/// Firestore-каталог тарифов и список админов.
class SubscriptionCatalogRepo {
  final FirebaseFirestore _firestore;

  SubscriptionCatalogRepo({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<List<String>> fetchAdminEmails() async {
    final value =
        await _firestore.collection('Admins').doc('list_admins').get();
    final data = value.data();
    if (data == null) return const [];
    return List<String>.from(data['admins'] ?? []);
  }

  Future<List<PremiumItem>> fetchPremiumItems() async {
    final snap = await _firestore.collection('Subscriptions').get();
    return snap.docs
        .map(
          (e) => PremiumItem.tryFromMap(
            Map<String, dynamic>.from(e.data()),
            documentId: e.id,
          ),
        )
        .whereType<PremiumItem>()
        .toList();
  }
}
