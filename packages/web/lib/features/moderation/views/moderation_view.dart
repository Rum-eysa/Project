import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/moderation_controller.dart';
import '../models/moderation_queue_item.dart';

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
    _tabCtrl = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                  const Icon(Icons.shield_outlined, size: 32, color: Colors.deepPurple),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AI Destekli İçerik Moderasyonu',
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                letterSpacing: -0.5,
                              ),
                        ),
                        Text(
                          'Admin Moderasyon Paneli — US-032',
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
                      icon: Icon(Icons.queue_play_next_rounded, size: 20),
                      text: 'Moderasyon Kuyruğu',
                    ),
                    Tab(
                      icon: Icon(Icons.rule_folder_outlined, size: 20),
                      text: 'Kural Seti Ayarları',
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
  }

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
    // Risk score coloring & status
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
        boxShadow: [
          if (isFlagged)
            BoxShadow(
              color: statusColor.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Risk Color Line
              Container(width: 6, color: statusColor),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top row: Author & Badge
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

                      // Article Title
                      Text(
                        item.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Risk Meter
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

                      // Actions Row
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

            // Form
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

            // Submit Button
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
