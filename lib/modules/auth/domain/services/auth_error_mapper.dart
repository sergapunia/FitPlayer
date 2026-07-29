/// Маппинг кодов ошибок Firebase Auth → тексты для UI.
class AuthErrorMapper {
  const AuthErrorMapper();

  String map(String error) {
    switch (error) {
      case 'email-already-in-use':
        return 'E-mail уже зарегестрирован';
      case 'invalid-credential':
        return 'Неверный логин пароль';
      case 'wrong-password':
        return 'Неверный пароль';
      case 'weak-password':
        return 'Слабый пароль';
      case 'missing-email':
        return 'Введите e-mail';
      case 'user-not-found':
        return 'Пользователь не найден';
      case 'invalid-email':
        return 'Неверный формат e-mail';
      default:
        return error;
    }
  }
}
