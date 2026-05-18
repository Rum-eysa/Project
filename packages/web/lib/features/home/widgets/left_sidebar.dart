// ============================================================================
// LEFT SIDEBAR WIDGET
// ============================================================================
// Dosya: features/home/widgets/left_sidebar.dart
// ============================================================================

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/home_controller.dart';
import '../../../core/widgets/shared_widgets.dart';
import '../../tags/models/tag_model.dart';

class LeftSidebar extends GetView<HomeController> {
  const LeftSidebar({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SidebarCard(
          title: 'Keşfet',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SidebarNavItem(
                icon: Icons.home_outlined,
                label: 'Ana Sayfa',
                onTap: () => controller.switchTab(FeedTab.forYou),
              ),
              _SidebarNavItem(
                icon: Icons.people_outline,
                label: 'Takipler',
                onTap: () => controller.switchTab(FeedTab.following),
              ),
              _SidebarNavItem(
                icon: Icons.trending_up_outlined,
                label: 'Trend',
                onTap: () => controller.switchTab(FeedTab.trending),
              ),
              _SidebarNavItem(
                icon: Icons.label_outline,
                label: 'Etiket Keşfi',
                onTap: () => Get.toNamed('/tags'),
              ),
              _SidebarNavItem(
                icon: Icons.bookmark_border,
                label: 'Kaydedilenler',
                onTap: () => Get.toNamed('/reading-list'),
              ),
              _SidebarNavItem(
                icon: Icons.admin_panel_settings_outlined,
                label: 'Moderasyon (Admin)',
                onTap: () => Get.toNamed('/moderation'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _SidebarCard(
          title: 'Popüler etiketler',
          child: Obx(
            () => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: controller.trendingTags
                  .take(6)
                  .map(
                    (TagModel tag) => TagChip(
                      // UI'da görünen ad: tag.name  ("Yapay Zeka")
                      label: tag.name,
                      // Navigasyonda slug kullanılır  ("yapay-zeka")
                      onTap: () => controller.onTagTapped(tag),
                    ),
                  )
                  .toList(),
            ),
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

class _SidebarNavItem extends StatelessWidget {
  const _SidebarNavItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 12),
            Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
