import 'package:get/get.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/response_envelope.dart';
import '../../home/models/article_model.dart';

class ProfileController extends GetxController {
  ProfileController({required this.isOwnProfile, this.usernameParam});

  final bool isOwnProfile;
  final String? usernameParam;
  final _apiClient = ApiClient();

  final isFollowing = false.obs;
  final isLoading = false.obs;
  final articles = <ArticleModel>[].obs;
  final savedArticles = <ArticleModel>[].obs;

  final userId = ''.obs;
  final displayName = ''.obs;
  final username = ''.obs;
  final bio = ''.obs;
  final photoUrl = RxnString();
  final followerTotal = 0.obs;
  final followingTotal = 0.obs;

  String get initials {
    final source =
        (displayName.value.isNotEmpty ? displayName.value : username.value)
            .trim();
    return source.isEmpty ? '?' : source.substring(0, 1).toUpperCase();
  }

  int get articleCount => articles.length;
  String get followerCount => followerTotal.value.toString();
  String get followingCount => followingTotal.value.toString();

  @override
  void onInit() {
    super.onInit();
    refreshProfile();
  }

  Future<void> refreshProfile() async {
    isLoading.value = true;
    try {
      if (isOwnProfile) {
        await _loadMe();
        await _loadMyArticles();
      } else {
        await _loadPublicProfile();
        await _loadPublicArticles();
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _loadMe() async {
    final response = await _apiClient.get(ApiEndpoints.myProfile);
    final envelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
      response.data,
      (json) => json is Map<String, dynamic> ? json : <String, dynamic>{},
    );
    if (envelope.success && envelope.data != null) {
      _applyUser(envelope.data!);
    }
  }

  Future<void> _loadPublicProfile() async {
    final profileUsername = usernameParam;
    if (profileUsername == null || profileUsername.isEmpty) return;

    final response = await _apiClient.get(
      '${ApiEndpoints.userProfile}/$profileUsername',
    );
    final envelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
      response.data,
      (json) => json is Map<String, dynamic> ? json : <String, dynamic>{},
    );
    if (envelope.success && envelope.data != null) {
      _applyUser(envelope.data!);
    }
  }

  Future<void> _loadMyArticles() async {
    final response = await _apiClient.get(ApiEndpoints.myArticles);
    _applyArticles(response.data);
  }

  Future<void> _loadPublicArticles() async {
    final profileUsername = username.value.isNotEmpty
        ? username.value
        : usernameParam;
    if (profileUsername == null || profileUsername.isEmpty) return;

    final response = await _apiClient.get(
      '${ApiEndpoints.userProfile}/$profileUsername/articles',
    );
    _applyArticles(response.data);
  }

  void _applyUser(Map<String, dynamic> user) {
    userId.value = user['id'] ?? '';
    username.value = user['username'] ?? '';
    displayName.value = user['display_name'] ?? username.value;
    bio.value = user['bio'] ?? '';
    photoUrl.value = user['photo_url'];
    followerTotal.value = user['follower_count'] ?? 0;
    followingTotal.value = user['following_count'] ?? 0;
    isFollowing.value = user['is_following'] ?? false;
  }

  void _applyArticles(dynamic data) {
    final envelope = ResponseEnvelope<List<ArticleModel>>.fromJson(data, (
      json,
    ) {
      if (json is List) {
        return json
            .whereType<Map<String, dynamic>>()
            .map(ArticleModel.fromJson)
            .toList();
      }
      return <ArticleModel>[];
    });

    if (envelope.success && envelope.data != null) {
      articles.assignAll(envelope.data!);
      savedArticles.assignAll(envelope.data!.where((a) => a.isBookmarked));
    }
  }

  Future<void> toggleFollow() async {
    if (isOwnProfile || userId.value.isEmpty) return;

    final previousFollowing = isFollowing.value;
    final previousFollowers = followerTotal.value;
    isFollowing.value = !previousFollowing;
    followerTotal.value = (previousFollowers + (isFollowing.value ? 1 : -1))
        .clamp(0, 1 << 31)
        .toInt();

    try {
      final response = await _apiClient.post(
        ApiEndpoints.followAuthor(userId.value),
      );
      final envelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
        response.data,
        (json) => json is Map<String, dynamic> ? json : <String, dynamic>{},
      );
      if (envelope.success && envelope.data != null) {
        isFollowing.value = envelope.data!['is_following'] ?? isFollowing.value;
        followerTotal.value =
            envelope.data!['follower_count'] ?? followerTotal.value;
      }
    } catch (_) {
      isFollowing.value = previousFollowing;
      followerTotal.value = previousFollowers;
    }
  }
}
