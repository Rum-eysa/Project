import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/response_envelope.dart';
import '../../home/controllers/home_controller.dart';
import '../models/article_model.dart';

class ArticleController extends GetxController {
  final _apiClient = ApiClient();

  final articles = <ArticleModel>[].obs;
  final isLoading = false.obs;
  final lastCreatedArticle = Rxn<ArticleModel>();

  @override
  void onInit() {
    super.onInit();
    fetchPublishedArticles();
  }

  Future<void> fetchPublishedArticles() async {
    try {
      isLoading.value = true;
      final response = await _apiClient.get(ApiEndpoints.articles);

      final envelope = ResponseEnvelope<List<ArticleModel>>.fromJson(
        response.data,
        (json) {
          if (json is List) {
            return json.map((item) => ArticleModel.fromJson(item)).toList();
          }
          return [];
        },
      );

      if (envelope.success && envelope.data != null) {
        articles.value = envelope.data!;
        debugPrint('✅ ${articles.length} makale yüklendi.');
      }
    } catch (e) {
      debugPrint('❌ fetchPublishedArticles hatası: $e');
      Get.snackbar('Hata', 'Makaleler yüklenirken hata oluştu.');
    } finally {
      isLoading.value = false;
    }
  }

  Future<ArticleModel?> fetchArticleById(
    String id, {
    bool showError = true,
  }) async {
    try {
      debugPrint('🔍 fetchArticleById çağrıldı — id: $id');

      final response = await _apiClient.get(
        '${ApiEndpoints.articles}/$id',
        showError: showError,
      );

      debugPrint('📡 API yanıtı: ${response.data}');

      final envelope = ResponseEnvelope<ArticleModel>.fromJson(
        response.data,
        (json) => ArticleModel.fromJson(json),
      );

      if (!envelope.success || envelope.data == null) {
        debugPrint(
          '⚠️ envelope.success=${envelope.success}, data=${envelope.data}',
        );
        return null;
      }

      final article = envelope.data!;
      debugPrint('📄 content uzunluğu: ${article.content.length}');

      return article;
    } catch (e) {
      debugPrint('❌ fetchArticleById hatası: $e');
      if (showError) {
        Get.snackbar('Hata', 'Makale yüklenemedi.');
      }
      return null;
    }
  }

  Future<bool> createArticle({
    required String title,
    required String content,
    String? subtitle,
    String? coverImageUrl,
    List<String> tagNames = const [],
    bool publish = false,
    bool showSnackbar = true,
  }) async {
    try {
      isLoading.value = true;
      final response = await _apiClient.post(
        ApiEndpoints.articles,
        data: {
          'title': title,
          'subtitle': subtitle,
          'content': content,
          'cover_image_url': coverImageUrl,
          'tag_names': tagNames,
          'status': publish ? 'published' : 'draft',
        },
      );

      final envelope = ResponseEnvelope<ArticleModel>.fromJson(
        response.data,
        (json) => ArticleModel.fromJson(json),
      );

      if (envelope.success) {
        if (envelope.data != null) {
          // API boş content dönerse gönderilen content'i kullan
          final created = envelope.data!.content.trim().isEmpty
              ? envelope.data!.copyWith(content: content)
              : envelope.data!;
          lastCreatedArticle.value = created;
          articles.removeWhere((article) => article.id == created.id);
          if (created.status == ArticleStatus.published) {
            articles.insert(0, created);
          }
        }
        if (Get.isRegistered<HomeController>()) {
          await Get.find<HomeController>().refreshFeed();
        }
        if (showSnackbar) {
          Get.snackbar(
            'Başarılı',
            publish ? 'Makale yayınlandı.' : 'Taslak kaydedildi.',
          );
        }
        return true;
      }
    } catch (e) {
      debugPrint('❌ createArticle hatası: $e');
      Get.snackbar('Hata', 'Makale oluşturulamadı.');
    } finally {
      isLoading.value = false;
    }
    return false;
  }

