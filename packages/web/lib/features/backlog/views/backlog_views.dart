import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../home/models/article_model.dart';
import '../../articles/views/article_detail_view.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/response_envelope.dart';
import '../../../core/widgets/shared_widgets.dart';
import '../../../core/widgets/app_colors_ext.dart';
import '../controllers/reading_list_controller.dart';

const _backlogMaxWidth = 820.0;

class TagArticlesView extends StatefulWidget {
  const TagArticlesView({super.key, required this.tag});

  final String tag;

  @override
  State<TagArticlesView> createState() => _TagArticlesViewState();
}

class _TagArticlesViewState extends State<TagArticlesView> {
  final _apiClient = ApiClient();
  late final Future<List<ArticleModel>> _futureArticles;

  @override
  void initState() {
    super.initState();
    _futureArticles = _loadArticles();
  }

  Future<List<ArticleModel>> _loadArticles() async {
    try {
      final response = await _apiClient.get(
        ApiEndpoints.tagArticles(Uri.encodeComponent(widget.tag)),
      );
      final envelope = ResponseEnvelope<List<ArticleModel>>.fromJson(
        response.data,
        (json) {
          if (json is List) {
            return json
                .map(
                  (item) => ArticleModel.fromJson(item as Map<String, dynamic>),
                )
                .toList();
          }
          return <ArticleModel>[];
        },
      );

      if (envelope.success && envelope.data != null) {
        return envelope.data!;
      }
    } catch (_) {
      // Fall back to mock data when backend is unavailable.
    }

    return ArticleModel.mockFeed()
        .where(
          (article) => article.tag?.toLowerCase() == widget.tag.toLowerCase(),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('#${widget.tag}')),
      body: FutureBuilder<List<ArticleModel>>(
        future: _futureArticles,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Etiket makaleleri yüklenirken bir hata oluştu. Lütfen tekrar deneyin.',
                  style: Theme.of(context).textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final articles = snapshot.data ?? [];
          if (articles.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Bu etiket için henüz makale bulunamadı.',
                  style: Theme.of(context).textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _backlogMaxWidth),
              child: ListView.separated(
                itemCount: articles.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  indent: 20,
                  endIndent: 20,
                  color: context.appColors.border,
                ),
                itemBuilder: (_, index) {
                  final article = articles[index];
                  return ArticleCard(
                    title: article.title,
                    subtitle: article.subtitle,
                    authorName: article.authorName,
                    authorInitials: article.authorInitials,
                    readingMinutes: article.readingMinutes,
                    tag: article.tag,
                    clapCount: article.clapCount,
                    isClapped: article.isClapped,
                    isMemberOnly: article.isMemberOnly,
                    isBookmarked: article.isBookmarked,
                    onTap: () =>
                        Get.to(() => ArticleDetailView(article: article)),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class ReadingListView extends GetView<ReadingListController> {
  const ReadingListView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kaydedilenler')),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _backlogMaxWidth),
            child: controller.articles.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Henüz kaydedilmiş bir makale yok. Beğendiğiniz makaleleri kaydedin.',
                      style: Theme.of(context).textTheme.bodyLarge,
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.separated(
                    itemCount: controller.articles.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      indent: 20,
                      endIndent: 20,
                      color: context.appColors.border,
                    ),
                    itemBuilder: (_, index) {
                      final article = controller.articles[index];
                      return ArticleCard(
                        title: article.title,
                        subtitle: article.subtitle,
                        authorName: article.authorName,
                        authorInitials: article.authorInitials,
                        readingMinutes: article.readingMinutes,
                        tag: article.tag,
                        clapCount: article.clapCount,
                        isClapped: article.isClapped,
                        isMemberOnly: article.isMemberOnly,
                        isBookmarked: article.isBookmarked,
                        onTap: () =>
                            Get.to(() => ArticleDetailView(article: article)),
                      );
                    },
                  ),
          ),
        );
      }),
    );
  }
}

class TagExploreView extends StatefulWidget {
  const TagExploreView({super.key});

  @override
  State<TagExploreView> createState() => _TagExploreViewState();
}

class _TagExploreViewState extends State<TagExploreView> {
  final _apiClient = ApiClient();
  late final Future<Map<String, List<String>>> _futureTags;

  @override
  void initState() {
    super.initState();
    _futureTags = _loadTags();
  }

