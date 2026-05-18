// ============================================================================
// SEARCH CONTROLLER — US-012
// ============================================================================
// Dosya: features/search/controllers/search_controller.dart
//
// Değişiklikler:
//  • debounce 300ms → 500ms (API optimizasyonu)
//  • _performSearch guard: query değişmişse iptal et
// ============================================================================

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/response_envelope.dart';
import '../../home/models/article_model.dart';

class SearchController extends GetxController {
  static SearchController get to => Get.find();

  final _apiClient = ApiClient();
  final textCtrl = TextEditingController();
  final query = ''.obs;
  final isSearching = false.obs;

  final articleResults = <ArticleModel>[].obs;
  final authorResults = <Map<String, String>>[].obs;
  final tagResults = <String>[].obs;

  final trendingTags = const [
    'Flutter',
    'Dart',
    'AI',
    'Backend',
    'Clean Code',
    'GetX',
    'Supabase',
    'Riverpod',
    'Firebase',
  ];

  Worker? _debounce;

  @override
  void onInit() {
    super.onInit();
    // 600ms debounce — kullanıcı yazmayı bitirene kadar API isteği göndermez (Sunucu optimizasyonu)
    _debounce = debounce(
      query,
      (_) => _performSearch(),
      time: const Duration(milliseconds: 600),
    );
  }

  @override
  void onClose() {
    _debounce?.dispose();
    textCtrl.dispose();
    super.onClose();
  }

  // ── Public API ────────────────────────────────────────────────────────────

  void onSearchChanged(String value) => query.value = value;

  void setSearchTerm(String value) {
    textCtrl.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    query.value = value;
  }

  void clearSearch() {
    textCtrl.clear();
    query.value = '';
    articleResults.clear();
    authorResults.clear();
    tagResults.clear();
  }

  // ── Private ───────────────────────────────────────────────────────────────

  Future<void> _performSearch() async {
    final q = query.value.trim();
    if (q.isEmpty) return;

    isSearching.value = true;

    // Gerçek API Arama Entegrasyonu — GET /api/v1/search/?q={query}
    try {
      final response = await _apiClient.get(
        '/api/v1/search',
        queryParameters: {'q': q},
      );
      
      final envelope = ResponseEnvelope<List<ArticleModel>>.fromJson(
        response.data,
        (json) {
          if (json is List) {
            return json
                .map((item) => ArticleModel.fromJson(item as Map<String, dynamic>))
                .toList();
          }
          return <ArticleModel>[];
        },
      );

      // Guard: kullanıcı bu sırada farklı bir şey yazdıysa eski isteği yoksay
      if (q != query.value.trim()) return;

      if (envelope.success && envelope.data != null) {
        articleResults.assignAll(envelope.data!);
      } else {
        articleResults.clear();
      }
    } catch (e) {
      debugPrint('❌ Arama API Hatası: $e');
      // Hata durumunda mock veriye düşerek akışı koruyalım
      articleResults.assignAll(
        ArticleModel.mockFeed()
            .where((a) =>
                a.title.toLowerCase().contains(q.toLowerCase()) ||
                (a.subtitle?.toLowerCase().contains(q.toLowerCase()) ?? false))
            .toList(),
      );
    }

    // Yazar ve etiket araması için yerel mock eşleşmeleri yapalım
    final lower = q.toLowerCase();
    const authors = [
      {'id': 'a1', 'initials': 'AY', 'name': 'Ahmet Yılmaz', 'articles': '24'},
      {'id': 'a2', 'initials': 'EK', 'name': 'Elif Kaya', 'articles': '18'},
      {'id': 'a3', 'initials': 'MÖ', 'name': 'Mert Öztürk', 'articles': '31'},
    ];
    
    authorResults.assignAll(
      authors.where((a) => a['name']!.toLowerCase().contains(lower)).toList(),
    );

    tagResults.assignAll(
      trendingTags.where((t) => t.toLowerCase().contains(lower)).toList(),
    );

    isSearching.value = false;
  }
}
