import 'package:fitplayer_flutter/modules/remote_config/domain/models/remote_config_model.dart';

class ActiveRemoteConfig {
  ActiveRemoteConfig._();

  static RemoteConfigModel current = RemoteConfigModel.defaults;

  static void apply(RemoteConfigModel config) {
    current = config;
  }
}
