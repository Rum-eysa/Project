class ReportQueueItem {
  final String id;
  final String articleId;
  final String articleTitle;
  final String authorName;
  final String reporterName;
  final String reason;
  final String status;
  final String createdAt;
  final double moderationScore;
  final String moderationStatus;
  final String? moderationReason;

  ReportQueueItem({
    required this.id,
    required this.articleId,
    required this.articleTitle,
    required this.authorName,
    required this.reporterName,
    required this.reason,
    required this.status,
    required this.createdAt,
    required this.moderationScore,
    required this.moderationStatus,
    this.moderationReason,
  });

  factory ReportQueueItem.fromJson(Map<String, dynamic> json) {
    return ReportQueueItem(
      id: json['id'] ?? '',
      articleId: json['article_id'] ?? '',
      articleTitle: json['article_title'] ?? '',
      authorName: json['author_name'] ?? '',
      reporterName: json['reporter_name'] ?? '',
      reason: json['reason'] ?? '',
      status: json['status'] ?? 'pending',
      createdAt: json['created_at'] ?? '',
      moderationScore: (json['moderation_score'] as num?)?.toDouble() ?? 0.0,
      moderationStatus: json['moderation_status'] ?? 'approved',
      moderationReason: json['moderation_reason'],
    );
  }
}
