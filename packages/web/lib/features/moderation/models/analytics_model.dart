class AnalyticsSummaryModel {
  final int totalActiveUsers;
  final int newRegistrations;
  final int publishedArticles;
  final double totalRevenue;

  AnalyticsSummaryModel({
    required this.totalActiveUsers,
    required this.newRegistrations,
    required this.publishedArticles,
    required this.totalRevenue,
  });

  factory AnalyticsSummaryModel.fromJson(Map<String, dynamic> json) {
    return AnalyticsSummaryModel(
      totalActiveUsers: json['total_active_users'] ?? 0,
      newRegistrations: json['new_registrations'] ?? 0,
      publishedArticles: json['published_articles'] ?? 0,
      totalRevenue: (json['total_revenue'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class DailyMetricModel {
  final String date;
  final int newRegistrations;
  final int publishedArticles;
  final int activeUsers;
  final double revenue;

  DailyMetricModel({
    required this.date,
    required this.newRegistrations,
    required this.publishedArticles,
    required this.activeUsers,
    required this.revenue,
  });

  factory DailyMetricModel.fromJson(Map<String, dynamic> json) {
    return DailyMetricModel(
      date: json['date'] ?? '',
      newRegistrations: json['new_registrations'] ?? 0,
      publishedArticles: json['published_articles'] ?? 0,
      activeUsers: json['active_users'] ?? 0,
      revenue: (json['revenue'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class AnalyticsResponseModel {
  final AnalyticsSummaryModel summary;
  final List<DailyMetricModel> timeseries;

  AnalyticsResponseModel({
    required this.summary,
    required this.timeseries,
  });

  factory AnalyticsResponseModel.fromJson(Map<String, dynamic> json) {
    return AnalyticsResponseModel(
      summary: AnalyticsSummaryModel.fromJson(json['summary'] ?? {}),
      timeseries: ((json['timeseries'] as List<dynamic>?) ?? [])
          .map((item) => DailyMetricModel.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}
