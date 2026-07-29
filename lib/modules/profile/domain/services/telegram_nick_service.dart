import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/auth/domain/repository/auth_repo.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/local_datasource/riverpod/local_data_state.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/repository/public_playlist_repo.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/playlists_stat.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/public_playlists_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Сохраняет ник Telegram в Firestore + локальный userData
/// и синхронизирует имя автора в публичных плейлистах.
class TelegramNickService {
  /// [container] безопасен после async-gap (в отличие от WidgetRef).
  static Future<bool> save(ProviderContainer container, String raw) async {
    final uid = container.read(uidUserFirebase);
    final user = container.read(userDataProvider);
    if (uid == null || user == null) return false;

    final nick = UserModel.normalizeTelegramNick(raw);
    try {
      await AuthRepo.updateTelegramNick(uid, nick);
      final updated = user.copyWith(telegramNick: nick.isEmpty ? null : nick);
      container.read(userDataProvider.notifier).state = updated;
      await container.read(localDataProvider.notifier).setUserData(updated);

      if (nick.isNotEmpty) {
        await PublicPlaylistRepo().updateOwnerNameForUser(
          ownerId: uid,
          ownerName: nick,
        );
        container
            .read(publicPlaylistsProvider.notifier)
            .applyOwnerName(uid, nick);
        await container
            .read(playlistProvider.notifier)
            .applyOwnerDisplayName(nick);
      }
      return true;
    } catch (e, st) {
      log('update telegramNick error: $e', error: e, stackTrace: st);
      return false;
    }
  }
}
