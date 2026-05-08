enum ArticleStatus { draft, published, archived }

class ArticleModel {
  final String id;
  final String title;
  final String? subtitle;
  final String content;
  final String? coverImageUrl;
  final String? slug;
  final ArticleStatus status;
  final int readingTimeMinutes;
  final int viewCount;
  final int clapCount;
  final UserPreviewModel author;
  final List<TagModel> tags;
  final DateTime createdAt;
  final DateTime? publishedAt;
  final bool isBookmarked;
  final bool isClapped;

  ArticleModel({
    required this.id,
    required this.title,
    this.subtitle,
    required this.content,
    this.coverImageUrl,
    this.slug,
    required this.status,
    required this.readingTimeMinutes,
    required this.viewCount,
    required this.clapCount,
    required this.author,
    required this.tags,
    required this.createdAt,
    this.publishedAt,
    this.isBookmarked = false,
    this.isClapped = false,
  });

  factory ArticleModel.fromJson(Map<String, dynamic> json) {
    return ArticleModel(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      subtitle: json['subtitle'],
      content: json['content'] ?? '',
      coverImageUrl: json['cover_image_url'],
      slug: json['slug'],
      status: _parseStatus(json['status']),
      readingTimeMinutes: json['reading_time_minutes'] ?? 1,
      viewCount: json['view_count'] ?? 0,
      clapCount: json['clap_count'] ?? 0,
      author: UserPreviewModel.fromJson(json['author'] ?? {}),
      tags:
          (json['tags'] as List?)?.map((t) => TagModel.fromJson(t)).toList() ??
          [],
      createdAt: DateTime.parse(
        json['created_at'] ?? DateTime.now().toIso8601String(),
      ),
      publishedAt: json['published_at'] != null
          ? DateTime.parse(json['published_at'])
          : null,
      isBookmarked: json['is_bookmarked'] ?? false,
      isClapped: json['is_clapped'] ?? false,
    );
  }

  static ArticleStatus _parseStatus(String? status) {
    switch (status) {
      case 'published':
        return ArticleStatus.published;
      case 'archived':
        return ArticleStatus.archived;
      default:
        return ArticleStatus.draft;
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'content': content,
    'cover_image_url': coverImageUrl,
    'slug': slug,
    'status': status.toString().split('.').last,
    'reading_time_minutes': readingTimeMinutes,
    'view_count': viewCount,
    'clap_count': clapCount,
    'author': author.toJson(),
    'tags': tags.map((t) => t.toJson()).toList(),
    'created_at': createdAt.toIso8601String(),
    'published_at': publishedAt?.toIso8601String(),
    'is_bookmarked': isBookmarked,
    'is_clapped': isClapped,
  };

  ArticleModel copyWith({
    String? id,
    String? title,
    String? subtitle,
    String? content,
    String? coverImageUrl,
    String? slug,
    ArticleStatus? status,
    int? readingTimeMinutes,
    int? viewCount,
    int? clapCount,
    UserPreviewModel? author,
    List<TagModel>? tags,
    DateTime? createdAt,
    DateTime? publishedAt,
    bool? isBookmarked,
    bool? isClapped,
  }) {
    return ArticleModel(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      content: content ?? this.content,
      coverImageUrl: coverImageUrl ?? this.coverImageUrl,
      slug: slug ?? this.slug,
      status: status ?? this.status,
      readingTimeMinutes: readingTimeMinutes ?? this.readingTimeMinutes,
      viewCount: viewCount ?? this.viewCount,
      clapCount: clapCount ?? this.clapCount,
      author: author ?? this.author,
      tags: tags ?? this.tags,
      createdAt: createdAt ?? this.createdAt,
      publishedAt: publishedAt ?? this.publishedAt,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      isClapped: isClapped ?? this.isClapped,
    );
  }
}

class UserPreviewModel {
  final String id;
  final String username;
  final String? displayName;
  final String? photoUrl;

  UserPreviewModel({
    required this.id,
    required this.username,
    this.displayName,
    this.photoUrl,
  });

  factory UserPreviewModel.fromJson(Map<String, dynamic> json) {
    return UserPreviewModel(
      id: json['id'] ?? '',
      username: json['username'] ?? '',
      displayName: json['display_name'],
      photoUrl: json['photo_url'],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'display_name': displayName,
    'photo_url': photoUrl,
  };
}

class TagModel {
  final String id;
  final String name;
  final String slug;

