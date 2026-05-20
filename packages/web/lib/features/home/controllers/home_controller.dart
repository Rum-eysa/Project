// ============================================================================
// HOME CONTROLLER
// ============================================================================
// Dosya: features/home/controllers/home_controller.dart
//
// US-010 Kişiselleştirilmiş Anasayfa Feed
// US-011 Etiket Keşfi
// US-013 Trend Makaleler
// ============================================================================

import 'package:get/get.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/response_envelope.dart';
import '../../articles/controllers/article_controller.dart';
import '../models/article_model.dart';

enum FeedTab { forYou, following, trending }

class HomeController extends GetxController {
  static HomeController get to => Get.find();

  final _apiClient = ApiClient();

  // ── State ─────────────────────────────────────────────────────────────────
  final currentTab = FeedTab.forYou.obs;
  final isLoading = false.obs;
  final isLoadingMore = false.obs;

  final forYouFeed = <ArticleModel>[].obs;
  final followingFeed = <ArticleModel>[].obs;
  final trendingFeed = <ArticleModel>[].obs;

  // Pagination state
  int _skipForYou = 0;
  int _skipFollowing = 0;
  int _skipTrending = 0;
  final _limit = 20;
  final hasMoreForYou = true.obs;
  final hasMoreFollowing = true.obs;
  final hasMoreTrending = true.obs;

  /// Trending etiketler — slug + name birlikte tutulur,
  /// UI'da name gösterilir, navigasyonda slug kullanılır.
  final trendingTags = <TagModel>[].obs;

  // Mock fallback tag listesi
  static const _fallbackTags = [
    {'id': 'f1', 'name': 'Flutter', 'slug': 'flutter'},
    {'id': 'f2', 'name': 'Dart', 'slug': 'dart'},
    {'id': 'f3', 'name': 'Yapay Zeka', 'slug': 'yapay-zeka'},
    {'id': 'f4', 'name': 'Backend', 'slug': 'backend'},
    {'id': 'f5', 'name': 'Clean Code', 'slug': 'clean-code'},
    {'id': 'f6', 'name': 'GetX', 'slug': 'getx'},
    {'id': 'f7', 'name': 'Supabase', 'slug': 'supabase'},
  ];

  // ── Lifecycle ─────────────────────────────────────────────────────────────
  @override
  void onInit() {
    super.onInit();
    fetchFeed(tab: FeedTab.forYou);
    fetchFeed(tab: FeedTab.following);
    fetchFeed(tab: FeedTab.trending);
    _fetchTrendingTags();
  }

  // ── Feed ──────────────────────────────────────────────────────────────────

  Future<void> fetchFeed({required FeedTab tab, bool append = false}) async {
    if (!append) isLoading.value = true;

    try {
      if (tab == FeedTab.trending) {
        await _fetchTrending(append: append);
      } else {
        await _fetchPersonalized(tab: tab, append: append);
      }
    } catch (e) {
      // Hata durumunda mock veri kullan
      if (!append) {
        switch (tab) {
          case FeedTab.forYou:
            forYouFeed.assignAll(ArticleModel.mockFeed());
            hasMoreForYou.value = false;
            break;
          case FeedTab.following:
            followingFeed.assignAll(ArticleModel.mockFeed().take(3).toList());
            hasMoreFollowing.value = false;
            break;
          case FeedTab.trending:
            trendingFeed.assignAll(ArticleModel.mockTrending());
            hasMoreTrending.value = false;
            break;
        }
      }
    }

    if (!append) isLoading.value = false;
  }

  Future<void> _fetchPersonalized({
    required FeedTab tab,
    bool append = false,
  }) async {
    final skip = tab == FeedTab.forYou ? _skipForYou : _skipFollowing;
    final response = await _apiClient.get(
      ApiEndpoints.feed,
      queryParameters: {'skip': skip, 'limit': _limit},
    );
    final envelope = ResponseEnvelope<List<ArticleModel>>.fromJson(
      response.data,
      (json) {
        if (json is List) {
          return json
              .map(
                (item) => ArticleModel.fromJson(item as Map<String, dynamic>),
              )
              .toList();
        }
        return <ArticleModel>[];
      },
    );

    if (envelope.success && envelope.data != null) {
      final articles = envelope.data!;
      if (tab == FeedTab.forYou) {
        if (append) {
          forYouFeed.addAll(articles);
        } else {
          forYouFeed.assignAll(articles);
        }
        _skipForYou += articles.length;
        hasMoreForYou.value = articles.length == _limit;
      } else {
        if (append) {
          followingFeed.addAll(articles);
        } else {
          followingFeed.assignAll(articles);
        }
        _skipFollowing += articles.length;
        hasMoreFollowing.value = articles.length == _limit;
      }
    }
  }

