// ============================================================================
// EDITOR CONTROLLER
// ============================================================================
// Dosya: features/editor/controllers/editor_controller.dart
//
// Yeni makale oluşturma (US-006/007) ve güncelleme (US-008)
// Görsel yükleme: multipart → POST /api/v1/upload
//
// pubspec.yaml'a ekle:
//   file_picker: ^8.0.0
// ============================================================================

import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:dio/dio.dart' as dio;
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/response_envelope.dart';
import '../../articles/controllers/article_controller.dart';
import '../../home/models/article_model.dart';

class EditorController extends GetxController {
  final _api = ApiClient();

  // ── Text controllers ──────────────────────────────────────────────────────
  final titleCtrl = TextEditingController();
  final subtitleCtrl = TextEditingController();
  final contentCtrl = TextEditingController();
  final tagsCtrl = TextEditingController();

  // ── Reactive state ────────────────────────────────────────────────────────
  final isLoading = false.obs;
  final editingArticle = Rxn<ArticleModel>(); // null = create, non-null = edit
  final wordCount = 0.obs;
  final readingMinutes = 0.obs;
  final isUploadingImage = false.obs;
  final coverImageUrl = RxnString();
  final activeTab = 0.obs;

  // ── AI Assistant Panel State ──────────────────────────────────────────────
  final isAiPanelOpen = false.obs;
  final aiInputCtrl = TextEditingController();
  final aiResult = ''.obs;
  final isAiLoading = false.obs;
  final selectedAiAction = 'suggest_title'.obs; // suggest_title, continue_writing, shorten, change_tone
  final selectedAiTone = 'professional'.obs; // professional, casual, exciting, empathetic, academic

  // Canlı önizleme için aynalar
  final previewTitle = ''.obs;
  final previewSubtitle = ''.obs;
  final previewContent = ''.obs;

  // ── Computed ──────────────────────────────────────────────────────────────
  bool get canSave =>
      titleCtrl.text.trim().isNotEmpty && contentCtrl.text.trim().isNotEmpty;

  bool get isEditMode => editingArticle.value != null;

  List<String> get parsedTags => tagsCtrl.text
      .split(',')
      .map((t) => t.trim())
      .where((t) => t.isNotEmpty)
      .toList();

  // ── Lifecycle ─────────────────────────────────────────────────────────────
  @override
  void onInit() {
    super.onInit();
    titleCtrl.addListener(_sync);
    subtitleCtrl.addListener(_sync);
    contentCtrl.addListener(_sync);
  }

  void _sync() {
    update(); // toolbar aktif durumu için
    previewTitle.value = titleCtrl.text;
    previewSubtitle.value = subtitleCtrl.text;
    previewContent.value = contentCtrl.text;

    final words = contentCtrl.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
    wordCount.value = words;
    readingMinutes.value = words == 0 ? 0 : (words / 200).ceil();
  }

  /// Düzenleme modunda editörü doldur
  void initForEdit(ArticleModel article) {
    editingArticle.value = article;
    titleCtrl.text = article.title;
    subtitleCtrl.text = article.subtitle ?? '';
    contentCtrl.text = article.content;
    tagsCtrl.text = article.tags.map((t) => t.name).join(', ');
    coverImageUrl.value = article.coverImageUrl;
    _sync();
  }

  /// Yeni yazı moduna sıfırla
  void reset() {
    editingArticle.value = null;
    titleCtrl.clear();
    subtitleCtrl.clear();
    contentCtrl.clear();
    tagsCtrl.clear();
    coverImageUrl.value = null;
    wordCount.value = 0;
    readingMinutes.value = 0;
    previewTitle.value = '';
    previewSubtitle.value = '';
    previewContent.value = '';
  }

  // ── Markdown yardımcılar ──────────────────────────────────────────────────

  /// **bold**, _italic_, `code` gibi inline sarmalamalar
  void insertInline(String before, String after, {String placeholder = ''}) {
    final sel = contentCtrl.selection;
    final text = contentCtrl.text;
    final hasSelection = sel.isValid && !sel.isCollapsed;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final selected = hasSelection ? text.substring(start, end) : placeholder;
    final inserted = '$before$selected$after';
    
    final newText = text.replaceRange(start, end, inserted);
    final TextSelection newSelection;
    if (hasSelection) {
      // Eğer seçili metin varsa, imleci sarmalamanın en sonuna koy (örn: **metin**|)
      newSelection = TextSelection.collapsed(offset: start + inserted.length);
    } else {
      // Yer tutucu metni seçili yap ki kullanıcı yazmaya başlayınca otomatik silinip yerine yazılsın
      newSelection = TextSelection(
        baseOffset: start + before.length,
        extentOffset: start + before.length + selected.length,
      );
    }

    contentCtrl.value = TextEditingValue(
      text: newText,
      selection: newSelection,
    );
  }

