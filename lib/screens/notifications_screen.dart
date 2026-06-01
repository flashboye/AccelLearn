// lib/screens/notifications_screen.dart
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/app_colors.dart';

class NotificationsScreen extends StatefulWidget {
  final String userId;

  const NotificationsScreen({super.key, required this.userId});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _sb = Supabase.instance.client;

  List<Map<String, dynamic>> _notifications = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() => _loading = true);
    try {
      final resp = await _sb
          .from('notifications')
          .select()
          .eq('user_id', widget.userId)
          .order('created_at', ascending: false)
          .limit(50);

      setState(() {
        _notifications = (resp as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
      });

      // Mark all as read
      await _sb
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', widget.userId)
          .eq('is_read', false);
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _deleteNotification(String id) async {
    try {
      await _sb.from('notifications').delete().eq('id', id);
      setState(() => _notifications.removeWhere((n) => n['id'] == id));
    } catch (e) {
      debugPrint("Delete notification error: $e");
    }
  }

  Future<void> _clearAll() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear All Notifications'),
        content: const Text('This will delete all your notifications. Continue?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Clear All', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _sb.from('notifications').delete().eq('user_id', widget.userId);
      setState(() => _notifications.clear());
    } catch (e) {
      debugPrint("Clear notifications error: $e");
    }
  }

  // ── Show full notification in a bottom sheet when tapped ──
  void _openNotification(BuildContext context, Map<String, dynamic> n) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final type = n['type']?.toString() ?? '';
    final icon = _iconForType(type);
    final color = _colorForType(type);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // drag handle
            Center(
              child: Container(
                width: 40, height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: c.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // icon + title row
            Row(
              children: [
                Container(
                  width: 48, height: 48,
                  decoration: BoxDecoration(
                    color: color.withOpacity(isDark ? 0.2 : 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    n['title'] ?? '',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),
            Divider(color: c.divider),
            const SizedBox(height: 12),

            // full body
            Text(
              n['body'] ?? '',
              style: TextStyle(
                fontSize: 15,
                color: c.textSecondary,
                height: 1.6,
              ),
            ),

            const SizedBox(height: 16),

            // timestamp
            Row(
              children: [
                Icon(Icons.access_time, size: 14, color: c.textHint),
                const SizedBox(width: 4),
                Text(
                  _timeAgo(n['created_at']?.toString()),
                  style: TextStyle(fontSize: 12, color: c.textHint),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Delete button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _deleteNotification(n['id'].toString());
                },
                icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                label: const Text('Delete this notification',
                    style: TextStyle(color: Colors.red)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.red),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),

            // safe area bottom padding
            SizedBox(height: MediaQuery.of(context).padding.bottom),
          ],
        ),
      ),
    );
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'quiz_milestone':       return Icons.quiz_outlined;
      case 'premium_expiry':       return Icons.workspace_premium;
      case 'new_question':         return Icons.picture_as_pdf_outlined;
      case 'daily_reminder':       return Icons.local_fire_department;
      case 'purchase':             return Icons.receipt_long_outlined;
      case 'login_attempt':        return Icons.warning_amber_rounded;
      case 'admin_broadcast':      return Icons.campaign_outlined;
      case 'announcement':         return Icons.info_outline;
      case 'warning':              return Icons.error_outline;
      case 'promotion':            return Icons.local_offer_outlined;
      default:                     return Icons.notifications_outlined;
    }
  }

  Color _colorForType(String type) {
    switch (type) {
      case 'quiz_milestone':       return Colors.green;
      case 'premium_expiry':       return Colors.orange;
      case 'new_question':         return Colors.blue;
      case 'daily_reminder':       return Colors.deepOrange;
      case 'purchase':             return Colors.green;
      case 'login_attempt':        return Colors.red;
      case 'admin_broadcast':      return Colors.blue;
      case 'announcement':         return Colors.teal;
      case 'warning':              return Colors.orange;
      case 'promotion':            return Colors.purple;
      default:                     return Colors.grey;
    }
  }

  String _timeAgo(String? createdAt) {
    if (createdAt == null) return '';
    final dt = DateTime.tryParse(createdAt);
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: c.pageBg,
      appBar: AppBar(
        backgroundColor: isDark ? c.surface : cs.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Notifications',
            style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          if (_notifications.isNotEmpty)
            TextButton(
              onPressed: _clearAll,
              child: const Text('Clear All',
                  style: TextStyle(color: Colors.white70)),
            ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: cs.primary))
          : _notifications.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.notifications_none, size: 72, color: c.iconMuted),
                      const SizedBox(height: 12),
                      Text('No notifications yet',
                          style: TextStyle(fontSize: 16, color: c.textSecondary)),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadNotifications,
                  color: cs.primary,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _notifications.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: c.divider),
                    itemBuilder: (_, i) {
                      final n = _notifications[i];
                      final type = n['type']?.toString() ?? '';
                      final isRead = n['is_read'] == true;
                      final icon = _iconForType(type);
                      final color = _colorForType(type);

                      return Dismissible(
                        key: Key(n['id'].toString()),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          color: Colors.red,
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                        onDismissed: (_) => _deleteNotification(n['id'].toString()),

                        // ── FIX: tappable to open detail sheet ──
                        child: InkWell(
                          onTap: () => _openNotification(context, n),
                          child: Container(
                            color: isRead
                                ? c.cardBg
                                : cs.primary.withOpacity(isDark ? 0.08 : 0.04),
                            child: ListTile(
                              leading: Container(
                                width: 42, height: 42,
                                decoration: BoxDecoration(
                                  color: color.withOpacity(isDark ? 0.2 : 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(icon, color: color, size: 20),
                              ),
                              title: Text(
                                n['title'] ?? '',
                                style: TextStyle(
                                  fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                                  fontSize: 14,
                                  color: c.textPrimary,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 2),
                                  Text(
                                    n['body'] ?? '',
                                    style: TextStyle(fontSize: 13, color: c.textSecondary),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _timeAgo(n['created_at']?.toString()),
                                    style: TextStyle(fontSize: 11, color: c.textHint),
                                  ),
                                ],
                              ),
                              trailing: isRead
                                  ? const Icon(Icons.chevron_right,
                                      size: 18, color: Colors.grey)
                                  : Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 8, height: 8,
                                          decoration: BoxDecoration(
                                              color: cs.primary, shape: BoxShape.circle),
                                        ),
                                        const SizedBox(width: 6),
                                        const Icon(Icons.chevron_right,
                                            size: 18, color: Colors.grey),
                                      ],
                                    ),
                              isThreeLine: true,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}