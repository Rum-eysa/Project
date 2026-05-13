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
import '../../home/models/article_model.dart';

class SearchController extends GetxController {
  static SearchController get to => Get.find();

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
    // 500ms debounce — kullanıcı yazmayı bırakana kadar API çağrısı yapma
    _debounce = debounce(
      query,
      (_) => _performSearch(),
      time: const Duration(milliseconds: 500),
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

    // Simüle edilmiş ağ gecikmesi — gerçek API çağrısıyla değiştir
    await Future.delayed(const Duration(milliseconds: 400));

    // Guard: kullanıcı bu sürede farklı bir şey yazdıysa iptal et
    if (q != query.value.trim()) {
      isSearching.value = false;
      return;
    }

    final lower = q.toLowerCase();

    articleResults.assignAll(
      ArticleModel.mockFeed()
          .where(
            (a) =>
                a.title.toLowerCase().contains(lower) ||
                (a.subtitle?.toLowerCase().contains(lower) ?? false) ||
                (a.tag?.toLowerCase().contains(lower) ?? false),
          )
          .toList(),
    );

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
