// ============================================================================
// HOME VIEW — Medium tarzı Feed
// ============================================================================
// Dosya: features/home/views/home_view.dart
//
// US-010 Kişiselleştirilmiş Anasayfa Feed (sonsuz kaydırma)
// US-011 Etiket Keşfi (trend tag satırı)
// US-013 Trend Makaleler (Trending sekmesi)
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../controllers/home_controller.dart';
import '../models/article_model.dart';
import '../../articles/views/article_detail_view.dart';
import '../../../core/widgets/shared_widgets.dart';
import '../../../core/widgets/app_colors_ext.dart';

const _feedMaxWidth = 820.0;

class HomeView extends GetView<HomeController> {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Obx(() {
        if (controller.isLoading.value) {
          return const _FeedSkeleton();
        }

        return RefreshIndicator(
          onRefresh: controller.refreshFeed,
          color: Theme.of(context).colorScheme.primary,
          child: NotificationListener<ScrollNotification>(
            onNotification: (scrollNotification) {
              if (scrollNotification is ScrollEndNotification &&
                  scrollNotification.metrics.extentAfter < 200) {
                controller.loadMore();
              }
              return false;
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: const [
                  _HeroSection(),
                  SizedBox(height: 20),
                  _TabSelector(),
                  SizedBox(height: 16),
                  _MainFeedColumn(),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

// ── Trend etiket satırı — US-011 ────────────────────────────────────────────

// ── Tab Selector ───────────────────────────────────────────────────────────

class _TabSelector extends GetView<HomeController> {
  const _TabSelector();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _feedMaxWidth),
        child: Obx(
          () => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _TabButton(
                  label: 'Senin İçin',
                  isActive: controller.currentTab.value == FeedTab.forYou,
                  onTap: () => controller.switchTab(FeedTab.forYou),
                ),
                const SizedBox(width: 8),
                _TabButton(
                  label: 'Takip Ettiklerin',
                  isActive: controller.currentTab.value == FeedTab.following,
                  onTap: () => controller.switchTab(FeedTab.following),
                ),
                const SizedBox(width: 8),
                _TabButton(
                  label: 'Trending',
                  isActive: controller.currentTab.value == FeedTab.trending,
                  onTap: () => controller.switchTab(FeedTab.trending),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _TabButton({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              width: isActive ? 2 : 0,
              color: isActive
                  ? Theme.of(context).colorScheme.primary
                  : Colors.transparent,
            ),
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
            color: isActive
                ? Theme.of(context).colorScheme.primary
                : context.appColors.textSub,
          ),
        ),
      ),
    );
  }
}

// ── Home içeriği ve yan paneller ───────────────────────────────────────────────

class _MainFeedColumn extends StatelessWidget {
  const _MainFeedColumn();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _feedMaxWidth),
        child: const _FeedList(),
      ),
    );
  }
}