  Future<bool> updateArticle({
    required String id,
    required String title,
    required String content,
    String? subtitle,
    String? coverImageUrl,
    List<String> tagNames = const [],
    bool publish = false,
    bool showSnackbar = true,
  }) async {
    try {
      isLoading.value = true;
      final response = await _apiClient.patch(
        '${ApiEndpoints.articles}/$id',
        data: {
          'title': title,
          'subtitle': subtitle,
          'content': content,
          'cover_image_url': coverImageUrl,
          'tag_names': tagNames,
          'status': publish ? 'published' : 'draft',
        },
      );

      final envelope = ResponseEnvelope<ArticleModel>.fromJson(
        response.data,
        (json) => ArticleModel.fromJson(json),
      );

      if (envelope.success) {
        if (envelope.data != null) {
          final updated = envelope.data!.content.trim().isEmpty
              ? envelope.data!.copyWith(content: content)
              : envelope.data!;
          lastCreatedArticle.value = updated;

          final index = articles.indexWhere(
            (article) => article.id == updated.id,
          );
          if (index != -1) {
            articles[index] = updated;
          } else if (updated.status == ArticleStatus.published) {
            articles.insert(0, updated);
          }
          articles.refresh();
        }
        if (Get.isRegistered<HomeController>()) {
          await Get.find<HomeController>().refreshFeed();
        }
        if (showSnackbar) {
          Get.snackbar(
            'Başarılı',
            publish
                ? 'Makale güncellendi ve yayınlandı.'
                : 'Taslak güncellendi.',
          );
        }
        return true;
      }
    } catch (e) {
      debugPrint('❌ updateArticle hatası: $e');
      Get.snackbar('Hata', 'Makale güncellenemedi.');
    } finally {
      isLoading.value = false;
    }
    return false;
  }

  Future<bool> clapArticle(String articleId, {int count = 1}) async {
    try {
      final response = await _apiClient.post(
        '${ApiEndpoints.articles}/$articleId/clap',
        queryParameters: {'count': count},
      );

      final envelope = ResponseEnvelope.fromJson(response.data, null);

      if (envelope.success) {
        final index = articles.indexWhere((a) => a.id == articleId);
        if (index != -1) {
          final updated = articles[index];
          articles[index] = updated.copyWith(
            clapCount: updated.clapCount + count,
          );
          articles.refresh();
        }
        return true;
      }
    } catch (e) {
      debugPrint('❌ clapArticle hatası: $e');
      Get.snackbar('Hata', 'Beğeni eklenemedi.');
    }
    return false;
  }

  Future<bool> followAuthor(String authorId) async {
    try {
      final response = await _apiClient.post(
        '${ApiEndpoints.articles}/authors/$authorId/follow',
      );

      final envelope = ResponseEnvelope.fromJson(response.data, null);

      if (envelope.success) {
        Get.snackbar('Başarılı', 'Yazar takip edildi.');
        return true;
      }
    } catch (e) {
      debugPrint('❌ followAuthor hatası: $e');
      Get.snackbar('Hata', 'Yazar takip edilemedi.');
    }
    return false;
  }

  Future<bool> addToReadingList(String articleId) async {
    try {
      final response = await _apiClient.post(
        '${ApiEndpoints.readingList}/$articleId',
      );

      final envelope = ResponseEnvelope.fromJson(response.data, null);

      if (envelope.success) {
        final index = articles.indexWhere((a) => a.id == articleId);
        if (index != -1) {
          articles[index] = articles[index].copyWith(isBookmarked: true);
          articles.refresh();
        }
        return true;
      }
    } catch (e) {
      debugPrint('❌ addToReadingList hatası: $e');
      Get.snackbar('Hata', 'Kaydetme işlemi başarısız.');
    }
    return false;
  }

  Future<bool> removeFromReadingList(String articleId) async {
    try {
      final response = await _apiClient.delete(
        '${ApiEndpoints.readingList}/$articleId',
      );

      final envelope = ResponseEnvelope.fromJson(response.data, null);

      if (envelope.success) {
        final index = articles.indexWhere((a) => a.id == articleId);
        if (index != -1) {
          articles[index] = articles[index].copyWith(isBookmarked: false);
          articles.refresh();
        }
        return true;
      }
    } catch (e) {
      debugPrint('❌ removeFromReadingList hatası: $e');
      Get.snackbar('Hata', 'Kaldırma işlemi başarısız.');
    }
    return false;
  }
}
