import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/controllers/auth_controller.dart';
import 'features/articles/controllers/article_controller.dart';
import 'features/home/controllers/home_controller.dart';
import 'features/backlog/controllers/reading_list_controller.dart';
import 'features/auth/views/login_view.dart';
import 'features/auth/views/register_view.dart';
import 'features/auth/views/register_success_view.dart';
import 'features/auth/views/forgot_password_view.dart';
import 'features/auth/views/reset_password_view.dart';
import 'features/backlog/views/backlog_views.dart';
import 'features/auth/views/admin_login_view.dart';
import 'features/moderation/views/moderation_view.dart';
import 'features/editor/views/editor_view.dart';
import 'features/editor/controllers/editor_controller.dart';
import 'features/home/views/home_view.dart';
import 'features/home/widgets/left_sidebar.dart';
import 'features/home/widgets/right_sidebar.dart';
import 'features/notifications/views/notifications_view.dart';
import 'features/profile/views/profile_view.dart';
import 'features/search/views/search_view.dart';
import 'core/widgets/shared_widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GetStorage.init();
  Get.put(ThemeController());
  Get.put(AuthController());
  Get.put(ArticleController());
  Get.put(HomeController());
  Get.put(ReadingListController());
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static const Set<String> _authRoutes = {
    '/login',
    '/register',
    '/forgot-password',
    '/reset-password',
    '/admin-login',
  };

  static const Set<String> _standaloneRoutes = {'/admin', '/moderation'};

  @override
  Widget build(BuildContext context) {
    // ✅ themeMode parametresi YOK — ever() ile Get.changeThemeMode() yönetiyor
    return GetMaterialApp(
      title: 'Medium',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: const HomeView(),
      builder: (context, child) {
        if (child == null) return const SizedBox();

        if (_authRoutes.contains(Get.currentRoute) ||
            _standaloneRoutes.contains(Get.currentRoute)) {
          return child;
        }

        final isWide = MediaQuery.of(context).size.width >= 1180;

        return Scaffold(
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(64),
            child: SafeArea(
              bottom: false,
              child: SizedBox(
                height: 64,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      if (!isWide)
                        Builder(
                          builder: (ctx) => IconButton(
                            icon: const Icon(Icons.menu_rounded),
                            onPressed: () => Scaffold.of(ctx).openDrawer(),
                          ),
                        ),
                      const AppLogo(),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.search_rounded),
                        onPressed: () => Get.to(() => const SearchView()),
                      ),
                      // ✅ Obx DOĞRU — sadece _isDark.value izleniyor
                      Obx(
                        () => IconButton(
                          icon: Icon(
                            ThemeController.to.isDark
                                ? Icons.light_mode_outlined
                                : Icons.dark_mode_outlined,
                          ),
                          onPressed: ThemeController.to.toggleTheme,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.notifications_none_rounded),
                        onPressed: () => Get.toNamed('/notifications'),
                      ),
                      // ✅ Obx DOĞRU — isAuthenticated.value izleniyor
                      Obx(() {
                        final isAuth =
                            Get.find<AuthController>().isAuthenticated.value;
                        return IconButton(
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () {
                            if (isAuth) {
                              final editorCtrl =
                                  Get.isRegistered<EditorController>()
                                  ? Get.find<EditorController>()
                                  : Get.put(EditorController());
                              editorCtrl.reset();
                              Get.toNamed('/editor');
                            } else {
                              Get.snackbar(
                                'Giriş gerekli',
                                'Yeni yazı yayınlamak için giriş yapmalısınız.',
                                snackPosition: SnackPosition.BOTTOM,
                              );
                              Get.toNamed('/login');
                            }
                          },
                        );
                      }),
                      // ✅ Obx DOĞRU — isAuthenticated.value izleniyor
                      Obx(() {
                        final isAuth =
                            Get.find<AuthController>().isAuthenticated.value;
                        if (isAuth) {
                          return Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: GestureDetector(
                              onTap: () => Get.toNamed('/profile'),
                              child: const AuthorAvatar(
                                initials: 'AY',
                                size: 32,
                              ),
                            ),
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.only(left: 12),
                          child: TextButton(
                            onPressed: () => Get.toNamed('/login'),
                            child: const Text('Giriş Yap'),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
          ),
          drawer: isWide
              ? null
              : Drawer(
                  child: SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: const LeftSidebar(),
                    ),
                  ),
                ),
          endDrawer: isWide
              ? null
              : Drawer(
                  child: SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: const RightSidebar(),
                    ),
                  ),
                ),
          body: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(width: 240, child: LeftSidebar()),
                    const SizedBox(width: 20),
                    Expanded(child: child),
                    const SizedBox(width: 20),
                    const SizedBox(width: 320, child: RightSidebar()),
                  ],
                )
              : child,
          bottomNavigationBar: SizedBox(
            height: 60,
            child: Center(
              child: Text(
                '© 2024 Blogify. Tüm hakları saklıdır.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
        );
      },
      getPages: [
        GetPage(name: '/login', page: () => const LoginView()),
        GetPage(name: '/admin-login', page: () => const AdminLoginView()),
        GetPage(name: '/register', page: () => const RegisterView()),
        GetPage(
          name: '/register-success',
          page: () => const RegisterSuccessView(),
        ),
        GetPage(
          name: '/forgot-password',
          page: () => const ForgotPasswordView(),
        ),
        GetPage(name: '/reset-password', page: () => const ResetPasswordView()),
        GetPage(name: '/home', page: () => const HomeView()),
        GetPage(name: '/editor', page: () => const EditorView()),
        GetPage(name: '/notifications', page: () => const NotificationsView()),
        GetPage(
          name: '/article/:id',
          page: () => ArticleRouteView(articleId: Get.parameters['id'] ?? '1'),
        ),
        GetPage(
          name: '/profile',
          page: () => const ProfileView(isOwnProfile: true),
        ),
        GetPage(name: '/profile/edit', page: () => const ProfileEditView()),
        GetPage(
          name: '/profile/:id',
          page: () => ProfileView(userId: Get.parameters['id']),
        ),
        GetPage(name: '/followers', page: () => const FollowersView()),
        GetPage(
          name: '/tag/:tag',
          page: () => TagArticlesView(
            tag: Uri.decodeComponent(Get.parameters['tag'] ?? 'Flutter'),
          ),
        ),
        GetPage(name: '/tags', page: () => const TagExploreView()),
        GetPage(name: '/reading-list', page: () => const ReadingListView()),
        GetPage(name: '/admin', page: () => const ModerationView()),
        GetPage(name: '/moderation', page: () => const ModerationView()),
        GetPage(name: '/membership', page: () => const MembershipView()),
      ],
    );
  }
}

class AuthWrapper extends GetView<AuthController> {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return const HomeView();
  }
}
