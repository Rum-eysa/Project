import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/moderation_controller.dart';
import '../models/moderation_queue_item.dart';
import '../models/report_queue_item.dart';
import '../models/user_admin_model.dart';
import '../models/analytics_model.dart';
import '../../auth/controllers/auth_controller.dart';

class ModerationView extends StatefulWidget {
  const ModerationView({super.key});

  @override
  State<ModerationView> createState() => _ModerationViewState();
}

class _ModerationViewState extends State<ModerationView> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  final _ctrl = Get.put(ModerationController());

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authCtrl = Get.find<AuthController>();
    return Obx(() {
      final user = authCtrl.currentUser.value;
      if (user == null || !user.isAdmin) {
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.gpp_bad_rounded, size: 64, color: Colors.red.shade800),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    '403 - Yetkisiz Erişim',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Colors.red.shade800,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Bu yönetim paneline yalnızca yetkili yöneticiler (Admin) erişebilir.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Theme.of(context).hintColor, fontSize: 14),
                  ),
                  const SizedBox(height: 32),
                  FilledButton.icon(
                    onPressed: () => Get.offAllNamed('/home'),
                    icon: const Icon(Icons.home_rounded),
                    label: const Text('Ana Sayfaya Dön'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.deepPurple,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      return Scaffold(
        body: SafeArea(
          child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  const Icon(Icons.shield_rounded, size: 32, color: Colors.deepPurple),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Moderasyon ve Yönetim Paneli',
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                letterSpacing: -0.5,
                              ),
                        ),
                        Text(
                          'Sistem, Topluluk, Üye ve Analitik Yönetimi — US-025, US-026 & US-027',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context).hintColor,
                              ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      _ctrl.fetchQueue();
                      _ctrl.fetchRuleset();
                      _ctrl.fetchReports();
                      _ctrl.fetchUsers(query: _ctrl.userSearchCtrl.text);
                      _ctrl.fetchAnalytics();
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: 'Yenile',
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // TabBar Selector
              Container(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
                      width: 1,
                    ),
                  ),
                ),
                child: TabBar(
                  controller: _tabCtrl,
                  indicatorColor: Colors.deepPurple,
                  labelColor: Colors.deepPurple,
                  unselectedLabelColor: Theme.of(context).hintColor,
                  labelStyle: const TextStyle(fontWeight: FontWeight.bold),
                  tabs: const [
                    Tab(
                      icon: Icon(Icons.analytics_rounded, size: 20),
                      text: 'Platform Analitikleri',
                    ),
                    Tab(
                      icon: Icon(Icons.report_gmailerrorred_rounded, size: 20),
                      text: 'Kullanıcı Raporları',
                    ),
                    Tab(
                      icon: Icon(Icons.manage_accounts_rounded, size: 20),
                      text: 'Kullanıcı Yönetimi',
                    ),
                    Tab(
                      icon: Icon(Icons.psychology_alt_rounded, size: 20),
                      text: 'AI Filtreleme',
                    ),
                    Tab(
                      icon: Icon(Icons.tune_rounded, size: 20),
                      text: 'Moderasyon Kuralları',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Tab Views
              Expanded(
                child: TabBarView(
                  controller: _tabCtrl,
                  children: [
                    _buildAnalyticsTab(),
                    _buildReportsTab(),
                    _buildUsersTab(),
                    _buildQueueTab(),
                    _buildRulesetTab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    });
  }

  // ── US-027: Platform Analitik Sekmesi (Yeni) ──────────────────────────────────

  Widget _buildAnalyticsTab() {
    return Obx(() {
      if (_ctrl.isLoadingAnalytics.value) {
        return const Center(
          child: CircularProgressIndicator(color: Colors.deepPurple),
        );
      }

      final data = _ctrl.analyticsData.value;
      if (data == null) {
        return const Center(
          child: Text('Platform analitik verileri yüklenemedi.'),
        );
      }

      final summary = data.summary;

      return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Filter Range & CSV Export Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // 7/30/90 days selector
                Row(
                  children: [7, 30, 90].map((days) {
                    final isSelected = _ctrl.selectedDays.value == days;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: OutlinedButton(
                        onPressed: () => _ctrl.updateAnalyticsRange(days),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: isSelected ? Colors.deepPurple : Colors.transparent,
                          foregroundColor: isSelected ? Colors.white : Colors.deepPurple,
                          side: const BorderSide(color: Colors.deepPurple),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        child: Text('$days Gün'),
                      ),
                    );
                  }).toList(),
                ),
                // CSV Export button
                FilledButton.icon(
                  onPressed: () => _ctrl.exportAnalyticsCsv(),
                  icon: const Icon(Icons.download_rounded, size: 16),
                  label: const Text('CSV Olarak İndir'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Summary Stats Cards (Grid Layout)
            LayoutBuilder(builder: (ctx, constraints) {
              final cardWidth = (constraints.maxWidth - 48) / 4;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  _buildStatCard(
                    'Aktif Üyeler',
                    summary.totalActiveUsers.toString(),
                    Icons.people_alt_rounded,
                    Colors.blue.shade600,
                    cardWidth,
                  ),
                  _buildStatCard(
                    'Yeni Kayıtlar',
                    summary.newRegistrations.toString(),
                    Icons.person_add_rounded,
                    Colors.orange.shade700,
                    cardWidth,
                  ),
                  _buildStatCard(
                    'Yayınlanan Yazılar',
                    summary.publishedArticles.toString(),
                    Icons.article_rounded,
                    Colors.green.shade600,
                    cardWidth,
                  ),
                  _buildStatCard(
                    'Premium Gelir',
                    '\$${summary.totalRevenue.toStringAsFixed(2)}',
                    Icons.monetization_on_rounded,
                    Colors.pink.shade600,
                    cardWidth,
                  ),
                ],
              );
            }),
            const SizedBox(height: 32),

            // Visual Columns Chart View
            const Text(
              'Günlük Platform Aktiviteleri Grafik Görünümü:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 16),
            _buildCustomAnalyticsChart(data.timeseries),
            const SizedBox(height: 36),

            // Table View
            const Text(
              'Detaylı Platform Analitik Tablosu:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 16),
            _buildAnalyticsTable(data.timeseries),
          ],
        ),
      );
    });
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color, double width) {
    return Container(
      width: width.clamp(160, 400),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: color.withValues(alpha: 0.1),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomAnalyticsChart(List<DailyMetricModel> timeseries) {
    int maxVal = 1;
    for (var day in timeseries) {
      if (day.activeUsers > maxVal) {
        maxVal = day.activeUsers;
      }
    }

    return Container(
      height: 200,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: 0.1)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: timeseries.map((day) {
          final barHeight = (day.activeUsers / maxVal) * 140;
          return Expanded(
            child: Tooltip(
              message: 'Tarih: ${day.date}\nAktif Üye: ${day.activeUsers}\nYeni Üye: ${day.newRegistrations}\nYazı: ${day.publishedArticles}\nGelir: \$${day.revenue}',
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    height: barHeight.clamp(10, 140),
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.deepPurple.shade300, Colors.deepPurple],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    day.date.substring(day.date.length - 2),
                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w500, color: Colors.blueGrey),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildAnalyticsTable(List<DailyMetricModel> timeseries) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: 0.1)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Tarih', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Yeni Üyeler', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Yeni Yazılar', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Aktif Üyeler', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Günlük Gelir', style: TextStyle(fontWeight: FontWeight.bold))),
            ],
            rows: timeseries.reversed.map((day) {
              return DataRow(
                cells: [
                  DataCell(Text(day.date)),
                  DataCell(Text(day.newRegistrations.toString())),
                  DataCell(Text(day.publishedArticles.toString())),
                  DataCell(Text(day.activeUsers.toString())),
                  DataCell(Text('\$${day.revenue.toStringAsFixed(2)}')),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  // ── US-025: Kullanıcı Raporları Sekmesi ──────────────────────────────────────

  Widget _buildReportsTab() {
    return Obx(() {
      if (_ctrl.isLoadingReports.value) {
        return const Center(
          child: CircularProgressIndicator(color: Colors.deepPurple),
        );
      }

      if (_ctrl.reports.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.assignment_turned_in_outlined, size: 64, color: Colors.green.shade400),
              const SizedBox(height: 16),
              Text(
                'Tüm Raporlar Çözüldü!',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text('Kullanıcılar tarafından raporlanmış herhangi bir içerik bulunmuyor.'),
            ],
          ),
        );
      }

      return ListView.builder(
        itemCount: _ctrl.reports.length,
        padding: const EdgeInsets.only(bottom: 24),
        itemBuilder: (ctx, idx) {
          final item = _ctrl.reports[idx];
          return _buildReportCard(item);
        },
      );
    });
  }

  Widget _buildReportCard(ReportQueueItem item) {
    final isPending = item.status == 'pending';
    final isResolved = item.status == 'resolved';
    final isDismissed = item.status == 'dismissed';

    Color statusColor = Colors.grey;
    IconData statusIcon = Icons.info_outline;
    String statusLabel = item.status;

    if (isPending) {
      statusColor = Colors.orange.shade700;
      statusIcon = Icons.pending_actions_rounded;
      statusLabel = 'Bekliyor';
    } else if (isResolved) {
      statusColor = Colors.green.shade600;
      statusIcon = Icons.task_alt_rounded;
      statusLabel = 'Çözüldü';
    } else if (isDismissed) {
      statusColor = Colors.blueGrey;
      statusIcon = Icons.cancel_outlined;
      statusLabel = 'Yoksayıldı';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isPending
              ? statusColor.withValues(alpha: 0.4)
              : Theme.of(context).dividerColor.withValues(alpha: 0.1),
          width: isPending ? 1.5 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 6, color: statusColor),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.person_outline, size: 16, color: Colors.blueGrey),
                              const SizedBox(width: 6),
                              Text(
                                '${item.reporterName} raporladı',
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.blueGrey),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.arrow_right_alt_rounded, size: 16, color: Colors.grey),
                              const SizedBox(width: 8),
                              Text(
                                'Yazar: ${item.authorName}',
                                style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(statusIcon, size: 12, color: statusColor),
                                const SizedBox(width: 4),
                                Text(
                                  statusLabel,
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Article Title
                      Text(
                        item.articleTitle,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),

                      // User reason
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.shade100.withValues(alpha: 0.5)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.report_problem_rounded, size: 14, color: Colors.red),
                                SizedBox(width: 6),
                                Text(
                                  'Kullanıcı Rapor Gerekçesi:',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.red),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.reason,
                              style: const TextStyle(fontSize: 12, height: 1.4, color: Colors.black87),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Embedded Heuristics
                      Row(
                        children: [
                          Icon(Icons.auto_awesome, size: 14, color: Colors.deepPurple.shade300),
                          const SizedBox(width: 6),
                          Text(
                            'AI Risk Skoru: ${item.moderationScore.toStringAsFixed(1)}/100 (${item.moderationStatus.toUpperCase()})',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: item.moderationScore >= 50.0 ? Colors.red.shade700 : Colors.green.shade700,
                            ),
                          ),
                        ],
                      ),

                      if (isPending) ...[
                        const SizedBox(height: 16),
                        // Actions Row (Kaldırma/Uyarı/İptal)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            // İptal (Dismiss)
                            OutlinedButton.icon(
                              onPressed: () => _ctrl.takeReportAction(item.id, 'dismiss'),
                              icon: const Icon(Icons.close_rounded, size: 14),
                              label: const Text('Raporu İptal Et'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.blueGrey,
                                side: const BorderSide(color: Colors.blueGrey),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Uyarı (Warn)
                            ElevatedButton.icon(
                              onPressed: () => _showWarnAuthorDialog(item),
                              icon: const Icon(Icons.warning_amber_rounded, size: 14),
                              label: const Text('Yazarı Uyar'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.amber.shade700,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Kaldır (Remove)
                            ElevatedButton.icon(
                              onPressed: () => _ctrl.takeReportAction(item.id, 'remove'),
                              icon: const Icon(Icons.delete_forever_rounded, size: 14),
                              label: const Text('Yayından Kaldır'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red.shade600,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                            ),
                          ],
                        )
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showWarnAuthorDialog(ReportQueueItem item) {
    final msgCtrl = TextEditingController(
      text: "Yayınladığınız '${item.articleTitle}' başlıklı makaleniz topluluk kurallarımızı ihlal ettiği gerekçesiyle raporlanmıştır. Lütfen içeriğinizi düzenleyin."
    );

    Get.dialog(
      AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.warning_amber_rounded, color: Colors.amber),
            SizedBox(width: 8),
            Text('Yazara Uyarı Gönder'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Yazar (${item.authorName}) bu makale hakkında sistem uyarısı alacaktır. Göndermek istediğiniz uyarı metnini düzenleyebilirsiniz:',
              style: const TextStyle(fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: msgCtrl,
              maxLines: 4,
              decoration: InputDecoration(
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                hintText: 'Uyarı mesajını buraya girin...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () {
              Get.back();
              _ctrl.takeReportAction(item.id, 'warn', warningMessage: msgCtrl.text);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber.shade700, foregroundColor: Colors.white),
            child: const Text('Uyarıyı İlet'),
          ),
        ],
      ),
    );
  }

  // ── US-026: Kullanıcı Yönetimi Sekmesi ───────────────────────────────────────

  Widget _buildUsersTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Search bar
        TextField(
          controller: _ctrl.userSearchCtrl,
          decoration: InputDecoration(
            hintText: 'E-posta veya kullanıcı adı ile ara...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: IconButton(
              icon: const Icon(Icons.clear_rounded),
              onPressed: () {
                _ctrl.userSearchCtrl.clear();
                _ctrl.fetchUsers();
              },
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onChanged: (val) => _ctrl.fetchUsers(query: val),
        ),
        const SizedBox(height: 16),

        // List
        Expanded(
          child: Obx(() {
            if (_ctrl.isLoadingUsers.value) {
              return const Center(
                child: CircularProgressIndicator(color: Colors.deepPurple),
              );
            }

            if (_ctrl.users.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.person_search_rounded, size: 64, color: Colors.grey.shade400),
                    const SizedBox(height: 16),
                    Text(
                      'Sonuç Bulunamadı',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text('Arama kriterlerinize uygun hiçbir kullanıcı hesabı bulunamadı.'),
                  ],
                ),
              );
            }

            return ListView.builder(
              itemCount: _ctrl.users.length,
              itemBuilder: (ctx, idx) {
                final user = _ctrl.users[idx];
                return _buildUserCard(user);
              },
            );
          }),
        ),
      ],
    );
  }

  Widget _buildUserCard(UserAdminModel user) {
    final statusColor = user.isActive ? Colors.green.shade600 : Colors.red.shade600;
    final statusLabel = user.isActive ? 'Aktif' : 'Askıya Alındı';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            // User Avatar Icon
            CircleAvatar(
              radius: 20,
              backgroundColor: user.isActive ? Colors.deepPurple.shade50 : Colors.red.shade50,
              child: Icon(
                user.isActive ? Icons.person_rounded : Icons.block_rounded,
                color: user.isActive ? Colors.deepPurple : Colors.red,
              ),
            ),
            const SizedBox(width: 16),

            // User Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        user.displayName ?? user.username,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '@${user.username}',
                        style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    user.email,
                    style: const TextStyle(fontSize: 13, color: Colors.blueGrey),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        statusLabel,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Actions
            Row(
              children: [
                // Toggle Suspension
                IconButton(
                  icon: Icon(
                    user.isActive ? Icons.lock_open_rounded : Icons.lock_rounded,
                    color: Colors.amber.shade800,
                  ),
                  tooltip: user.isActive ? 'Hesabı Askıya Al' : 'Hesabı Aktifleştir',
                  onPressed: () => _ctrl.toggleSuspendUser(user.id, user.isActive),
                ),
                const SizedBox(width: 4),
                // Irreversible Deletion
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                  tooltip: 'Hesabı Kalıcı Olarak Sil',
                  onPressed: () => _showDeleteUserConfirmation(user),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteUserConfirmation(UserAdminModel user) {
    Get.dialog(
      AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('Kullanıcıyı Kalıcı Olarak Sil?'),
          ],
        ),
        content: Text(
          "DİKKAT: '${user.displayName ?? user.username}' isimli kullanıcı hesabını kalıcı olarak silmek üzeresiniz.\n\nBu işlem GERİ ALINAMAZ. Kullanıcının yazdığı tüm makaleler, yorumlar ve ilişkili tüm veriler tamamen yok olacaktır. Devam etmek istediğinize emin misiniz?",
          style: const TextStyle(fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Vazgeç'),
          ),
          ElevatedButton(
            onPressed: () {
              Get.back();
              _ctrl.deleteUser(user.id);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('Evet, Kalıcı Olarak Sil'),
          ),
        ],
      ),
    );
  }

  // ── Sekme 4: AI Moderasyon Kuyruğu ──────────────────────────────────────────

  Widget _buildQueueTab() {
    return Obx(() {
      if (_ctrl.isLoadingQueue.value) {
        return const Center(
          child: CircularProgressIndicator(color: Colors.deepPurple),
        );
      }

      if (_ctrl.queue.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.check_circle_outline_rounded, size: 64, color: Colors.green.shade400),
              const SizedBox(height: 16),
              Text(
                'Her şey temiz!',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text('Kuyrukta incelenmeyi bekleyen hiçbir makale bulunmuyor.'),
            ],
          ),
        );
      }

      return ListView.builder(
        itemCount: _ctrl.queue.length,
        padding: const EdgeInsets.only(bottom: 24),
        itemBuilder: (ctx, idx) {
          final item = _ctrl.queue[idx];
          return _buildQueueCard(item);
        },
      );
    });
  }

  Widget _buildQueueCard(ModerationQueueItem item) {
    final isFlagged = item.moderationScore >= 50.0;
    Color statusColor;
    IconData statusIcon;
    String statusLabel;

    if (item.moderationScore >= 75.0) {
      statusColor = Colors.red.shade600;
      statusIcon = Icons.report_problem_rounded;
      statusLabel = 'Yüksek Risk (Flagged)';
    } else if (isFlagged) {
      statusColor = Colors.amber.shade700;
      statusIcon = Icons.warning_amber_rounded;
      statusLabel = 'Orta Risk (Flagged)';
    } else {
      statusColor = Colors.green.shade600;
      statusIcon = Icons.check_circle_rounded;
      statusLabel = 'Temiz (Approved)';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isFlagged
              ? statusColor.withValues(alpha: 0.4)
              : Theme.of(context).dividerColor.withValues(alpha: 0.1),
          width: isFlagged ? 1.5 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 6, color: statusColor),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 12,
                                backgroundColor: Colors.deepPurple.shade100,
                                child: Text(
                                  item.authorName.isNotEmpty ? item.authorName[0].toUpperCase() : 'A',
                                  style: const TextStyle(fontSize: 10, color: Colors.deepPurple, fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                item.authorName,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(statusIcon, size: 14, color: statusColor),
                                const SizedBox(width: 4),
                                Text(
                                  statusLabel,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: statusColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      Text(
                        item.title,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),

                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'AI Güvenlik Skoru:',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                              ),
                              Text(
                                '${item.moderationScore.toStringAsFixed(1)} / 100',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: statusColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: item.moderationScore / 100,
                              minHeight: 8,
                              backgroundColor: Colors.grey.shade200,
                              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                            ),
                          ),
                        ],
                      ),

                      if (item.moderationReason != null && item.moderationReason!.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).dividerColor.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.auto_awesome, size: 14, color: Colors.deepPurple),
                                  const SizedBox(width: 6),
                                  Text(
                                    'AI Değerlendirme Analizi:',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.deepPurple.shade700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                item.moderationReason!,
                                style: const TextStyle(fontSize: 12, height: 1.4),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: () => Get.toNamed('/article/${item.id}'),
                            icon: const Icon(Icons.visibility_outlined, size: 16),
                            label: const Text('Makaleyi İncele'),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.deepPurple,
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Obx(() {
                            final remoding = _ctrl.isRemoderating.value;
                            return TextButton.icon(
                              onPressed: remoding ? null : () => _ctrl.remoderate(item.id),
                              icon: remoding
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.deepPurple),
                                    )
                                  : const Icon(Icons.restart_alt_rounded, size: 16),
                              label: const Text('Yeniden Tarat'),
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.deepPurple,
                                visualDensity: VisualDensity.compact,
                              ),
                            );
                          }),
                        ],
                      )
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Sekme 5: Kural Seti Ayarları ────────────────────────────────────────────

  Widget _buildRulesetTab() {
    return Obx(() {
      if (_ctrl.isLoadingRuleset.value) {
        return const Center(
          child: CircularProgressIndicator(color: Colors.deepPurple),
        );
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.deepPurple.shade50.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.deepPurple.shade100),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, color: Colors.deepPurple),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Moderasyon Kural Seti Nedir?',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.deepPurple),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'AI motorunun yayınları otomatik olarak puanlarken takip ettiği kurallar bütünüdür. Aşağıdaki prompt metnini düzenleyerek yasakları, hassas konuları veya clickbait kriterlerini değiştirebilirsiniz. Değişiklikler anında veritabanına kaydedilir ve yeni tüm yazılarda uygulanır.',
                          style: TextStyle(fontSize: 12, height: 1.5, color: Colors.black87),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            const Text(
              'Aktif Sistem Moderasyon Promptu:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _ctrl.rulesetCtrl,
              maxLines: 12,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Kuralları buraya yazın...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                fillColor: Theme.of(context).colorScheme.surface,
                filled: true,
              ),
            ),
            const SizedBox(height: 20),

            Obx(() {
              final saving = _ctrl.isSavingRuleset.value;
              return FilledButton.icon(
                onPressed: saving
                    ? null
                    : () => _ctrl.updateRuleset(_ctrl.rulesetCtrl.text),
                icon: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.save_rounded),
                label: const Text('Kural Setini Güncelle ve Kaydet'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              );
            }),
          ],
        ),
      );
    });
  }
}
