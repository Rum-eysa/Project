// ============================================================================
// ARTICLE DETAIL VIEW — Makale okuma ekranı
// ============================================================================
// Dosya: features/article/views/article_detail_view.dart
//
// US-009 Okuma Süresi Tahmini
// US-014 Makale Beğenme (Clap) — tek alkış / geri al
// US-015 Yorum Yazma
// US-016 Yazar Takibi
// US-018 Okuma Listesine Kaydetme
// US-023 Premium İçerik Kilidi (paywall)
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import '../controllers/article_controller.dart';
import '../../home/models/article_model.dart';
import '../../../core/widgets/shared_widgets.dart';
import '../../../core/widgets/app_colors_ext.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../editor/controllers/editor_controller.dart';
import 'comments_sheet.dart';
import '../../moderation/controllers/moderation_controller.dart';

class ArticleDetailView extends StatefulWidget {
  const ArticleDetailView({super.key, required this.article});
  final ArticleModel article;

  @override
  State<ArticleDetailView> createState() => _ArticleDetailViewState();
}

class _ArticleDetailViewState extends State<ArticleDetailView> {
  final _scrollCtrl = ScrollController();

  late ArticleModel _article;
  bool _isFollowing = false;
  bool _isBookmarked = false;
  int _clapCount = 0;
  int _myClaps = 0;

  // YENİ: içerik yüklenme durumu
  bool _isContentLoading = false;
  String? _contentError;

  @override
  void initState() {
    super.initState();
    _article = widget.article;
    _syncArticleState(_article);
    _loadFullArticle();
  }

  void _syncArticleState(ArticleModel article) {
    _clapCount = article.clapCount;
    _myClaps = article.isClapped ? 1 : 0;
    _isBookmarked = article.isBookmarked;
  }

