
class CloudSourceSwitchAccess {
  const CloudSourceSwitchAccess();

  bool canSelect({
    required bool isDebug,
    required bool isAdmin,
  }) {
    return isDebug || isAdmin;
  }
}
