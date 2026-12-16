enum HomeTabTapAction { switchToHome, goToRoot, none }

class HomeTabTapPolicy {
  const HomeTabTapPolicy();

  HomeTabTapAction resolve({
    required bool alreadyOnHome,
    required bool insideFolder,
  }) {
    if (!alreadyOnHome) return HomeTabTapAction.switchToHome;
    if (insideFolder) return HomeTabTapAction.goToRoot;
    return HomeTabTapAction.none;
  }
}
