

import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:flutter_riverpod/legacy.dart';

final userInfoProvider = StateProvider<User?>((ref)=> null);

final userDataProvider = StateProvider<UserModel?>((ref)=>null);
