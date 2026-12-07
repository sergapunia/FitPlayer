import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/modules/remote_config/domain/models/remote_config_model.dart';

class RemoteConfigRepo {
  RemoteConfigRepo({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const String collectionName = 'config';
  static const String documentId = 'remote_config';
  static const String cacheKey = 'remote_config_cache_v1';

  DocumentReference<Map<String, dynamic>> get _doc =>
      _firestore.collection(collectionName).doc(documentId);

  Future<RemoteConfigModel> fetch({bool persistCache = true}) async {
    try {
      final snap = await _doc.get();
      if (!snap.exists) {
        log('remote_config missing, using cache/defaults');
        return _loadCachedOrDefaults();
      }
      final config = RemoteConfigModel.fromMap(snap.data());
      if (persistCache) {
        await _saveCache(config);
      }
      log('remote_config loaded: $config');
      return config;
    } catch (e) {
      log('remote_config fetch failed: $e');
      return _loadCachedOrDefaults();
    }
  }

  RemoteConfigModel _loadCachedOrDefaults() {
    final cached = SharedService.getDataMap(cacheKey);
    if (cached != null) {
      final config = RemoteConfigModel.fromMap(cached);
      log('remote_config from device cache: $config');
      return config;
    }
    log('remote_config using built-in defaults');
    return RemoteConfigModel.defaults;
  }

  Future<void> _saveCache(RemoteConfigModel config) async {
    try {
      await SharedService.setDataMap(cacheKey, config.toMap());
    } catch (e) {
      log('remote_config cache save failed: $e');
    }
  }

  Future<void> ensureDocument(RemoteConfigModel config) async {
    await _doc.set(config.toMap(), SetOptions(merge: true));
  }
}