  TagModel({required this.id, required this.name, required this.slug});

  factory TagModel.fromJson(Map<String, dynamic> json) {
    return TagModel(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      slug: json['slug'] ?? '',
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'slug': slug};
}

// Mock data for development
extension ArticleModelMock on ArticleModel {
  static List<ArticleModel> mockFeed() {
    return [
      ArticleModel(
        id: '1',
        title: 'Flutter ile Modern Mobil Uygulamalar Geliştirme',
        subtitle:
            'Dart programlama dili ve Flutter framework kullanarak native uygulamalar oluşturun',
        content:
            'Flutter, Google tarafından geliştirilen açık kaynaklı bir UI toolkit\'idir...',
        coverImageUrl: 'https://picsum.photos/800/400?random=1',
        slug: 'flutter-modern-mobile-apps',
        status: ArticleStatus.published,
        readingTimeMinutes: 8,
        viewCount: 1250,
        clapCount: 45,
        author: UserPreviewModel(
          id: 'author1',
          username: 'flutterdev',
          displayName: 'Flutter Developer',
          photoUrl: 'https://picsum.photos/100/100?random=10',
        ),
        tags: [
          TagModel(id: '1', name: 'Flutter', slug: 'flutter'),
          TagModel(id: '2', name: 'Dart', slug: 'dart'),
          TagModel(id: '3', name: 'Mobile', slug: 'mobile'),
        ],
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
        publishedAt: DateTime.now().subtract(const Duration(days: 2)),
        isBookmarked: false,
        isClapped: false,
      ),
      ArticleModel(
        id: '2',
        title: 'Clean Architecture ile Ölçeklenebilir Backend Sistemleri',
        subtitle:
            'SOLID prensipleri ve clean architecture kullanarak sürdürülebilir kod yazın',
        content:
            'Clean Architecture, Robert C. Martin tarafından önerilen bir yazılım mimari yaklaşımıdır...',
        coverImageUrl: 'https://picsum.photos/800/400?random=2',
        slug: 'clean-architecture-scalable-backend',
        status: ArticleStatus.published,
        readingTimeMinutes: 12,
        viewCount: 890,
        clapCount: 32,
        author: UserPreviewModel(
          id: 'author2',
          username: 'backendguru',
          displayName: 'Backend Guru',
          photoUrl: 'https://picsum.photos/100/100?random=11',
        ),
        tags: [
          TagModel(id: '4', name: 'Backend', slug: 'backend'),
          TagModel(id: '5', name: 'Clean Code', slug: 'clean-code'),
          TagModel(id: '6', name: 'Architecture', slug: 'architecture'),
        ],
        createdAt: DateTime.now().subtract(const Duration(days: 5)),
        publishedAt: DateTime.now().subtract(const Duration(days: 5)),
        isBookmarked: true,
        isClapped: true,
      ),
      ArticleModel(
        id: '3',
        title: 'AI ile Kişiselleştirilmiş Kullanıcı Deneyimleri',
        subtitle:
            'Makine öğrenmesi algoritmaları kullanarak kullanıcı davranışlarını analiz edin',
        content:
            'Yapay zeka, modern uygulamalarda kullanıcı deneyimini kişiselleştirmek için vazgeçilmez hale geldi...',
        coverImageUrl: 'https://picsum.photos/800/400?random=3',
        slug: 'ai-personalized-user-experiences',
        status: ArticleStatus.published,
        readingTimeMinutes: 10,
        viewCount: 2100,
        clapCount: 78,
        author: UserPreviewModel(
          id: 'author3',
          username: 'aiml',
          displayName: 'AI/ML Engineer',
          photoUrl: 'https://picsum.photos/100/100?random=12',
        ),
        tags: [
          TagModel(id: '7', name: 'AI', slug: 'ai'),
          TagModel(id: '8', name: 'Machine Learning', slug: 'machine-learning'),
          TagModel(id: '9', name: 'UX', slug: 'ux'),
        ],
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
        publishedAt: DateTime.now().subtract(const Duration(days: 1)),
        isBookmarked: false,
        isClapped: false,
      ),
    ];
  }

  static List<ArticleModel> mockTrending() {
    return mockFeed()..sort((a, b) => b.clapCount.compareTo(a.clapCount));
  }
}