  Future<void> _fetchTrending({bool append = false}) async {
    final response = await _apiClient.get(
      ApiEndpoints.articles,
      queryParameters: {'skip': _skipTrending, 'limit': _limit},
    );
    final envelope = ResponseEnvelope<List<ArticleModel>>.fromJson(
      response.data,
      (json) {
        if (json is List) {
          return json
              .map(
                (item) => ArticleModel.fromJson(item as Map<String, dynamic>),
              )
              .toList();
        }
        return <ArticleModel>[];
      },
    );

    if (envelope.success && envelope.data != null) {
      final articles = envelope.data!;
      articles.sort((a, b) => b.clapCount.compareTo(a.clapCount));
      if (append) {
        trendingFeed.addAll(articles);
      } else {
        trendingFeed.assignAll(articles);
      }
      _skipTrending += articles.length;
      hasMoreTrending.value = articles.length == _limit;
    }
  }

  Future<void> _fetchTrendingTags() async {
    try {
      final tagResponse = await _apiClient.get(ApiEndpoints.tagsTrending);
      final tagEnvelope = ResponseEnvelope<List<dynamic>>.fromJson(
        tagResponse.data,
        (json) => json is List ? json : [],
      );

      if (tagEnvelope.success && tagEnvelope.data != null) {
        final parsed = tagEnvelope.data!
            .whereType<Map<String, dynamic>>()
            .map((item) => TagModel.fromJson(item))
            .where((tag) => tag.slug.isNotEmpty)
            .toList();

        if (parsed.isNotEmpty) {
          trendingTags.assignAll(parsed);
        } else {
          _useFallbackTags();
        }
      } else {
        _useFallbackTags();
      }
    } catch (_) {
      _useFallbackTags();
    }
  }

  void _useFallbackTags() {
    trendingTags.assignAll(
      _fallbackTags.map((t) => TagModel.fromJson(t)).toList(),
    );
  }

  Future<void> refreshFeed() async {
    _skipForYou = 0;
    _skipFollowing = 0;
    _skipTrending = 0;
    hasMoreForYou.value = true;
    hasMoreFollowing.value = true;
    hasMoreTrending.value = true;
    await fetchFeed(tab: FeedTab.forYou);
    await fetchFeed(tab: FeedTab.following);
    await fetchFeed(tab: FeedTab.trending);
    await _fetchTrendingTags();
  }

  Future<void> loadMore() async {
    if (isLoadingMore.value) return;

    final tab = currentTab.value;
    final hasMore = switch (tab) {
      FeedTab.forYou => hasMoreForYou.value,
      FeedTab.following => hasMoreFollowing.value,
      FeedTab.trending => hasMoreTrending.value,
    };
    if (!hasMore) return;

    isLoadingMore.value = true;
    await fetchFeed(tab: tab, append: true);
    isLoadingMore.value = false;
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  void switchTab(FeedTab tab) {
    currentTab.value = tab;
    if (Get.currentRoute != '/home' && Get.currentRoute != '/') {
      Get.offAllNamed('/home');
    }
  }

  /// Tag chip'e tıklandığında — slug ile navigasyon yapılır, display name değil.
  void onTagTapped(TagModel tag) {
    Get.toNamed('/tag/${tag.slug}', arguments: tag);
  }

  Future<void> toggleBookmark(String articleId) async {
    final articleController = Get.find<ArticleController>();
    final isCurrentlyBookmarked =
        currentFeed.firstWhereOrNull((a) => a.id == articleId)?.isBookmarked ??
        false;

    void toggle(RxList<ArticleModel> list) {
      final idx = list.indexWhere((a) => a.id == articleId);
      if (idx == -1) return;
      list[idx] = list[idx].copyWith(isBookmarked: !list[idx].isBookmarked);
    }

    // Optimistic update
    toggle(forYouFeed);
    toggle(trendingFeed);
    toggle(followingFeed);

    // API call
    final bool success;
    if (isCurrentlyBookmarked) {
      success = await articleController.removeFromReadingList(articleId);
    } else {
      success = await articleController.addToReadingList(articleId);
    }

    if (!success) {
      // Revert on failure
      toggle(forYouFeed);
      toggle(trendingFeed);
      toggle(followingFeed);
    }
  }

  void toggleClap(String articleId) {
    void toggle(RxList<ArticleModel> list) {
      final idx = list.indexWhere((a) => a.id == articleId);
      if (idx == -1) return;

      final article = list[idx];
      final isClapped = !article.isClapped;
      list[idx] = article.copyWith(
        isClapped: isClapped,
        clapCount: (article.clapCount + (isClapped ? 1 : -1)).clamp(0, 1 << 31),
      );
    }

    toggle(forYouFeed);
    toggle(trendingFeed);
    toggle(followingFeed);
  }

  RxList<ArticleModel> get currentFeed {
    switch (currentTab.value) {
      case FeedTab.forYou:
        return forYouFeed;
      case FeedTab.following:
        return followingFeed;
      case FeedTab.trending:
        return trendingFeed;
    }
  }
}