  Future<Map<String, List<String>>> _loadTags() async {
    try {
      final trendingResponse = await _apiClient.get(ApiEndpoints.tagsTrending);
      final allResponse = await _apiClient.get(ApiEndpoints.tags);

      final trending =
          (trendingResponse.data['data'] as List?)
              ?.map((item) => item['name']?.toString() ?? '')
              .where((tag) => tag.isNotEmpty)
              .toList() ??
          [];

      final all =
          (allResponse.data['data'] as List?)
              ?.map((item) => item['name']?.toString() ?? '')
              .where((tag) => tag.isNotEmpty)
              .toList() ??
          [];

      return {'trending': trending, 'all': all};
    } catch (e) {
      // Fallback to mock data
      return {
        'trending': ['Flutter', 'Dart', 'AI', 'Backend', 'Clean Code'],
        'all': [
          'Flutter',
          'Dart',
          'AI',
          'Backend',
          'Clean Code',
          'GetX',
          'Supabase',
          'Tasarım',
          'Mobil',
          'Web',
        ],
      };
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Etiket Keşfi')),
      body: FutureBuilder<Map<String, List<String>>>(
        future: _futureTags,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Etiketler yüklenirken bir hata oluştu. Lütfen tekrar deneyin.',
                  style: Theme.of(context).textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final trendingTags = snapshot.data?['trending'] ?? [];
          final allTags = snapshot.data?['all'] ?? [];

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'Etiket Keşfi',
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Trend ve popüler etiketlere göz atın.',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Trend etiketler',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: trendingTags.map((tag) {
                      return TagChip(
                        label: tag,
                        onTap: () =>
                            Get.toNamed('/tag/${Uri.encodeComponent(tag)}'),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Tüm etiketler',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: allTags.map((tag) {
                      return TagChip(
                        label: tag,
                        onTap: () =>
                            Get.toNamed('/tag/${Uri.encodeComponent(tag)}'),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class ArticleRouteView extends StatefulWidget {
  const ArticleRouteView({super.key, required this.articleId});

  final String articleId;

  @override
  State<ArticleRouteView> createState() => _ArticleRouteViewState();
}

class _ArticleRouteViewState extends State<ArticleRouteView> {
  final _apiClient = ApiClient();
  late final Future<ArticleModel?> _articleFuture;

  @override
  void initState() {
    super.initState();
    _articleFuture = _loadArticle();
  }

  Future<ArticleModel?> _loadArticle() async {
    try {
      final response = await _apiClient.get(
        '${ApiEndpoints.articles}/${widget.articleId}',
      );
      final envelope = ResponseEnvelope<ArticleModel>.fromJson(
        response.data,
        (json) => ArticleModel.fromJson(json as Map<String, dynamic>),
      );
      return envelope.success ? envelope.data : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ArticleModel?>(
      future: _articleFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError || snapshot.data == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Makale yüklenemiyor')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Makale yüklenirken bir hata oluştu. Lütfen daha sonra tekrar deneyin.',
                  style: Theme.of(context).textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }

        return ArticleDetailView(article: snapshot.data!);
      },
    );
  }
}

class MembershipView extends StatelessWidget {
  const MembershipView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Üyelik')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Blogify Üyelik',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Sınırsız premium makale, yazar desteği ve reklamsız okuma.',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 20),
              _PlanTile(
                title: 'Aylık',
                price: '₺79',
                subtitle: 'Her ay yenilenir',
                selected: true,
              ),
              const SizedBox(height: 12),
              _PlanTile(
                title: 'Yıllık',
                price: '₺699',
                subtitle: '2 ay ücretsiz',
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => Get.snackbar('Üyelik', 'Ödeme akışı hazır.'),
                icon: const Icon(Icons.credit_card),
                label: const Text('Devam et'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.title,
    required this.price,
    required this.subtitle,
    this.selected = false,
  });

  final String title;
  final String price;
  final String subtitle;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: selected
              ? Theme.of(context).colorScheme.secondary
              : context.appColors.borderMid,
        ),
        color: context.appColors.surface,
      ),
      child: Row(
        children: [
          Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: selected
                ? Theme.of(context).colorScheme.secondary
                : context.appColors.textSub,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          Text(price, style: Theme.of(context).textTheme.titleLarge),
        ],
      ),
    );
  }
}

class FollowersView extends StatelessWidget {
  const FollowersView({super.key});

  @override
  Widget build(BuildContext context) {
    final people = [
      ('Elif Kaya', 'EK'),
      ('Mert Öztürk', 'MÖ'),
      ('Selin Arslan', 'SA'),
      ('Can Demir', 'CD'),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Takipçiler')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView.separated(
            itemCount: people.length,
            separatorBuilder: (_, _) =>
                Divider(height: 1, color: context.appColors.border),
            itemBuilder: (_, index) {
              final person = people[index];
              return ListTile(
                leading: AuthorAvatar(initials: person.$2),
                title: Text(person.$1),
                subtitle: const Text('Yazar'),
                trailing: OutlinedButton(
                  onPressed: () {},
                  child: const Text('Takip et'),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class ProfileEditView extends StatefulWidget {
  const ProfileEditView({super.key});

  @override
  State<ProfileEditView> createState() => _ProfileEditViewState();
}

class _ProfileEditViewState extends State<ProfileEditView> {
  final nameCtrl = TextEditingController(text: 'Ahmet Yılmaz');
  final usernameCtrl = TextEditingController(text: 'ahmetyilmaz');
  final bioCtrl = TextEditingController(
    text: 'Flutter developer. Açık kaynak meraklısı.',
  );

  @override
  void dispose() {
    nameCtrl.dispose();
    usernameCtrl.dispose();
    bioCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profili Düzenle'),
        actions: [
          TextButton(
            onPressed: () {
              Get.snackbar('Profil', 'Profil bilgileri kaydedildi.');
              Get.back();
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Center(child: AuthorAvatar(initials: 'AY', size: 84)),
              const SizedBox(height: 20),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Ad'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: usernameCtrl,
                decoration: const InputDecoration(labelText: 'Kullanıcı adı'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bioCtrl,
                maxLength: 160,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Biyografi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
