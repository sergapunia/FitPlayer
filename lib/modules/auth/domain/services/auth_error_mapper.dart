/// Маппинг кодов ошибок Firebase Auth → тексты для UI.
class AuthErrorMapper {
  const AuthErrorMapper();

  String map(String error) {
    switch (error) {
      case 'ok':
        return 'ok';
      case 'email-already-in-use':
        return 'Эта почта уже зарегистрирована';
      case 'invalid-credential':
        return 'Неверный логин или пароль';
      case 'wrong-password':
        return 'Неверный пароль';
      case 'weak-password':
        return 'Слишком слабый пароль (минимум 6 символов)';
      case 'missing-email':
        return 'Введите e-mail';
      case 'user-not-found':
        return 'Пользователь с такой почтой не найден';
      case 'invalid-email':
        return 'Неверный формат e-mail';
      case 'too-many-requests':
        return 'Слишком много попыток. Попробуйте позже';
      case 'network-request-failed':
        return 'Нет соединения с интернетом';
      case 'email-not-verified':
        return 'Подтвердите почту — мы отправили письмо со ссылкой';
      case 'verify-email-sent':
        return 'Письмо для подтверждения отправлено на почту';
      case 'reset-email-sent':
        return 'Письмо для сброса пароля отправлено';
      case 'firestore-user-create-failed':
        return 'Не удалось создать профиль. Проверьте интернет и попробуйте снова';
      default:
        return error;
    }
  }
}