  Future<void> _loadFullArticle() async {
    if (!Get.isRegistered<ArticleController>()) {
      debugPrint('⚠️ ArticleController kayıtlı değil!');
      return;
    }

    // İçerik zaten varsa yükleme göstergesini gösterme
    if (_article.content.trim().isEmpty) {
      setState(() {
        _isContentLoading = true;
        _contentError = null;
      });
    }

    try {
      final article = await Get.find<ArticleController>().fetchArticleById(
        _article.id,
        showError: false,
      );

      if (!mounted) return;

      if (article == null) {
        // API null döndürdü — mevcut içeriği koru, hata göster
        setState(() {
          _isContentLoading = false;
          if (_article.content.trim().isEmpty) {
            _contentError = 'Makale içeriği yüklenemedi. Tekrar dene.';
          }
        });
        return;
      }

      debugPrint('📄 API content uzunluğu: ${article.content.length}');

      setState(() {
        _isContentLoading = false;
        _contentError = null;

        // FIX: API boş content dönerse eski içeriği koru
        if (article.content.trim().isEmpty &&
            _article.content.trim().isNotEmpty) {
          _article = article.copyWith(content: _article.content);
        } else {
          _article = article;
        }

        _syncArticleState(_article);
      });
    } catch (e) {
      debugPrint('❌ fetchArticleById hatası: $e');
      if (!mounted) return;
      setState(() {
        _isContentLoading = false;
        if (_article.content.trim().isEmpty) {
          _contentError = 'Bir hata oluştu. Lütfen tekrar dene.';
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _clap() {
    HapticFeedback.lightImpact();
    setState(() {
      final willClap = _myClaps == 0;
      _myClaps = willClap ? 1 : 0;
      _clapCount = (_clapCount + (willClap ? 1 : -1)).clamp(0, 1 << 31);
    });
  }

  void _toggleBookmark() {
    HapticFeedback.lightImpact();
    setState(() => _isBookmarked = !_isBookmarked);
  }

  Future<void> _toggleFollow() async {
    HapticFeedback.mediumImpact();
    final previous = _isFollowing;
    setState(() => _isFollowing = !_isFollowing);
    final success = await Get.find<ArticleController>().followAuthor(
      _article.author.id,
    );
    if (!success && mounted) {
      setState(() => _isFollowing = previous);
    }
  }

  Future<void> _shareArticle() async {
    final articlePath = '/article/${_article.id}';
    await Clipboard.setData(ClipboardData(text: articlePath));
    if (!mounted) return;
    Get.snackbar('Bağlantı kopyalandı', articlePath);
  }

  void _editArticle() {
    Get.back(); // alt menüyü kapat
    final editorCtrl = Get.put(EditorController());
    editorCtrl.initForEdit(_article);
    Get.toNamed('/editor');
  }

  void _showReportDialog() {
    final reasonCtrl = TextEditingController();
    Get.dialog(
      AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.report_problem_outlined, color: Colors.red),
            SizedBox(width: 8),
            Text('İçeriği Rapor Et'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Bu içeriğin topluluk kurallarımızı ihlal ettiğini düşünüyorsanız, lütfen gerekçenizi belirtin. Yönetici ekibimiz inceleyecektir.',
              style: TextStyle(fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                hintText: 'Raporlama nedeninizi giriniz...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('İptal')),
          ElevatedButton(
            onPressed: () async {
              if (reasonCtrl.text.trim().isEmpty) {
                Get.snackbar('Hata', 'Lütfen bir raporlama gerekçesi giriniz.');
                return;
              }
              Get.back();
              final modCtrl = Get.isRegistered<ModerationController>()
                  ? Get.find<ModerationController>()
                  : Get.put(ModerationController());
              await modCtrl.reportArticle(_article.id, reasonCtrl.text);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Rapor Et'),
          ),
        ],
      ),
    );
  }

  void _showMoreActions() {
    final isAuthor =
        Get.isRegistered<AuthController>() &&
        Get.find<AuthController>().currentUser.value?.id == _article.author.id;

    Get.bottomSheet(
      SafeArea(
        child: Material(
          color: context.theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isAuthor)
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Düzenle'),
                  onTap: _editArticle,
                ),
              ListTile(
                leading: const Icon(Icons.link_rounded),
                title: const Text('Bağlantıyı kopyala'),
                onTap: () {
                  Get.back();
                  _shareArticle();
                },
              ),
              ListTile(
                leading: const Icon(Icons.bookmark_border_rounded),
                title: Text(_isBookmarked ? 'Kayıtlardan çıkar' : 'Kaydet'),
                onTap: () {
                  Get.back();
                  _toggleBookmark();
                },
              ),
              if (!isAuthor)
                ListTile(
                  leading: const Icon(Icons.report_outlined, color: Colors.red),
                  title: const Text(
                    'İçeriği Rapor Et',
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Get.back();
                    _showReportDialog();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final article = _article;

    return Scaffold(
      body: CustomScrollView(
        controller: _scrollCtrl,
        slivers: [
          // ── App bar ───────────────────────────────────────────────────────
          SliverAppBar(
            floating: true,
            snap: true,
            actions: [
              BookmarkButton(
                isBookmarked: _isBookmarked,
                onTap: _toggleBookmark,
              ),
              IconButton(
                icon: const Icon(Icons.more_horiz, size: 20),
                onPressed: _showMoreActions,
              ),
              const SizedBox(width: 4),
            ],
          ),

          // ── Makale içeriği ────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),

                  // Başlık
                  Text(
                    article.title,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 12),

                  // Subtitle
                  Text(
                    article.subtitle ?? '',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 16,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Yazar satırı — US-016
                  _AuthorRow(
                    initials:
                        (article.author.displayName ?? article.author.username)
                            .substring(0, 1)
                            .toUpperCase(),
                    name: article.author.displayName ?? article.author.username,
                    minutes: article.readingTimeMinutes,
                    isFollowing: _isFollowing,
                    onFollow: _toggleFollow,
                  ),

                  const Divider(height: 32),

                  // Premium paywall — US-023
                  if (article.isMemberOnly) ...[
                    _PaywallBanner(
                      preview: article.content.isNotEmpty
                          ? article.content.substring(
                              0,
                              article.content.length > 200
                                  ? 200
                                  : article.content.length,
                            )
                          : 'Bu makalenin önizlemesi henüz yüklenemedi.',
                    ),
                    const SizedBox(height: 32),
                  ] else ...[
                    // ── İçerik alanı ─────────────────────────────────────
                    if (_isContentLoading)
                      // Yükleniyor göstergesi
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_contentError != null)
                      // Hata durumu — yeniden dene butonu
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 48),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: 40,
                                color: context.appColors.textSub,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _contentError!,
                                style: TextStyle(
                                  color: context.appColors.textSub,
                                  fontSize: 14,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              OutlinedButton.icon(
                                onPressed: _loadFullArticle,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Tekrar dene'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      // Makale gövdesi
                      ArticleContent(content: article.content),

                    const SizedBox(height: 40),

                    // Etiket
                    if (article.primaryTag != null)
                      TagChip(label: article.primaryTag!.name),

                    const SizedBox(height: 32),
                    const Divider(height: 1),
                    const SizedBox(height: 32),

                    // Clap alanı
                    _ClapArea(
                      clapCount: _clapCount,
                      myClaps: _myClaps,
                      onClap: _clap,
                    ),

                    const SizedBox(height: 20),
                    const Divider(height: 1),

                    // İlgili makaleler — US-034
                    _RelatedSection(currentArticleId: article.id),
                  ],

                  const SizedBox(height: 80),
                ],
              ),
            ),
          ),
        ],
      ),

      // ── Bottom bar — clap + comment + bookmark ───────────────────────────
      bottomNavigationBar: _ArticleBottomBar(
        clapCount: _clapCount,
        myClaps: _myClaps,
        isBookmarked: _isBookmarked,
        onClap: _clap,
        onComment: () => showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => CommentsSheet(articleId: article.id),
        ),
        onBookmark: _toggleBookmark,
        onShare: _shareArticle,
      ),
    );
  }
}

class ArticleContent extends StatelessWidget {
  const ArticleContent({super.key, required this.content});

  final String content;

  @override
  Widget build(BuildContext context) {
    final normalized = content.trim();
    if (normalized.isEmpty) {
      return Text(
        'Bu makalenin içeriği henüz yüklenemedi.',
        style: Theme.of(context).textTheme.bodyMedium,
      );
    }

    return MarkdownBody(
      data: normalized,
      selectable: true,
      styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        p: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.8),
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
          color: Theme.of(context).colorScheme.surface,
        ),
        code: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontFamily: 'monospace',
          backgroundColor: Theme.of(context).colorScheme.surface,
        ),
        codeblockDecoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.1),
          ),
        ),
      ),
      // ignore: deprecated_member_use
      imageBuilder: (uri, title, alt) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 24, top: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Image.network(
                    uri.toString(),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: Theme.of(context).colorScheme.surface,
                      alignment: Alignment.center,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Görsel yüklenemedi',
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (alt != null && alt.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      alt,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ── Author row ────────────────────────────────────────────────────────────────

class _AuthorRow extends StatelessWidget {
  const _AuthorRow({
    required this.initials,
    required this.name,
    required this.minutes,
    required this.isFollowing,
    required this.onFollow,
  });

  final String initials;
  final String name;
  final int minutes;
  final bool isFollowing;
  final VoidCallback onFollow;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AuthorAvatar(initials: initials, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: context.appColors.text,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  ReadingTimeBadge(minutes: minutes),
                  Text(
                    ' · ',
                    style: TextStyle(color: context.appColors.textHint),
                  ),
                  Text(
                    _formattedDate(),
                    style: TextStyle(
                      fontSize: 11,
                      color: context.appColors.textSub,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        // Takip butonu — US-016
        OutlinedButton(
          onPressed: onFollow,
          style: OutlinedButton.styleFrom(
            backgroundColor: isFollowing
                ? Colors.transparent
                : context.appColors.text,
            foregroundColor: isFollowing
                ? context.appColors.text
                : context.appColors.bg,
            side: BorderSide(color: context.appColors.borderMid, width: 0.5),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            isFollowing ? 'Takip ediliyor' : 'Takip et',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  String _formattedDate() {
    final now = DateTime.now();
    return '${now.day} ${_monthName(now.month)}';
  }

  String _monthName(int m) {
    const months = [
      '',
      'Oca',
      'Şub',
      'Mar',
      'Nis',
      'May',
      'Haz',
      'Tem',
      'Ağu',
      'Eyl',
      'Eki',
      'Kas',
      'Ara',
    ];
    return months[m];
  }
}

// ── Clap alanı ───────────────────────────────────────────────────────────────

class _ClapArea extends StatelessWidget {
  const _ClapArea({
    required this.clapCount,
    required this.myClaps,
    required this.onClap,
  });
  final int clapCount;
  final int myClaps;
  final VoidCallback onClap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$clapCount alkış',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.appColors.text,
              ),
            ),
            if (myClaps > 0)
              Text(
                'Alkışladın',
                style: TextStyle(
                  fontSize: 11,
                  color: context.appColors.textSub,
                ),
              ),
          ],
        ),
        const SizedBox(width: 16),
        GestureDetector(
          onTap: onClap,
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: context.appColors.borderMid,
                width: 0.5,
              ),
            ),
            child: ClapMark(
              size: 20,
              color: myClaps > 0
                  ? Theme.of(context).colorScheme.secondary
                  : context.appColors.textSub,
              filled: myClaps > 0,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Paywall — US-023 ─────────────────────────────────────────────────────────

class _PaywallBanner extends StatelessWidget {
  const _PaywallBanner({required this.preview});
  final String preview;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              context.appColors.text,
              context.appColors.text.withAlpha(0),
            ],
          ).createShader(bounds),
          blendMode: BlendMode.dstIn,
          child: Text(preview, style: Theme.of(context).textTheme.bodyMedium),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: context.appColors.surface,
            border: Border.all(color: context.appColors.border, width: 0.5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.star_rounded,
                size: 32,
                color: Color(0xFFF59E0B),
              ),
              const SizedBox(height: 12),
              Text(
                'Bu makale yalnızca üyelere açık',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Georgia',
                  color: context.appColors.text,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Tüm premium içeriklere sınırsız erişim için üye ol.',
                style: TextStyle(
                  fontSize: 13,
                  color: context.appColors.textSub,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Get.toNamed('/membership'),
                  child: const Text('Üyeliği başlat'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Related articles — US-034 ────────────────────────────────────────────────

class _RelatedSection extends StatelessWidget {
  const _RelatedSection({required this.currentArticleId});

  final String currentArticleId;

  @override
  Widget build(BuildContext context) {
    final related = Get.isRegistered<ArticleController>()
        ? Get.find<ArticleController>().articles
              .where((article) => article.id != currentArticleId)
              .take(3)
              .toList()
        : <ArticleModel>[];

    if (related.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionDivider(label: 'BUNLARI DA OKU'),
        ...related.map(
          (a) => MiniArticleCard(
            title: a.title,
            readingMinutes: a.readingTimeMinutes,
            tag: a.primaryTag?.name,
            clapCount: a.clapCount,
            isMemberOnly: a.isMemberOnly,
            onTap: () => Get.to(
              () => ArticleDetailView(article: a),
              transition: Transition.cupertino,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Bottom action bar ─────────────────────────────────────────────────────────

class _ArticleBottomBar extends StatelessWidget {
  const _ArticleBottomBar({
    required this.clapCount,
    required this.myClaps,
    required this.isBookmarked,
    required this.onClap,
    required this.onComment,
    required this.onBookmark,
    required this.onShare,
  });

  final int clapCount;
  final int myClaps;
  final bool isBookmarked;
  final VoidCallback onClap;
  final VoidCallback onComment;
  final VoidCallback onBookmark;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60 + MediaQuery.of(context).padding.bottom,
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        color: context.appColors.bg,
        border: Border(
          top: BorderSide(color: context.appColors.border, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          // Clap
          GestureDetector(
            onTap: onClap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClapMark(
                  size: 20,
                  color: myClaps > 0
                      ? Theme.of(context).colorScheme.secondary
                      : context.appColors.textSub,
                  filled: myClaps > 0,
                ),
                const SizedBox(width: 5),
                Text(
                  '$clapCount',
                  style: TextStyle(
                    fontSize: 13,
                    color: context.appColors.textSub,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          // Yorum — US-015
          GestureDetector(
            onTap: onComment,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 20,
                  color: context.appColors.textSub,
                ),
                const SizedBox(width: 5),
                Text(
                  'Yorumlar',
                  style: TextStyle(
                    fontSize: 13,
                    color: context.appColors.textSub,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          // Bookmark
          IconButton(
            icon: Icon(
              isBookmarked
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
              size: 20,
              color: isBookmarked
                  ? context.appColors.text
                  : context.appColors.textSub,
            ),
            onPressed: onBookmark,
          ),
          // Paylaş
          IconButton(
            icon: Icon(
              Icons.ios_share_rounded,
              size: 20,
              color: context.appColors.textSub,
            ),
            onPressed: onShare,
          ),
        ],
      ),
    );
  }
}
