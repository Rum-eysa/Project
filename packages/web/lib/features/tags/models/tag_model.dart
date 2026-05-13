// ============================================================================
// TAG MODEL
// ============================================================================
// Dosya: features/tags/models/tag_model.dart
//
// Bu dosyayı ihtiyaç duyan her yerde import edin:
//   import '../../tags/models/tag_model.dart';
// ============================================================================

class TagModel {
  final String id;
  final String name;
  final String slug;
  final int? articleCount;

  const TagModel({
    required this.id,
    required this.name,
    required this.slug,
    this.articleCount,
  });

  factory TagModel.fromJson(Map<String, dynamic> json) {
    return TagModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      articleCount: json['article_count'] as int?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'slug': slug,
    if (articleCount != null) 'article_count': articleCount,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is TagModel && other.id == id);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'TagModel(id: $id, name: $name, slug: $slug)';
}
