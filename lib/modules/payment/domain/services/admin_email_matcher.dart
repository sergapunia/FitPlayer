
class AdminEmailMatcher {
  const AdminEmailMatcher();

  bool contains({
    required Iterable<String> adminEmails,
    required String? userEmail,
  }) {
    final needle = _normalize(userEmail);
    if (needle.isEmpty) return false;
    return adminEmails.any((email) => _normalize(email) == needle);
  }

  String _normalize(String? email) => (email ?? '').trim().toLowerCase();
}
