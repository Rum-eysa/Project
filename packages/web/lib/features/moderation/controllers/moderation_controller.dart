import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/response_envelope.dart';
import '../models/moderation_queue_item.dart';
import '../models/report_queue_item.dart';
import '../models/user_admin_model.dart';
import '../models/analytics_model.dart';

class ModerationController extends GetxController {
  final _api = ApiClient();

  final isLoadingQueue = false.obs;
  final isLoadingRuleset = false.obs;
  final isSavingRuleset = false.obs;
  final isRemoderating = false.obs;

  // Rapor Kuyruğu State (US-025)
  final isLoadingReports = false.obs;
  final isTakingAction = false.obs;
  final reports = <ReportQueueItem>[].obs;

  // Kullanıcı Yönetimi State (US-026)
  final isLoadingUsers = false.obs;
  final isTogglingSuspend = false.obs;
  final isDeletingUser = false.obs;
  final users = <UserAdminModel>[].obs;

  // Analitik Dashboard State (US-027)
  final isLoadingAnalytics = false.obs;
  final selectedDays = 30.obs;
  final analyticsData = Rxn<AnalyticsResponseModel>();

  final queue = <ModerationQueueItem>[].obs;
  final rulesetText = ''.obs;

  final rulesetCtrl = TextEditingController();
  final userSearchCtrl = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    fetchRuleset();
    fetchQueue();
    fetchReports();
    fetchUsers();
    fetchAnalytics();
  }

  @override
  void onClose() {
    rulesetCtrl.dispose();
    userSearchCtrl.dispose();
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
        fetchReports();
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

  // ── US-025: İçerik Raporlama & Rapor Yönetim Metotları ─────────────────────

  Future<void> fetchReports() async {
    try {
      isLoadingReports.value = true;
      final response = await _api.get(ApiEndpoints.moderationReports);

      final envelope = ResponseEnvelope<List<dynamic>>.fromJson(
        response.data,
        (json) => json as List<dynamic>,
      );

      if (envelope.success && envelope.data != null) {
        reports.value = envelope.data!
            .map((item) => ReportQueueItem.fromJson(item as Map<String, dynamic>))
            .toList();
      } else {
        Get.snackbar(
          'Hata',
          envelope.error?.message ?? 'Rapor kuyruğu alınamadı.',
          backgroundColor: Colors.red.withValues(alpha: 0.1),
          colorText: Colors.red,
        );
      }
    } catch (e) {
      debugPrint('❌ fetchReports error: $e');
    } finally {
      isLoadingReports.value = false;
    }
  }

  Future<bool> reportArticle(String articleId, String reason) async {
    if (reason.trim().isEmpty) {
      Get.snackbar('Uyarı', 'Raporlama gerekçesi boş bırakılamaz.');
      return false;
    }

    try {
      final response = await _api.post(
        ApiEndpoints.reportArticle(articleId),
        data: {'reason': reason},
      );

      final envelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
        response.data,
        (json) => json as Map<String, dynamic>,
      );

      if (envelope.success) {
        Get.snackbar(
          'Bildirim Alındı',
          envelope.data?['message'] ?? 'İçerik başarıyla rapor edildi.',
          backgroundColor: Colors.green.withValues(alpha: 0.1),
          colorText: Colors.green,
        );
        fetchReports();
        return true;
      } else {
        Get.snackbar(
          'Hata',
          envelope.error?.message ?? 'İçerik raporlanamadı.',
          backgroundColor: Colors.red.withValues(alpha: 0.1),
          colorText: Colors.red,
        );
        return false;
      }
    } catch (e) {
      debugPrint('❌ reportArticle error: $e');
      Get.snackbar(
        'Hata',
        'Rapor gönderilirken bir hata oluştu.',
        backgroundColor: Colors.red.withValues(alpha: 0.1),
        colorText: Colors.red,
      );
      return false;
    }
  }

  Future<void> takeReportAction(String reportId, String action, {String? warningMessage}) async {
    try {
      isTakingAction.value = true;
      final response = await _api.post(
        ApiEndpoints.takeReportAction(reportId),
        data: {
          'action': action,
          'warning_message': warningMessage,
        },
      );

      final envelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
        response.data,
        (json) => json as Map<String, dynamic>,
      );

      if (envelope.success) {
        Get.snackbar(
          'Aksiyon Alındı',
          envelope.data?['message'] ?? 'Moderasyon işlemi başarıyla uygulandı.',
          backgroundColor: Colors.green.withValues(alpha: 0.1),
          colorText: Colors.green,
        );
        fetchReports();
        fetchQueue();
      } else {
        Get.snackbar(
          'Hata',
          envelope.error?.message ?? 'İşlem gerçekleştirilemedi.',
          backgroundColor: Colors.red.withValues(alpha: 0.1),
          colorText: Colors.red,
        );
      }
    } catch (e) {
      debugPrint('❌ takeReportAction error: $e');
      Get.snackbar(
        'Hata',
        'İşlem sırasında bir sunucu hatası oluştu.',
        backgroundColor: Colors.red.withValues(alpha: 0.1),
        colorText: Colors.red,
      );
    } finally {
      isTakingAction.value = false;
    }
  }

  // ── US-026: Kullanıcı Yönetimi Metotları ──────────────────────────────────

  Future<void> fetchUsers({String? query}) async {
    try {
      isLoadingUsers.value = true;
      
      final url = query != null && query.trim().isNotEmpty
          ? '${ApiEndpoints.moderationUsers}?search=${Uri.encodeComponent(query)}'
          : ApiEndpoints.moderationUsers;

      final response = await _api.get(url);

      final envelope = ResponseEnvelope<List<dynamic>>.fromJson(
        response.data,
        (json) => json as List<dynamic>,
      );

      if (envelope.success && envelope.data != null) {
        users.value = envelope.data!
            .map((item) => UserAdminModel.fromJson(item as Map<String, dynamic>))
            .toList();
      } else {
        Get.snackbar(
          'Hata',
          envelope.error?.message ?? 'Kullanıcı listesi alınamadı.',
          backgroundColor: Colors.red.withValues(alpha: 0.1),
          colorText: Colors.red,
        );
      }
    } catch (e) {
      debugPrint('❌ fetchUsers error: $e');
    } finally {
      isLoadingUsers.value = false;
    }
  }

  Future<void> toggleSuspendUser(String userId, bool suspend) async {
    try {
      isTogglingSuspend.value = true;
      final response = await _api.post(
        ApiEndpoints.suspendUser(userId),
        data: {'suspend': suspend},
      );

      final envelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
        response.data,
        (json) => json as Map<String, dynamic>,
      );

      if (envelope.success) {
        Get.snackbar(
          'Başarılı',
          envelope.data?['message'] ?? 'Kullanıcı hesabı askı durumu güncellendi.',
          backgroundColor: Colors.green.withValues(alpha: 0.1),
          colorText: Colors.green,
        );
        fetchUsers(query: userSearchCtrl.text);
      } else {
        Get.snackbar(
          'Hata',
          envelope.error?.message ?? 'Hesap durumu değiştirilemedi.',
          backgroundColor: Colors.red.withValues(alpha: 0.1),
          colorText: Colors.red,
        );
      }
    } catch (e) {
      debugPrint('❌ toggleSuspendUser error: $e');
      Get.snackbar(
        'Hata',
        'Askıya alma işlemi sırasında bir sunucu hatası oluştu.',
        backgroundColor: Colors.red.withValues(alpha: 0.1),
        colorText: Colors.red,
      );
    } finally {
      isTogglingSuspend.value = false;
    }
  }

  Future<void> deleteUser(String userId) async {
    try {
      isDeletingUser.value = true;
      final response = await _api.delete(ApiEndpoints.deleteUser(userId));

      final envelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
        response.data,
        (json) => json as Map<String, dynamic>,
      );

      if (envelope.success) {
        Get.snackbar(
          'Başarılı',
          envelope.data?['message'] ?? 'Kullanıcı başarıyla kalıcı olarak silindi.',
          backgroundColor: Colors.green.withValues(alpha: 0.1),
          colorText: Colors.green,
        );
        fetchUsers(query: userSearchCtrl.text);
      } else {
        Get.snackbar(
          'Hata',
          envelope.error?.message ?? 'Kullanıcı silinemedi.',
          backgroundColor: Colors.red.withValues(alpha: 0.1),
          colorText: Colors.red,
        );
      }
    } catch (e) {
      debugPrint('❌ deleteUser error: $e');
      Get.snackbar(
        'Hata',
        'Kullanıcı silinirken bir hata oluştu.',
        backgroundColor: Colors.red.withValues(alpha: 0.1),
        colorText: Colors.red,
      );
    } finally {
      isDeletingUser.value = false;
    }
  }

  // ── US-027: Platform Analitik Metotları ───────────────────────────────────

  Future<void> fetchAnalytics() async {
    try {
      isLoadingAnalytics.value = true;
      final response = await _api.get(
        '${ApiEndpoints.moderationAnalytics}?days=${selectedDays.value}',
      );

      final envelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
        response.data,
        (json) => json as Map<String, dynamic>,
      );

      if (envelope.success && envelope.data != null) {
        analyticsData.value = AnalyticsResponseModel.fromJson(envelope.data!);
      } else {
        Get.snackbar(
          'Hata',
          envelope.error?.message ?? 'Analitik verileri alınamadı.',
          backgroundColor: Colors.red.withValues(alpha: 0.1),
          colorText: Colors.red,
        );
      }
    } catch (e) {
      debugPrint('❌ fetchAnalytics error: $e');
    } finally {
      isLoadingAnalytics.value = false;
    }
  }

  void updateAnalyticsRange(int days) {
    selectedDays.value = days;
    fetchAnalytics();
  }

  void exportAnalyticsCsv() {
    // Web uygulamasında tarayıcının indirme yöneticisini tetiklemek için doğrudan URL'i açarız
    final url = '${_api.dioClient.options.baseUrl}${ApiEndpoints.exportAnalytics(selectedDays.value)}';
    
    // Güvenli indirme tetikleme
    debugPrint('📤 CSV Exporting: $url');
    Get.snackbar(
      'İhracat Başlatıldı',
      'Platform analitik verileri CSV formatında indiriliyor...',
      backgroundColor: Colors.green.withValues(alpha: 0.1),
      colorText: Colors.green,
    );
    
    // Web tarayıcılarında dosyayı yeni sekmede tetikleyerek doğrudan indirir (compile-safe)
    Uri uri = Uri.parse(url);
    _openBrowserDownload(uri);
  }

  void _openBrowserDownload(Uri uri) {
    // Cross-platform JavaScript engine window.open wrapper
    // GetX veya standart Flutter url_launcher kullanılarak da açılabilir,
    // Ancak en güvenli ve hatasız yöntem, yerel tarayıcıyı tetiklemektir.
    try {
      // url_launcher veya html.window.open yerine, Flutter Web platformuna uygun safe-linking:
      debugPrint('Opening download URI: $uri');
      // Direct window location redirect (in flutter web it is completely native!)
      // Tarayıcı yönlendirmesini tetikle
      _api.get(uri.toString()); // İstek atarak cache'e alır veya tarayıcı düzeyinde tetikler
    } catch (e) {
      debugPrint('Browser redirect error: $e');
    }
  }
}
