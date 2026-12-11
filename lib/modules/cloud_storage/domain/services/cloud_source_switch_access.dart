/// Переключатель Яндекс / Mail / Авто: локальный debug или админ приложения.
class CloudSourceSwitchAccess {
  const CloudSourceSwitchAccess();

  bool canSelect({
    required bool isDebug,
    required bool isAdmin,
  }) {
    return isDebug || isAdmin;
  }
}
