// ============================================================================
// READING LIST CONTROLLER
// ============================================================================
// Dosya: features/backlog/controllers/reading_list_controller.dart
//
// US-018 Okuma Listesi
// ============================================================================

import 'package:get/get.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/response_envelope.dart';
import '../../home/models/article_model.dart';

class ReadingListController extends GetxController {
  static ReadingListController get to => Get.find();

  final _apiClient = ApiClient();

  final articles = <ArticleModel>[].obs;
  final isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    fetchReadingList();
  }

  Future<void> fetchReadingList() async {
    try {
      isLoading.value = true;
      final response = await _apiClient.get(ApiEndpoints.readingList);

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
      } else {
        articles.assignAll(
          ArticleModel.mockFeed().where((a) => a.isBookmarked).toList(),
        );
      }
    } catch (e) {
      articles.assignAll(
        ArticleModel.mockFeed().where((a) => a.isBookmarked).toList(),
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> addToReadingList(String articleId) async {
    try {
      final response = await _apiClient.post(
        '${ApiEndpoints.readingList}/$articleId',
      );

      final envelope = ResponseEnvelope.fromJson(response.data, null);

      if (envelope.success) {
        await fetchReadingList();
      }
    } catch (e) {
      // Handle error
    }
  }

  Future<void> removeFromReadingList(String articleId) async {
    try {
      final response = await _apiClient.delete(
        '${ApiEndpoints.readingList}/$articleId',
      );

      final envelope = ResponseEnvelope.fromJson(response.data, null);

      if (envelope.success) {
        await fetchReadingList();
      }
    } catch (e) {
      // Handle error
    }
  }
}
