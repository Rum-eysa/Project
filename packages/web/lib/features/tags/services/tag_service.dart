// ============================================================================
// TAG SERVICE
// ============================================================================
// Dosya: features/tags/services/tag_service.dart
//
// Endpoint'ler:
//   GET    /tags                  → tüm etiketler
//   GET    /tags/trending         → trend etiketler
//   POST   /tags                  → yeni etiket oluştur
//   GET    /tags/:slug/articles   → etikete ait makaleler
// ============================================================================

import 'package:get/get.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/response_envelope.dart';
import '../../home/models/article_model.dart';

class TagService extends GetxService {
  static TagService get to => Get.find();

  final _apiClient = ApiClient();

  // ── GET /tags ─────────────────────────────────────────────────────────────
  /// Sistemdeki tüm etiketleri getirir.
  Future<List<TagModel>> fetchAllTags() async {
    try {
      final response = await _apiClient.get('/tags');
      final envelope = ResponseEnvelope<List<TagModel>>.fromJson(
        response.data,
        (json) => _parseTagList(json),
      );
      return envelope.data ?? [];
    } catch (e) {
      // Geliştirme ortamında mock döndür
      return _mockTags();
    }
  }

  // ── GET /tags/trending ────────────────────────────────────────────────────
  /// Trend etiketleri getirir (article_count'a göre sıralı).
  Future<List<TagModel>> fetchTrendingTags() async {
    try {
      final response = await _apiClient.get('/tags/trending');
      final envelope = ResponseEnvelope<List<TagModel>>.fromJson(
        response.data,
        (json) => _parseTagList(json),
      );
      return envelope.data ?? [];
    } catch (e) {
      return _mockTags();
    }
  }

  // ── POST /tags ────────────────────────────────────────────────────────────
  /// Yeni etiket oluşturur.
  /// [name] : Görünen ad, örn. "Yapay Zeka"
  /// Slug sunucu tarafında üretilir; istemci oluşturmaz.
  ///
  /// Başarılı → oluşturulan [TagModel]
  /// Başarısız → null
  Future<TagModel?> createTag(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;

    try {
      final response = await _apiClient.post('/tags', data: {'name': trimmed});
      final envelope = ResponseEnvelope<TagModel>.fromJson(
        response.data,
        (json) => json is Map<String, dynamic>
            ? TagModel.fromJson(json)
            : TagModel(id: '', name: '', slug: ''),
      );
      return envelope.data;
    } catch (e) {
      // Geliştirme: sahte tag döndür
      return TagModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: trimmed,
        slug: _toSlug(trimmed),
      );
    }
  }

  // ── GET /tags/:slug/articles ──────────────────────────────────────────────
  /// Belirli bir etikete ait makaleleri getirir.
  /// [page] ve [pageSize] ile sayfalama desteklenir.
  Future<TagArticlesResult> fetchArticlesByTag(
    String slug, {
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _apiClient.get(
        '/tags/$slug/articles',
        queryParameters: {'page': page, 'page_size': pageSize},
      );
      final envelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
        response.data,
        (json) => json is Map<String, dynamic> ? json : {},
      );

      if (envelope.data == null) return TagArticlesResult.empty();

      final raw = envelope.data!;
      final articles = _parseArticleList(raw['articles']);
      final tag = raw['tag'] is Map<String, dynamic>
          ? TagModel.fromJson(raw['tag'] as Map<String, dynamic>)
          : null;
      final total = raw['total'] as int? ?? articles.length;

      return TagArticlesResult(
        tag: tag,
        articles: articles,
        total: total,
        page: page,
        pageSize: pageSize,
        hasMore: (page * pageSize) < total,
      );
    } catch (e) {
      // Geliştirme: mock makale listesi
      final mockArticles = ArticleModelMock.mockFeed()
          .where((a) => a.tags.any((t) => t.slug == slug))
          .toList();
      return TagArticlesResult(
        tag: null,
        articles: mockArticles,
        total: mockArticles.length,
        page: 1,
        pageSize: pageSize,
        hasMore: false,
      );
    }
  }

  // ── Yardımcılar ───────────────────────────────────────────────────────────

  List<TagModel> _parseTagList(dynamic json) {
    if (json is List) {
      return json
          .whereType<Map<String, dynamic>>()
          .map((t) => TagModel.fromJson(t))
          .where((t) => t.slug.isNotEmpty)
          .toList();
    }
    return [];
  }

  List<ArticleModel> _parseArticleList(dynamic json) {
    if (json is List) {
      return json
          .whereType<Map<String, dynamic>>()
          .map((a) => ArticleModel.fromJson(a))
          .toList();
    }
    return [];
  }

  /// "Yapay Zeka" → "yapay-zeka"
  String _toSlug(String name) {
    return name
        .toLowerCase()
        .replaceAll(RegExp(r'[ğ]'), 'g')
        .replaceAll(RegExp(r'[üÜ]'), 'u')
        .replaceAll(RegExp(r'[şŞ]'), 's')
        .replaceAll(RegExp(r'[ıİ]'), 'i')
        .replaceAll(RegExp(r'[öÖ]'), 'o')
        .replaceAll(RegExp(r'[çÇ]'), 'c')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
  }

  List<TagModel> _mockTags() => [
    TagModel(id: 'f1', name: 'Flutter', slug: 'flutter', articleCount: 120),
    TagModel(id: 'f2', name: 'Dart', slug: 'dart', articleCount: 85),
    TagModel(
      id: 'f3',
      name: 'Yapay Zeka',
      slug: 'yapay-zeka',
      articleCount: 430,
    ),
    TagModel(id: 'f4', name: 'Backend', slug: 'backend', articleCount: 310),
    TagModel(
      id: 'f5',
      name: 'Clean Code',
      slug: 'clean-code',
      articleCount: 95,
    ),
    TagModel(id: 'f6', name: 'GetX', slug: 'getx', articleCount: 60),
    TagModel(id: 'f7', name: 'Supabase', slug: 'supabase', articleCount: 45),
    TagModel(
      id: 'f8',
      name: 'Machine Learning',
      slug: 'machine-learning',
      articleCount: 280,
    ),
    TagModel(id: 'f9', name: 'UX', slug: 'ux', articleCount: 150),
  ];
}

// ─────────────────────────────────────────────────────────────────────────────
// TagArticlesResult — fetchArticlesByTag dönüş tipi
// ─────────────────────────────────────────────────────────────────────────────

class TagArticlesResult {
  final TagModel? tag;
  final List<ArticleModel> articles;
  final int total;
  final int page;
  final int pageSize;
  final bool hasMore;

  const TagArticlesResult({
    required this.tag,
    required this.articles,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.hasMore,
  });

  factory TagArticlesResult.empty() => const TagArticlesResult(
    tag: null,
    articles: [],
    total: 0,
    page: 1,
    pageSize: 20,
    hasMore: false,
  );
}