class _HeroSection extends StatelessWidget {
  const _HeroSection();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.appColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.lightbulb_outline, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Keşfet, oku ve kendi yazını paylaş',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Anasayfanda Flutter, AI, backend ve tasarım dünyasından güncel içerikler bulabilirsin. Makaleler, yazarlar ve trend etiketler burada seni bekliyor.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              TagChip(
                label: 'Flutter',
                onTap: () => Get.toNamed('/tag/Flutter'),
              ),
              TagChip(label: 'Dart', onTap: () => Get.toNamed('/tag/Dart')),
              TagChip(label: 'Yapay Zeka', onTap: () => Get.toNamed('/tag/AI')),
              TagChip(
                label: 'Backend',
                onTap: () => Get.toNamed('/tag/Backend'),
              ),
              TagChip(
                label: 'Tasarım',
                onTap: () => Get.toNamed('/tag/Tasarım'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () => Get.toNamed('/tags'),
              child: const Text('Etiketleri keşfet'),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Feed list ─────────────────────────────────────────────────────────────────

class _FeedList extends GetView<HomeController> {
  const _FeedList();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final feed = controller.currentFeed;
      if (feed.isEmpty) return const _EmptyFeed();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < feed.length; i++) ...[
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _feedMaxWidth),
                child: ArticleCard(
                  title: feed[i].title,
                  subtitle: feed[i].subtitle,
                  authorName: feed[i].authorName,
                  authorInitials: feed[i].authorInitials,
                  readingMinutes: feed[i].readingMinutes,
                  tag: feed[i].tag,
                  clapCount: feed[i].clapCount,
                  isClapped: feed[i].isClapped,
                  isMemberOnly: feed[i].isMemberOnly,
                  isBookmarked: feed[i].isBookmarked,
                  coverImageUrl: feed[i].coverImageUrl,
                  authorImageUrl: feed[i].authorImageUrl,
                  onTap: () => Get.to(
                    () => ArticleDetailView(article: feed[i]),
                    transition: Transition.cupertino,
                  ),
                  onClapTap: () => controller.toggleClap(feed[i].id),
                  onBookmarkTap: () => controller.toggleBookmark(feed[i].id),
                  onMoreTap: () => _showArticleActions(context, feed[i]),
                ),
              ),
            ),
            if (i < feed.length - 1)
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _feedMaxWidth),
                  child: Divider(
                    height: 1,
                    thickness: 0.5,
                    indent: 20,
                    endIndent: 20,
                    color: context.appColors.border,
                  ),
                ),
              ),
          ],
          const SizedBox(height: 16),
          _LoadMoreButton(),
        ],
      );
    });
  }

  void _showArticleActions(BuildContext context, ArticleModel article) {
    Get.bottomSheet(
      SafeArea(
        child: Material(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.open_in_new_rounded),
                title: const Text('Makaleyi aç'),
                onTap: () {
                  Get.back();
                  Get.to(
                    () => ArticleDetailView(article: article),
                    transition: Transition.cupertino,
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.bookmark_border_rounded),
                title: Text(
                  article.isBookmarked ? 'Kayıtlardan çıkar' : 'Kaydet',
                ),
                onTap: () {
                  Get.back();
                  controller.toggleBookmark(article.id);
                },
              ),
              ListTile(
                leading: const Icon(Icons.link_rounded),
                title: const Text('Bağlantıyı kopyala'),
                onTap: () async {
                  Get.back();
                  final path = '/article/${article.id}';
                  await Clipboard.setData(ClipboardData(text: path));
                  Get.snackbar('Bağlantı kopyalandı', path);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Load more ────────────────────────────────────────────────────────────────

class _LoadMoreButton extends GetView<HomeController> {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _feedMaxWidth),
        child: Obx(
          () => Padding(
            padding: const EdgeInsets.all(24),
            child: controller.isLoadingMore.value
                ? Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: context.appColors.textSub,
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

// ── Empty state ──────────────────────────────────────────────────────────────

class _EmptyFeed extends StatelessWidget {
  const _EmptyFeed();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.stream_outlined,
              size: 56,
              color: context.appColors.textHint,
            ),
            const SizedBox(height: 18),
            Text(
              'Feed’inde henüz içerik yok',
              style: TextStyle(
                fontSize: 18,
                color: context.appColors.text,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Yazarları takip et, etiketleri keşfet veya kendi ilk yazını yayınla. İçerik yüklenirse burası hızlıca dolacak.',
              style: TextStyle(
                fontSize: 14,
                color: context.appColors.textSub,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Get.toNamed('/tags'),
              child: const Text('Etiket keşfine git'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Skeleton loader ──────────────────────────────────────────────────────────

class _FeedSkeleton extends StatelessWidget {
  const _FeedSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: 4,
      separatorBuilder: (_, _) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _feedMaxWidth),
          child: const Divider(height: 1),
        ),
      ),
      itemBuilder: (_, _) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _feedMaxWidth),
          child: const _SkeletonCard(),
        ),
      ),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();

  @override
  Widget build(BuildContext context) {
    final c = context.appColors.surface;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // author row
          Row(
            children: [
              _Box(width: 20, height: 20, radius: 10, color: c),
              const SizedBox(width: 8),
              _Box(width: 100, height: 10, color: c),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Box(width: double.infinity, height: 14, color: c),
                    const SizedBox(height: 6),
                    _Box(width: 200, height: 14, color: c),
                    const SizedBox(height: 10),
                    _Box(width: 140, height: 10, color: c),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              _Box(width: 72, height: 72, radius: 4, color: c),
            ],
          ),
        ],
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({
    this.width,
    required this.height,
    this.radius = 4,
    required this.color,
  });
  final double? width;
  final double height;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
