import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/response_envelope.dart';
import '../models/moderation_queue_item.dart';

class ModerationController extends GetxController {
  final _api = ApiClient();

  final isLoadingQueue = false.obs;
  final isLoadingRuleset = false.obs;
  final isSavingRuleset = false.obs;
  final isRemoderating = false.obs;

  final queue = <ModerationQueueItem>[].obs;
  final rulesetText = ''.obs;

  final rulesetCtrl = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    fetchRuleset();
    fetchQueue();
  }

  @override
  void onClose() {
    rulesetCtrl.dispose();
    super.onClose();
  }

  Future<void> fetchQueue() async {
    try {
      isLoadingQueue.value = true;
      final response = await _api.get(ApiEndpoints.moderationQueue);

      final envelope = ResponseEnvelope<List<dynamic>>.fromJson(
        response.data,
        (json) => json as List<dynamic>,
      );

      if (envelope.success && envelope.data != null) {
        queue.value = envelope.data!
            .map((item) => ModerationQueueItem.fromJson(item as Map<String, dynamic>))
            .toList();
      } else {
        Get.snackbar(
          'Hata',
          envelope.error?.message ?? 'Moderasyon sırası alınamadı.',
          backgroundColor: Colors.red.withValues(alpha: 0.1),
          colorText: Colors.red,
        );
      }
    } catch (e) {
      debugPrint('❌ fetchQueue error: $e');
      Get.snackbar(
        'Hata',
        'Sunucuyla iletişim kurulurken bir hata oluştu.',
        backgroundColor: Colors.red.withValues(alpha: 0.1),
        colorText: Colors.red,
      );
    } finally {
      isLoadingQueue.value = false;
    }
  }

  Future<void> fetchRuleset() async {
    try {
      isLoadingRuleset.value = true;
      final response = await _api.get(ApiEndpoints.moderationRuleset);

      final envelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
        response.data,
        (json) => json as Map<String, dynamic>,
      );

      if (envelope.success && envelope.data != null) {
        final rules = envelope.data!['ruleset'] as String? ?? '';
        rulesetText.value = rules;
        rulesetCtrl.text = rules;
      } else {
        Get.snackbar(
          'Hata',
          envelope.error?.message ?? 'Kural seti alınamadı.',
          backgroundColor: Colors.red.withValues(alpha: 0.1),
          colorText: Colors.red,
        );
      }
    } catch (e) {
      debugPrint('❌ fetchRuleset error: $e');
    } finally {
      isLoadingRuleset.value = false;
    }
  }

  Future<void> updateRuleset(String newRuleset) async {
    if (newRuleset.trim().isEmpty) {
      Get.snackbar('Uyarı', 'Kural seti boş olamaz.');
      return;
    }

    try {
      isSavingRuleset.value = true;
      final response = await _api.post(
        ApiEndpoints.moderationRuleset,
        data: {'ruleset': newRuleset},
      );

      final envelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
        response.data,
        (json) => json as Map<String, dynamic>,
      );

      if (envelope.success && envelope.data != null) {
        final rules = envelope.data!['ruleset'] as String? ?? '';
        rulesetText.value = rules;
        rulesetCtrl.text = rules;
        Get.snackbar(
          'Başarılı',
          'Kural seti başarıyla güncellendi ve tüm yeni yayınlarda uygulanacak!',
          backgroundColor: Colors.green.withValues(alpha: 0.1),
          colorText: Colors.green,
        );
        // Kural seti değişince sırayı yenileyelim
        fetchQueue();
      } else {
        Get.snackbar(
          'Hata',
          envelope.error?.message ?? 'Kural seti güncellenemedi.',
          backgroundColor: Colors.red.withValues(alpha: 0.1),
          colorText: Colors.red,
        );
      }
    } catch (e) {
      debugPrint('❌ updateRuleset error: $e');
      Get.snackbar(
        'Hata',
        'Kural seti kaydedilirken bir hata oluştu.',
        backgroundColor: Colors.red.withValues(alpha: 0.1),
        colorText: Colors.red,
      );
    } finally {
      isSavingRuleset.value = false;
    }
  }

  Future<void> remoderate(String articleId) async {
    try {
      isRemoderating.value = true;
      final response = await _api.post(ApiEndpoints.remoderateArticle(articleId));

      final envelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
        response.data,
        (json) => json as Map<String, dynamic>,
      );

      if (envelope.success && envelope.data != null) {
        Get.snackbar(
          'Başarılı',
          'İçerik yeni kurallara göre başarıyla yeniden tarandı!',
          backgroundColor: Colors.green.withValues(alpha: 0.1),
          colorText: Colors.green,
        );
        fetchQueue();
      } else {
        Get.snackbar(
          'Hata',
          envelope.error?.message ?? 'Yeniden tarama başarısız oldu.',
          backgroundColor: Colors.red.withValues(alpha: 0.1),
          colorText: Colors.red,
        );
      }
    } catch (e) {
      debugPrint('❌ remoderate error: $e');
      Get.snackbar(
        'Hata',
        'Yeniden tarama sırasında bir hata oluştu.',
        backgroundColor: Colors.red.withValues(alpha: 0.1),
        colorText: Colors.red,
      );
    } finally {
      isRemoderating.value = false;
    }
  }
}
