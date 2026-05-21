import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/response_envelope.dart';
import '../../../core/widgets/app_colors_ext.dart';
import '../../../core/widgets/shared_widgets.dart';

class NotificationsView extends StatefulWidget {
  const NotificationsView({super.key});

  @override
  State<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<NotificationsView> {
  final _apiClient = ApiClient();
  final _items = <Map<String, dynamic>>[];
  bool _loading = true;
  bool _unreadOnly = false;
  bool _emailEnabled = true;
  int _unreadCount = 0;
  String? _type;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final query = <String, dynamic>{
      'unread_only': _unreadOnly,
      if (_type != null) 'type': _type,
    };

    final notificationsResponse = await _apiClient.get(
      ApiEndpoints.notifications,
      queryParameters: query,
    );
    final notificationsEnvelope =
        ResponseEnvelope<List<Map<String, dynamic>>>.fromJson(
          notificationsResponse.data,
          (json) => json is List
              ? json.whereType<Map<String, dynamic>>().toList()
              : <Map<String, dynamic>>[],
        );

    final preferencesResponse = await _apiClient.get(
      ApiEndpoints.notificationPreferences,
    );
    final preferencesEnvelope = ResponseEnvelope<Map<String, dynamic>>.fromJson(
      preferencesResponse.data,
      (json) => json is Map<String, dynamic> ? json : <String, dynamic>{},
    );

    if (!mounted) return;
    setState(() {
      _items
        ..clear()
        ..addAll(notificationsEnvelope.data ?? []);
      _unreadCount =
          notificationsEnvelope.meta?['unread_count'] ?? _unreadCount;
      _emailEnabled =
          preferencesEnvelope.data?['email_notifications_enabled'] ??
          _emailEnabled;
      _loading = false;
    });
  }

  Future<void> _markAsRead(String id) async {
    await _apiClient.patch(ApiEndpoints.notification(id));
    await _load();
  }

  Future<void> _markAllRead() async {
    await _apiClient.post(ApiEndpoints.markAllNotificationsRead);
    await _load();
  }

  Future<void> _updateEmailPreference(bool enabled) async {
    setState(() => _emailEnabled = enabled);
    await _apiClient.patch(
      ApiEndpoints.notificationPreferences,
      data: {'email_notifications_enabled': enabled},
    );
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'clap':
        return Icons.back_hand_outlined;
      case 'comment':
        return Icons.chat_bubble_outline_rounded;
      case 'follow':
        return Icons.person_add_alt_1_outlined;
      case 'new_article':
        return Icons.article_outlined;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Bildirimler${_unreadCount > 0 ? ' ($_unreadCount)' : ''}'),
        actions: [
          TextButton(
            onPressed: _unreadCount == 0 ? null : _markAllRead,
            child: const Text('Tümünü okundu yap'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            children: [
              SwitchListTile(
                value: _emailEnabled,
                onChanged: _updateEmailPreference,
                title: const Text('E-posta bildirimleri'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    FilterChip(
                      label: const Text('Okunmamış'),
                      selected: _unreadOnly,
                      onSelected: (value) {
                        setState(() => _unreadOnly = value);
                        _load();
                      },
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<String?>(
                      value: _type,
                      hint: const Text('Tüm türler'),
                      items: const [
                        DropdownMenuItem(
                          value: null,
                          child: Text('Tüm türler'),
                        ),
                        DropdownMenuItem(value: 'clap', child: Text('Clap')),
                        DropdownMenuItem(
                          value: 'comment',
                          child: Text('Yorum'),
                        ),
                        DropdownMenuItem(value: 'follow', child: Text('Takip')),
                        DropdownMenuItem(
                          value: 'new_article',
                          child: Text('Yeni makale'),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() => _type = value);
                        _load();
                      },
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: _items.length,
                        separatorBuilder: (_, _) =>
                            Divider(height: 1, color: context.appColors.border),
                        itemBuilder: (_, index) {
                          final item = _items[index];
                          final id = item['id'] as String;
                          final isRead = item['is_read'] == true;
                          final type = item['type'] ?? '';
                          return ListTile(
                            leading: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                AuthorAvatar(initials: 'N', size: 38),
                                Positioned(
                                  right: -4,
                                  bottom: -4,
                                  child: Container(
                                    width: 18,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      color: context.appColors.bg,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: context.appColors.border,
                                      ),
                                    ),
                                    child: Icon(
                                      _iconFor(type),
                                      size: 11,
                                      color: context.appColors.textSub,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            title: Text(item['title'] ?? ''),
                            subtitle: Text(item['message'] ?? ''),
                            trailing: isRead
                                ? Icon(
                                    Icons.chevron_right,
                                    color: context.appColors.textHint,
                                  )
                                : const Icon(Icons.circle, size: 10),
                            onTap: isRead ? null : () => _markAsRead(id),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