  /// > alıntı, ## başlık gibi satır başı bloklar
  void insertLineBlock(String prefix, {String placeholder = ''}) {
    final sel = contentCtrl.selection;
    final text = contentCtrl.text;
    final start = sel.isValid ? sel.start : text.length;
    final needsNewLine = start > 0 && !text.substring(0, start).endsWith('\n');
    
    final hasSelection = sel.isValid && !sel.isCollapsed;
    final end = sel.isValid ? sel.end : text.length;
    final selected = hasSelection ? text.substring(start, end) : placeholder;
    
    final inserted = '${needsNewLine ? '\n' : ''}$prefix$selected';
    final newText = text.replaceRange(start, end, inserted);
    
    final TextSelection newSelection;
    if (hasSelection) {
      newSelection = TextSelection.collapsed(offset: start + inserted.length);
    } else {
      final prefixOffset = needsNewLine ? 1 : 0;
      newSelection = TextSelection(
        baseOffset: start + prefixOffset + prefix.length,
        extentOffset: start + prefixOffset + prefix.length + selected.length,
      );
    }

    contentCtrl.value = TextEditingValue(
      text: newText,
      selection: newSelection,
    );
  }

  /// Görsel gibi çift satır aralıklı bloklar
  void insertBlock(String block) {
    final sel = contentCtrl.selection;
    final text = contentCtrl.text;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final before = start > 0 && !text.substring(0, start).endsWith('\n\n')
        ? '\n\n'
        : '';
    final after = end < text.length && !text.substring(end).startsWith('\n')
        ? '\n\n'
        : '\n';
    contentCtrl.value = TextEditingValue(
      text: text.replaceRange(start, end, '$before$block$after'),
      selection: TextSelection.collapsed(
        offset: start + before.length + block.length + after.length,
      ),
    );
  }

  // ── Görsel yükleme ────────────────────────────────────────────────────────

  /// İçeriğe görsel ekle (file picker → upload → markdown blok)
  Future<void> pickAndInsertImage() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      final bytes = file.bytes;
      if (bytes == null) return;

