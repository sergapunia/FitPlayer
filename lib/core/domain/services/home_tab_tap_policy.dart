enum HomeTabTapAction { switchToHome, goToRoot, none }

/// Домик: с другой вкладки возвращает в текущую папку,
/// повторное нажатие на Доме поднимает в корень.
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
