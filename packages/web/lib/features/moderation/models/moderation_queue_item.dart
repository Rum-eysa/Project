class ModerationQueueItem {
  final String id;
  final String title;
  final String authorName;
  final double moderationScore;
  final String moderationStatus;
  final String? moderationReason;
  final String? publishedAt;

  ModerationQueueItem({
    required this.id,
    required this.title,
    required this.authorName,
    required this.moderationScore,
    required this.moderationStatus,
    this.moderationReason,
    this.publishedAt,
  });

  factory ModerationQueueItem.fromJson(Map<String, dynamic> json) {
    return ModerationQueueItem(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      authorName: json['author_name'] ?? '',
      moderationScore: (json['moderation_score'] as num?)?.toDouble() ?? 0.0,
      moderationStatus: json['moderation_status'] ?? 'approved',
      moderationReason: json['moderation_reason'],
      publishedAt: json['published_at'],
    );
  }
}
