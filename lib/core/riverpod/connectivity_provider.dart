import 'package:flutter_riverpod/legacy.dart';

bool isConnectInterner = false;

final isOnlineProvider = StateProvider<bool>((ref) => isConnectInterner);