      isUploadingImage.value = true;
      final url = await _uploadBytes(bytes, file.name);
      if (url != null) {
        final alt = file.name
            .replaceAll(RegExp(r'\.[^.]+$'), '')
            .replaceAll('_', ' ');
        insertBlock('![$alt]($url)');
      } else {
        Get.snackbar('Yükleme başarısız', 'Görsel sunucuya yüklenemedi.');
      }
    } catch (e) {
      debugPrint('❌ pickAndInsertImage: $e');
      Get.snackbar('Hata', 'Görsel seçilemedi.');
    } finally {
      isUploadingImage.value = false;
    }
  }

  /// Kapak görseli seç ve yükle
  Future<void> pickCoverImage() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      final bytes = file.bytes;
      if (bytes == null) return;

      isUploadingImage.value = true;
      final url = await _uploadBytes(bytes, file.name);
      if (url != null) {
        coverImageUrl.value = url;
      } else {
        Get.snackbar('Yükleme başarısız', 'Kapak görseli yüklenemedi.');
      }
    } catch (e) {
      debugPrint('❌ pickCoverImage: $e');
      Get.snackbar('Hata', 'Görsel seçimi veya yüklemesi sırasında bir hata oluştu: $e');
    } finally {
      isUploadingImage.value = false;
    }
  }

  /// Baytları sunucuya yükle, URL döner
  /// Backend: POST /api/v1/upload  → {"success":true,"data":{"url":"..."}}
  /// app_config.dart'a ekle: static const upload = '/api/v1/upload';
  Future<String?> _uploadBytes(Uint8List bytes, String fileName) async {
    try {
      final formData = dio.FormData.fromMap({
        'file': dio.MultipartFile.fromBytes(bytes, filename: fileName),
      });
      final response = await _api.post(ApiEndpoints.upload, data: formData);
      final envelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
        response.data,
        (json) => json as Map<String, dynamic>,
      );
      if (envelope.success && envelope.data != null) {
        return envelope.data!['url'] as String?;
      }
    } catch (e) {
      debugPrint('❌ _uploadBytes: $e');
    }
    return null;
  }

  // ── Kaydet / Yayınla ──────────────────────────────────────────────────────
  Future<bool> saveDraft() async =>
      isEditMode ? _update(publish: false) : _create(publish: false);

  Future<bool> publish() async =>
      isEditMode ? _update(publish: true) : _create(publish: true);

  Future<bool> _create({required bool publish}) async {
    if (!Get.isRegistered<ArticleController>()) return false;
    return Get.find<ArticleController>().createArticle(
      title: titleCtrl.text.trim(),
      subtitle: subtitleCtrl.text.trim().isEmpty
          ? null
          : subtitleCtrl.text.trim(),
      content: contentCtrl.text.trim(),
      coverImageUrl: coverImageUrl.value,
      tagNames: parsedTags,
      publish: publish,
    );
  }

  Future<bool> _update({required bool publish}) async {
    final article = editingArticle.value;
    if (article == null || !Get.isRegistered<ArticleController>()) {
      return false;
    }
    return Get.find<ArticleController>().updateArticle(
      id: article.id,
      title: titleCtrl.text.trim(),
      subtitle: subtitleCtrl.text.trim().isEmpty
          ? null
          : subtitleCtrl.text.trim(),
      content: contentCtrl.text.trim(),
      coverImageUrl: coverImageUrl.value,
      tagNames: parsedTags,
      publish: publish,
    );
  }

  // ── AI Assistant Helper Methods ───────────────────────────────────────────

  /// US-029: Makale içeriğine göre otomatik en fazla 160 karakterlik özet/alt başlık üretir
  Future<String?> generateSubtitleFromAi(String contentText) async {
    if (contentText.trim().isEmpty) {
      Get.snackbar('Uyarı', 'Lütfen önce makale içeriğini doldurun.');
      return null;
    }

    try {
      isAiLoading.value = true;
      final response = await _api.post(ApiEndpoints.aiAssist, data: {
        'action': 'summarize_subtitle',
        'text': contentText,
      });

      final envelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
        response.data,
        (json) => json as Map<String, dynamic>,
      );

      if (envelope.success && envelope.data != null) {
        return envelope.data!['result'] as String? ?? '';
      } else {
        Get.snackbar(
          'Hata',
          envelope.error?.message ?? 'Özet üretilemedi.',
          backgroundColor: Colors.red.withValues(alpha: 0.1),
          colorText: Colors.red,
        );
      }
    } catch (e) {
      debugPrint('❌ generateSubtitleFromAi error: $e');
      Get.snackbar(
        'Hata',
        'Özet üretilirken bir hata oluştu.',
        backgroundColor: Colors.red.withValues(alpha: 0.1),
        colorText: Colors.red,
      );
    } finally {
      isAiLoading.value = false;
    }
    return null;
  }

  /// Editördeki seçili metni al
  String getSelectedText() {
    final sel = contentCtrl.selection;
    final text = contentCtrl.text;
    if (sel.isValid && !sel.isCollapsed) {
      return text.substring(sel.start, sel.end);
    }
    return '';
  }

  /// Editördeki seçili metni (veya imleç konumunu) yeni metinle değiştir
  void replaceSelectedText(String newText) {
    final sel = contentCtrl.selection;
    final text = contentCtrl.text;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    
    contentCtrl.value = TextEditingValue(
      text: text.replaceRange(start, end, newText),
      selection: TextSelection.collapsed(offset: start + newText.length),
    );
    _sync();
  }

  /// Editördeki seçimi AI girdisine yükler
  void loadSelectionToAi() {
    final selectionText = getSelectedText();
    if (selectionText.isNotEmpty) {
      aiInputCtrl.text = selectionText;
    } else {
      if (selectedAiAction.value == 'suggest_title') {
        aiInputCtrl.text = contentCtrl.text;
      } else {
        aiInputCtrl.text = '';
        Get.snackbar(
          'Bilgi',
          'Editörde herhangi bir metin seçilmedi. Tüm içeriği analiz etmek için metin seçebilir veya buraya yazabilirsiniz.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    }
  }

  /// Gemini destekli backend endpointini çağırır
  Future<void> runAiAssist() async {
    final inputText = aiInputCtrl.text.trim();
    if (inputText.isEmpty) {
      Get.snackbar('Uyarı', 'Lütfen AI için bir metin girin veya editörden metin seçin.');
      return;
    }

    try {
      isAiLoading.value = true;
      aiResult.value = '';

      final requestData = {
        'action': selectedAiAction.value,
        'text': inputText,
        if (selectedAiAction.value == 'change_tone') 'tone': selectedAiTone.value,
      };

      final response = await _api.post(ApiEndpoints.aiAssist, data: requestData);
      final envelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
        response.data,
        (json) => json as Map<String, dynamic>,
      );

      if (envelope.success && envelope.data != null) {
        aiResult.value = envelope.data!['result'] as String? ?? '';
      } else {
        Get.snackbar(
          'Hata',
          envelope.error?.message ?? 'AI işlemi gerçekleştirilemedi.',
          backgroundColor: Colors.red.withValues(alpha: 0.1),
          colorText: Colors.red,
        );
      }
    } catch (e) {
      debugPrint('❌ runAiAssist error: $e');
      Get.snackbar(
        'Hata',
        'Bir ağ veya servis hatası oluştu.',
        backgroundColor: Colors.red.withValues(alpha: 0.1),
        colorText: Colors.red,
      );
    } finally {
      isAiLoading.value = false;
    }
  }

  @override
  void onClose() {
    titleCtrl.removeListener(_sync);
    subtitleCtrl.removeListener(_sync);
    contentCtrl.removeListener(_sync);
    titleCtrl.dispose();
    subtitleCtrl.dispose();
    contentCtrl.dispose();
    tagsCtrl.dispose();
    aiInputCtrl.dispose();
    super.onClose();
  }
}
