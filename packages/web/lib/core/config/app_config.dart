class AppConfig {
  static String get apiBaseUrl {
    final host = Uri.base.host.isEmpty ? '127.0.0.1' : Uri.base.host;
    return 'http://$host:8000';
  }

  static const int requestTimeout = 30000;
}

class ApiEndpoints {
  static const String _prefix = '/api/v1';

  // Auth
  static const String register = '$_prefix/auth/register';
  static const String login = '$_prefix/auth/login';
  static const String logout = '$_prefix/auth/logout';
  static const String logoutAll = '$_prefix/auth/logout-all';
  static const String refresh = '$_prefix/auth/refresh';
  static const String me = '$_prefix/auth/me';
  static const String forgotPassword = '$_prefix/auth/forgot-password';
  static const String resetPassword = '$_prefix/auth/reset-password';
  static const String verifyEmail = '$_prefix/auth/verify-email';
  static const String googleLogin = '$_prefix/auth/google';

  // Tags
  static const String tags = '$_prefix/tags';
  static const String tagsTrending = '$_prefix/tags/trending';
  static String tagArticles(String tagName) =>
      '$_prefix/tags/$tagName/articles';

  // Users
  static const String myProfile = '$_prefix/users/me';
  static const String userProfile = '$_prefix/users';
  static String followAuthor(String authorId) =>
      '$_prefix/articles/authors/$authorId/follow';

  // Articles
  static const String articles = '$_prefix/articles';
  static const String myArticles = '$_prefix/articles/my';
  static const String feed = '$_prefix/articles/feed';
  static const String notifications = '$_prefix/notifications/';
  static const String notificationUnreadCount =
      '$_prefix/notifications/unread-count';
  static const String notificationPreferences =
      '$_prefix/notifications/preferences';
  static String notification(String id) => '$_prefix/notifications/$id';
  static const String markAllNotificationsRead =
      '$_prefix/notifications/mark-all-read';

  // Reading List
  static const String readingList = '$_prefix/reading-list';
  static String readingListArticle(String articleId) =>
      '$_prefix/reading-list/$articleId';

  // Upload
  static const String upload = '$_prefix/upload';

  // AI
  static const String aiAssist = '$_prefix/ai/assist';
  static const String moderationQueue = '$_prefix/ai/moderation/queue';
  static const String moderationRuleset = '$_prefix/ai/moderation/ruleset';
  static String remoderateArticle(String id) =>
      '$_prefix/ai/moderation/remoderate/$id';
  static String reportArticle(String id) => '$_prefix/articles/$id/report';
  static const String moderationReports = '$_prefix/ai/moderation/reports';
  static String takeReportAction(String id) =>
      '$_prefix/ai/moderation/reports/$id/action';
  static const String moderationUsers = '$_prefix/ai/moderation/users';
  static String suspendUser(String id) =>
      '$_prefix/ai/moderation/users/$id/suspend';
  static String deleteUser(String id) => '$_prefix/ai/moderation/users/$id';
  static const String moderationAnalytics = '$_prefix/ai/moderation/analytics';
  static String exportAnalytics(int days) =>
      '$_prefix/ai/moderation/analytics/export?days=$days';
}

class StorageKeys {
  static const String accessToken = 'access_token';
  static const String refreshToken = 'refresh_token';
}

class TokenResponse {
  final String accessToken;
  final String refreshToken;
  final bool emailVerificationSent;
  final String? devVerificationToken;

  TokenResponse({
    required this.accessToken,
    required this.refreshToken,
    this.emailVerificationSent = false,
    this.devVerificationToken,
  });

  factory TokenResponse.fromJson(Map<String, dynamic> json) {
    return TokenResponse(
      accessToken: json['access_token'] ?? '',
      refreshToken: json['refresh_token'] ?? '',
      emailVerificationSent: json['email_verification_sent'] ?? false,
      devVerificationToken: json['dev_verification_token'] as String?,
    );
  }
}
