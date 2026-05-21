// ============================================================================
// EDITOR VIEW
// ============================================================================
// Dosya: features/editor/views/editor_view.dart
//
// • EditorController üzerinden çalışır (artık kendi local ctrl'ı YOK)
// • Sekmeli düzen: Düzenle | Önizle
// • Markdown canlı önizleme (flutter_markdown)
// • Kapak görseli yükleme (image_picker → binary upload)
// • Yeni yazı + düzenleme (initForEdit ile)
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import '../../../core/widgets/app_colors_ext.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../articles/views/article_detail_view.dart';
import '../../articles/controllers/article_controller.dart';
import '../controllers/editor_controller.dart';

class EditorView extends StatefulWidget {
  const EditorView({super.key});

  @override
  State<EditorView> createState() => _EditorViewState();
}

class _EditorViewState extends State<EditorView>
    with SingleTickerProviderStateMixin {
  late final EditorController _ctrl;
  late final TabController _tabCtrl;
  final _auth = Get.find<AuthController>();

  @override
  void initState() {
    super.initState();
    // EditorController zaten put edilmişse bul, yoksa oluştur
    _ctrl = Get.isRegistered<EditorController>()
        ? Get.find<EditorController>()
        : Get.put(EditorController());

    _tabCtrl = TabController(length: 2, vsync: this);
    _tabCtrl.addListener(() {
      _ctrl.activeTab.value = _tabCtrl.index;
    });
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  // ── Eylemler ──────────────────────────────────────────────────────────────

  Future<void> _saveDraft() async {
    if (!_validateBeforeSave()) return;
    final ok = await _ctrl.saveDraft();
    if (ok && mounted) {
      Get.snackbar('Taslak', 'Taslak kaydedildi.');
    }
  }

  Future<void> _publish() async {
    if (!_validateBeforeSave(forPublish: true)) return;
    final ok = await _ctrl.publish();
    if (!ok || !mounted) return;

    Get.snackbar('Yayınlandı', 'Yazın okuyucularla buluştu.');
    final created =
        Get.find<ArticleController>().lastCreatedArticle.value ??
        _ctrl.editingArticle.value;
    // Editörü sıfırla ve git
    _ctrl.reset();
    if (created != null) {
      Get.off(() => ArticleDetailView(article: created));
    } else {
      Get.offNamed('/profile');
    }
  }

  bool _validateBeforeSave({bool forPublish = false}) {
    if (_ctrl.titleCtrl.text.trim().isEmpty) {
      Get.snackbar('Başlık gerekli', 'Yazını kaydetmek için bir başlık gir.');
      return false;
    }
    if (_ctrl.contentCtrl.text.trim().isEmpty) {
      Get.snackbar('İçerik gerekli', 'Yazını kaydetmek için içerik gir.');
      return false;
    }
    if (_ctrl.hasTooManyTags) {
      Get.snackbar(
        'Etiket limiti aşıldı',
        'En fazla 5 etiket kullanabilirsin.',
      );
      return false;
    }
    if (forPublish) {
      final titleLength = _ctrl.titleCtrl.text.trim().length;
      if (titleLength < 10 || titleLength > 100) {
        Get.snackbar(
          'Başlık uzunluğu hatası',
          'Yayınlamak için başlık 10-100 karakter arasında olmalıdır.',
        );
        return false;
      }
    }
    return true;
  }

  // ── Araç çubuğu ──────────────────────────────────────────────────────────

  Widget _toolbar(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.appColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Obx(() {
          final uploading = _ctrl.isUploadingImage.value;
          return Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _ToolBtn(
                icon: Icons.format_bold,
                label: 'Kalın',
                onPressed: () =>
                    _ctrl.insertInline('**', '**', placeholder: 'kalın metin'),
              ),
              _ToolBtn(
                icon: Icons.format_italic,
                label: 'İtalik',
                onPressed: () =>
                    _ctrl.insertInline('_', '_', placeholder: 'italik metin'),
              ),
              _ToolBtn(
                icon: Icons.format_strikethrough,
                label: 'Üstü çizili',
                onPressed: () =>
                    _ctrl.insertInline('~~', '~~', placeholder: 'üstü çizili'),
              ),
              _ToolBtn(
                icon: Icons.format_size,
                label: 'H1',
                onPressed: () =>
                    _ctrl.insertLineBlock('# ', placeholder: 'başlık'),
              ),
              _ToolBtn(
                icon: Icons.title,
                label: 'H2',
                onPressed: () =>
                    _ctrl.insertLineBlock('## ', placeholder: 'başlık'),
              ),
              _ToolBtn(
                icon: Icons.format_quote,
                label: 'Alıntı',
                onPressed: () =>
                    _ctrl.insertLineBlock('> ', placeholder: 'alıntı'),
              ),
              _ToolBtn(
                icon: Icons.code,
                label: 'Kod',
                onPressed: () =>
                    _ctrl.insertInline('`', '`', placeholder: 'kod'),
              ),
              _ToolBtn(
                icon: Icons.data_object,
                label: 'Kod bloğu',
                onPressed: () => _ctrl.insertBlock('```\nkod\n```'),
              ),
              _ToolBtn(
                icon: Icons.link,
                label: 'Bağlantı',
                onPressed: () => _showLinkDialog(context),
              ),
              _ToolBtn(
                icon: uploading ? Icons.hourglass_top : Icons.image_outlined,
                label: uploading ? 'Yükleniyor…' : 'Görsel',
                onPressed: uploading ? null : _ctrl.pickAndInsertImage,
              ),
            ],
          );
        }),
      ),
    );
  }

  // ── Kapak görseli alanı ───────────────────────────────────────────────────

  Widget _coverImageSection(BuildContext context) {
    return Obx(() {
      final url = _ctrl.coverImageUrl.value;
      final uploading = _ctrl.isUploadingImage.value;

      return GestureDetector(
        onTap: uploading ? null : _ctrl.pickCoverImage,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 160,
          decoration: BoxDecoration(
            color: context.appColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: context.appColors.border,
              style: url == null ? BorderStyle.solid : BorderStyle.none,
            ),
            image: url != null
                ? DecorationImage(image: NetworkImage(url), fit: BoxFit.cover)
                : null,
          ),
          child: uploading
              ? const Center(child: CircularProgressIndicator())
              : url == null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 40,
                      color: context.appColors.textSub,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Kapak görseli ekle',
                      style: TextStyle(color: context.appColors.textSub),
                    ),
                  ],
                )
              : Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: CircleAvatar(
                      backgroundColor: Colors.black54,
                      radius: 16,
                      child: IconButton(
                        icon: const Icon(
                          Icons.close,
                          size: 16,
                          color: Colors.white,
                        ),
                        onPressed: () => _ctrl.coverImageUrl.value = null,
                        padding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ),
        ),
      );
    });
  }

  // ── Bağlantı ekle dialogu ─────────────────────────────────────────────────

  Future<void> _showLinkDialog(BuildContext context) async {
    final textCtrl = TextEditingController();
    final urlCtrl = TextEditingController(text: 'https://');

    final result = await showDialog<(String, String)>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bağlantı ekle'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: textCtrl,
              decoration: const InputDecoration(labelText: 'Bağlantı metni'),
              autofocus: true,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: urlCtrl,
              decoration: const InputDecoration(labelText: 'URL'),
              keyboardType: TextInputType.url,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () {
              final t = textCtrl.text.trim();
              final u = urlCtrl.text.trim();
              if (t.isEmpty || u.isEmpty) return;
              Navigator.pop(ctx, (t, u));
            },
            child: const Text('Ekle'),
          ),
        ],
      ),
    );

    if (result != null) {
      _ctrl.insertInline('', '', placeholder: '[${result.$1}](${result.$2})');
      // Daha doğrusu:
      _ctrl.insertBlock('[${result.$1}](${result.$2})');
    }
  }

  // US-029: AI ile otomatik en fazla 160 karakterlik özet / alt başlık oluşturma dialogu
  Future<void> _showAiSubtitleDialog(BuildContext context) async {
    final articleContent = _ctrl.contentCtrl.text.trim();
    if (articleContent.isEmpty) {
      Get.snackbar('Uyarı', 'Lütfen önce makale içeriğini yazın.');
      return;
    }

    final suggested = await _ctrl.generateSubtitleFromAi(articleContent);
    if (suggested == null || !context.mounted) return;

    final editCtrl = TextEditingController(text: suggested);
    final charCount = suggested.length.obs;

    editCtrl.addListener(() {
      charCount.value = editCtrl.text.length;
    });

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome, color: Colors.deepPurple),
            SizedBox(width: 8),
            Text('AI Alt Başlık Önerisi'),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Makalenizin içeriği analiz edildi ve en fazla 160 karakter olacak şekilde aşağıdaki özet üretildi. Onaylamadan önce dilediğiniz gibi düzenleyebilirsiniz:',
                style: TextStyle(fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: editCtrl,
                maxLines: 3,
                maxLength: 200,
                style: const TextStyle(fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Alt Başlık / Kısa Özet',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Obx(() {
                final count = charCount.value;
                final isOverLimit = count > 160;
                return Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '$count / 160 karakter',
                    style: TextStyle(
                      fontSize: 12,
                      color: isOverLimit ? Colors.red : Colors.grey,
                      fontWeight: isOverLimit
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Vazgeç'),
          ),
          Obx(() {
            final over = charCount.value > 160;
            return FilledButton(
              onPressed: over
                  ? null
                  : () {
                      _ctrl.subtitleCtrl.text = editCtrl.text.trim();
                      Navigator.pop(ctx);
                      Get.snackbar(
                        'Başarılı',
                        'Özet alt başlık olarak uygulandı!',
                      );
                    },
              style: FilledButton.styleFrom(backgroundColor: Colors.deepPurple),
              child: const Text('Onayla ve Uygula'),
            );
          }),
        ],
      ),
    );
  }

  // ── İçerik: Düzenleme sekmesi ─────────────────────────────────────────────

  Widget _editTab(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        _coverImageSection(context),
        const SizedBox(height: 16),

        // Başlık
        TextField(
          controller: _ctrl.titleCtrl,
          style: Theme.of(context).textTheme.headlineMedium,
          decoration: const InputDecoration(
            hintText: 'Başlık',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
        ),

        // Alt başlık (US-029: Otomatik Özet & Subtitle Üretimi)
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: TextField(
                controller: _ctrl.subtitleCtrl,
                style: Theme.of(context).textTheme.titleMedium,
                decoration: const InputDecoration(
                  hintText: 'Kısa özet / Alt başlık (isteğe bağlı)',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            Obx(() {
              final loading = _ctrl.isAiLoading.value;
              return TextButton.icon(
                onPressed: loading
                    ? null
                    : () => _showAiSubtitleDialog(context),
                icon: loading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.deepPurple,
                        ),
                      )
                    : const Icon(
                        Icons.auto_awesome,
                        size: 16,
                        color: Colors.deepPurple,
                      ),
                label: const Text(
                  'AI ile Özetle',
                  style: TextStyle(
                    color: Colors.deepPurple,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              );
            }),
          ],
        ),

        const SizedBox(height: 12),
        _toolbar(context),
        const SizedBox(height: 16),

        // İçerik
        TextField(
          controller: _ctrl.contentCtrl,
          minLines: 14,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontFamily: 'monospace'),
          decoration: const InputDecoration(
            hintText: 'Markdown ile yazmaya başla…',
          ),
        ),

        const SizedBox(height: 16),

        // Etiketler
        TextField(
          controller: _ctrl.tagsCtrl,
          decoration: InputDecoration(
            labelText: 'Etiketler',
            hintText: 'flutter, dart, backend',
            prefixIcon: const Icon(Icons.tag_outlined),
            helperText: 'En fazla 5 etiket. Virgülle ayırın.',
          ),
        ),
        if (_ctrl.hasTooManyTags)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'En fazla 5 etiket girebilirsin.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12,
              ),
            ),
          ),

        const SizedBox(height: 16),
        Obx(() {
          final last = _ctrl.lastAutosaveAt.value;
          final statusText = last == null
              ? 'Otomatik taslak kaydetme aktif.'
              : 'Son otomatik kayıt: ${last.toLocal().toIso8601String().split('T').last.split('.').first}';
          return Align(
            alignment: Alignment.centerRight,
            child: Text(
              statusText,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: context.appColors.textSub),
            ),
          );
        }),

        const SizedBox(height: 24),

        // Meta bilgi
        Obx(
          () => Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${_ctrl.wordCount.value} kelime • ${_ctrl.readingMinutes.value} dk okuma',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: context.appColors.textSub),
            ),
          ),
        ),
      ],
    );
  }

  // ── İçerik: Önizleme sekmesi ──────────────────────────────────────────────

  Widget _previewTab(BuildContext context) {
    return Obx(() {
      final title = _ctrl.previewTitle.value;
      final subtitle = _ctrl.previewSubtitle.value;
      final content = _ctrl.previewContent.value;
      final cover = _ctrl.coverImageUrl.value;

      if (title.isEmpty && content.isEmpty) {
        return const Center(
          child: Text('Önizlenecek içerik yok.\nDüzenleme sekmesine geç.'),
        );
      }

      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
        children: [
          if (cover != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                cover,
                height: 220,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 24),
          ],
          if (title.isNotEmpty) ...[
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
          ],
          if (subtitle.isNotEmpty) ...[
            Text(
              subtitle,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: context.appColors.textSub,
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (title.isNotEmpty || subtitle.isNotEmpty)
            Divider(color: context.appColors.border),
          const SizedBox(height: 16),

          // Markdown render — Bold/İtalik/Başlık/Alıntı/Kod görünür
          MarkdownBody(
            data: content.isEmpty ? '_İçerik henüz yok…_' : content,
            selectable: true,
            styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context))
                .copyWith(
                  p: Theme.of(context).textTheme.bodyMedium,
                  strong: const TextStyle(fontWeight: FontWeight.bold),
                  em: const TextStyle(fontStyle: FontStyle.italic),
                  h1: Theme.of(context).textTheme.headlineLarge,
                  h2: Theme.of(context).textTheme.headlineMedium,
                  h3: Theme.of(context).textTheme.headlineSmall,
                  blockquoteDecoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(
                        color: Theme.of(context).colorScheme.primary,
                        width: 4,
                      ),
                    ),
                    color: context.appColors.surface,
                  ),
                  code: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    backgroundColor: context.appColors.surface,
                  ),
                  codeblockDecoration: BoxDecoration(
                    color: context.appColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: context.appColors.border),
                  ),
                ),
          ),
        ],
      );
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (!_auth.isAuthenticated.value) {
        return Scaffold(
          appBar: AppBar(title: const Text('Giriş gerekli')),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Yazı yayınlamak için hesabınızla giriş yapmanız gerekiyor.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => Get.toNamed('/login'),
                    child: const Text('Giriş Yap'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => Get.toNamed('/register'),
                    child: const Text('Kayıt Ol'),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      return GetBuilder<EditorController>(
        builder: (ctrl) => Scaffold(
          appBar: AppBar(
            title: Obx(
              () => Text(ctrl.isEditMode ? 'Yazıyı Düzenle' : 'Yeni Yazı'),
            ),
            bottom: TabBar(
              controller: _tabCtrl,
              tabs: const [
                Tab(icon: Icon(Icons.edit_outlined), text: 'Düzenle'),
                Tab(icon: Icon(Icons.preview_outlined), text: 'Önizle'),
              ],
            ),
            actions: [
              // AI Asistanı Aç/Kapat
              Obx(
                () => IconButton(
                  icon: Icon(
                    ctrl.isAiPanelOpen.value
                        ? Icons.auto_awesome
                        : Icons.auto_awesome_outlined,
                    color: ctrl.isAiPanelOpen.value ? Colors.deepPurple : null,
                  ),
                  tooltip: 'AI Yazı Asistanı',
                  onPressed: () {
                    ctrl.isAiPanelOpen.value = !ctrl.isAiPanelOpen.value;
                    if (ctrl.isAiPanelOpen.value) {
                      ctrl.loadSelectionToAi();
                    }
                  },
                ),
              ),
              // Taslak kaydet
              IconButton(
                icon: const Icon(Icons.save_outlined),
                tooltip: 'Taslak kaydet',
                onPressed: ctrl.canSave ? _saveDraft : null,
              ),
              // Yayınla
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Obx(
                  () => _ctrl.isLoading.value
                      ? const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : FilledButton.icon(
                          onPressed: ctrl.canSave ? _publish : null,
                          icon: const Icon(Icons.publish_outlined, size: 18),
                          label: Text(ctrl.isEditMode ? 'Güncelle' : 'Yayınla'),
                        ),
                ),
              ),
            ],
          ),
          body: Obx(() {
            final isPanelOpen = ctrl.isAiPanelOpen.value;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: TabBarView(
                        controller: _tabCtrl,
                        children: [_editTab(context), _previewTab(context)],
                      ),
                    ),
                  ),
                ),
                if (isPanelOpen)
                  Container(
                    width: 380,
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(
                          color: context.appColors.border,
                          width: 1,
                        ),
                      ),
                      color: context.appColors.surface,
                    ),
                    child: _buildAiPanel(context),
                  ),
              ],
            );
          }),
        ),
      );
    });
  }

  // ── AI Asistan Paneli Tasarımı ─────────────────────────────────────────────
  Widget _buildAiPanel(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [Colors.deepPurple, Colors.blueAccent],
                    ).createShader(bounds),
                    child: const Icon(
                      Icons.auto_awesome,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'AI Yazı Asistanı',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                onPressed: () => _ctrl.isAiPanelOpen.value = false,
              ),
            ],
          ),
          const Divider(),
          const SizedBox(height: 12),

          // Main Scrollable Area
          Expanded(
            child: ListView(
              children: [
                // Metin Giriş Alanı
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Analiz Edilecek Metin',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: context.appColors.textSub,
                        fontSize: 13,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _ctrl.loadSelectionToAi,
                      icon: const Icon(Icons.content_paste, size: 12),
                      label: const Text(
                        'Seçileni Çek',
                        style: TextStyle(fontSize: 11),
                      ),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                TextField(
                  controller: _ctrl.aiInputCtrl,
                  minLines: 4,
                  maxLines: 8,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Editörden metin seçin veya buraya yazın...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Aksiyon Seçimi
                Text(
                  'Yapılacak İşlem',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: context.appColors.textSub,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                Obx(
                  () => DropdownButtonFormField<String>(
                    initialValue: _ctrl.selectedAiAction.value,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                    ),
                    style: TextStyle(
                      color: Theme.of(context).textTheme.bodyMedium?.color,
                      fontSize: 13,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'suggest_title',
                        child: Text('Başlık Öner'),
                      ),
                      DropdownMenuItem(
                        value: 'continue_writing',
                        child: Text('Devamını Yaz'),
                      ),
                      DropdownMenuItem(
                        value: 'shorten',
                        child: Text('Metni Kısalt'),
                      ),
                      DropdownMenuItem(
                        value: 'change_tone',
                        child: Text('Tonunu Değiştir'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        _ctrl.selectedAiAction.value = val;
                        if (val == 'suggest_title' &&
                            _ctrl.aiInputCtrl.text.isEmpty) {
                          _ctrl.aiInputCtrl.text = _ctrl.contentCtrl.text;
                        }
                      }
                    },
                  ),
                ),
                const SizedBox(height: 16),

                // Ton Seçimi
                Obx(() {
                  if (_ctrl.selectedAiAction.value != 'change_tone') {
                    return const SizedBox.shrink();
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hedef Ton',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: context.appColors.textSub,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: _ctrl.selectedAiTone.value,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                          ),
                        ),
                        style: TextStyle(
                          color: Theme.of(context).textTheme.bodyMedium?.color,
                          fontSize: 13,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'professional',
                            child: Text('Profesyonel & Resmi'),
                          ),
                          DropdownMenuItem(
                            value: 'casual',
                            child: Text('Samimi & Günlük'),
                          ),
                          DropdownMenuItem(
                            value: 'exciting',
                            child: Text('Heyecan Verici & Enerjik'),
                          ),
                          DropdownMenuItem(
                            value: 'empathetic',
                            child: Text('Empatik & Anlayışlı'),
                          ),
                          DropdownMenuItem(
                            value: 'academic',
                            child: Text('Akademik & Bilimsel'),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) _ctrl.selectedAiTone.value = val;
                        },
                      ),
                      const SizedBox(height: 16),
                    ],
                  );
                }),

                // Çalıştır Butonu
                Obx(() {
                  final loading = _ctrl.isAiLoading.value;
                  return SizedBox(
                    width: double.infinity,
                    height: 40,
                    child: FilledButton.icon(
                      onPressed: loading ? null : _ctrl.runAiAssist,
                      icon: loading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.auto_awesome, size: 16),
                      label: Text(
                        loading ? 'Üretiliyor...' : 'Yazı Asistanını Çalıştır',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.deepPurple,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 20),

                // Sonuç Alanı
                Obx(() {
                  final result = _ctrl.aiResult.value;
                  if (result.isEmpty) return const SizedBox.shrink();

                  final isTitleAction =
                      _ctrl.selectedAiAction.value == 'suggest_title';

                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.deepPurple.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.deepPurple.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.wb_incandescent_outlined,
                              size: 16,
                              color: Colors.deepPurple,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isTitleAction
                                  ? 'Önerilen Başlıklar'
                                  : 'AI Önerisi',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.deepPurple,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        if (isTitleAction) ...[
                          const Text(
                            'Uygulamak istediğiniz başlığa tıklayın:',
                            style: TextStyle(
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ...result
                              .split('\n')
                              .map((l) => l.trim())
                              .where((l) => l.isNotEmpty)
                              .map((l) {
                                final cleanTitle = l
                                    .replaceFirst(
                                      RegExp(r'^\d+[\.\-\)\s]+'),
                                      '',
                                    )
                                    .trim();
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: InkWell(
                                    onTap: () {
                                      _ctrl.titleCtrl.text = cleanTitle;
                                      Get.snackbar(
                                        'Başarılı',
                                        'Başlık uygulandı!',
                                      );
                                    },
                                    borderRadius: BorderRadius.circular(6),
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: Colors.grey.shade300,
                                        ),
                                      ),
                                      child: Text(
                                        cleanTitle,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                        ] else ...[
                          Text(
                            result,
                            style: const TextStyle(fontSize: 12, height: 1.4),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              OutlinedButton(
                                onPressed: () {
                                  _ctrl.aiResult.value = '';
                                },
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  foregroundColor: Colors.red,
                                  side: const BorderSide(color: Colors.red),
                                ),
                                child: const Text('Reddet'),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: () {
                                  _ctrl.replaceSelectedText(result);
                                  _ctrl.aiResult.value = '';
                                  Get.snackbar(
                                    'Başarılı',
                                    'Metin editöre uygulandı!',
                                  );
                                },
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  backgroundColor: Colors.green,
                                ),
                                child: const Text('Kabul Et'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Araç çubuğu butonu ────────────────────────────────────────────────────

class _ToolBtn extends StatelessWidget {
  const _ToolBtn({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: OutlinedButton.icon(
        icon: Icon(icon, size: 16),
        label: Text(label),
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
