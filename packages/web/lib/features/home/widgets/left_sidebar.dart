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
import '../../auth/controllers/auth_controller.dart';

class LeftSidebar extends GetView<HomeController> {
  const LeftSidebar({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final authCtrl = Get.find<AuthController>();
      final isAuth = authCtrl.isAuthenticated.value;

      return SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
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
                  // US-032 Admin panel linki
                  if (isAuth && (authCtrl.currentUser.value?.isAdmin ?? false))
                    _SidebarNavItem(
                      icon: Icons.shield_outlined,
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
                          label: tag.name,
                          onTap: () => controller.onTagTapped(tag),
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
            // US-004: Oturum açıksa hızlı çıkış kısayolu
            if (isAuth) ...[
              const SizedBox(height: 18),
              _SidebarCard(
                title: 'Hesap',
                child: Column(
                  children: [
                    _SidebarNavItem(
                      icon: Icons.person_outline,
                      label: 'Profilim',
                      onTap: () => Get.toNamed('/profile'),
                    ),
                    _SidebarNavItem(
                      icon: Icons.logout,
                      label: 'Çıkış Yap',
                      onTap: () => _showLogoutDialog(context, authCtrl),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    });
  }

  static void _showLogoutDialog(BuildContext context, AuthController auth) {
    showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Çıkış Yap'),
        content: const Text(
          'Bu cihazdan mı, yoksa tüm cihazlardan mı çıkış yapmak istiyorsunuz?',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('İptal')),
          TextButton(
            onPressed: () {
              Get.back();
              auth.logout();
            },
            child: const Text('Bu Cihazdan'),
          ),
          FilledButton(
            onPressed: () {
              Get.back();
              auth.logoutAll();
            },
            child: const Text('Tüm Cihazlar'),
          ),
        ],
      ),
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
