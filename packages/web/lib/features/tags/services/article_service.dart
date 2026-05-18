import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/response_envelope.dart';
import '../../home/models/article_model.dart';

class ArticleService {
  final _apiClient = ApiClient();

  Future<List<ArticleModel>> fetchArticles({
    int skip = 0,
    int limit = 20,
  }) async {
    final response = await _apiClient.get(
      ApiEndpoints.articles,
      queryParameters: {'skip': skip, 'limit': limit},
    );

    final envelope = ResponseEnvelope<List<ArticleModel>>.fromJson(
      response.data,
      (json) {
        if (json is List) {
          return json
              .whereType<Map<String, dynamic>>()
              .map(ArticleModel.fromJson)
              .toList();
        }
        return <ArticleModel>[];
      },
    );

    return envelope.data ?? <ArticleModel>[];
  }

  Future<ArticleModel> createArticle(Map<String, dynamic> data) async {
    final response = await _apiClient.post(ApiEndpoints.articles, data: data);

    final envelope = ResponseEnvelope<ArticleModel>.fromJson(
      response.data,
      (json) => ArticleModel.fromJson(json as Map<String, dynamic>),
    );

    if (envelope.data == null) {
      throw Exception('Makale oluşturuldu ancak yanıt okunamadı.');
    }
    return envelope.data!;
  }
}
