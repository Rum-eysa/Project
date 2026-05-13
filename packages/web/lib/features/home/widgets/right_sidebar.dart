// ============================================================================
// RIGHT SIDEBAR WIDGET
// ============================================================================
// Dosya: features/home/widgets/right_sidebar.dart
//
// Sağ sidebar öne çıkan yazılar ve hızlı bakış
// ============================================================================

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/home_controller.dart';
import '../../articles/views/article_detail_view.dart';
import '../../../core/widgets/shared_widgets.dart';
import '../../../core/widgets/app_colors_ext.dart';

class RightSidebar extends GetView<HomeController> {
  const RightSidebar({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SidebarCard(
          title: 'Öne çıkan yazılar',
          child: Obx(() {
            final trending = controller.trendingFeed;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < trending.length && i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: GestureDetector(
                      onTap: () => Get.to(
                        () => ArticleDetailView(article: trending[i]),
                        transition: Transition.cupertino,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            trending[i].title,
                            style: Theme.of(context).textTheme.titleMedium,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            trending[i].authorName,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          }),
        ),
        const SizedBox(height: 18),
        _SidebarCard(
          title: 'Hızlı bakış',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Yeni yazılar, takip ettiğin konular ve anlık trend içeriklere buradan göz atabilirsin.',
                style: TextStyle(
                  fontSize: 13,
                  color: context.appColors.textSub,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    ['Flutter', 'Dart', 'Yapay Zeka', 'Backend', 'Tasarım']
                        .map(
                          (tag) => TagChip(
                            label: tag,
                            onTap: () =>
                                Get.toNamed('/tag/${Uri.encodeComponent(tag)}'),
                          ),
                        )
                        .toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SidebarCard extends StatelessWidget {
  const _SidebarCard({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
