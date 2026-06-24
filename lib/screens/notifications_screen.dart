import 'package:flutter/material.dart';
import '../main.dart';
import '../db/database_helper.dart';

class NotificationsScreen extends StatefulWidget {
  final String lang;
  const NotificationsScreen({super.key, required this.lang});
  @override State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>> _notifs = [];
  String _l(String ru, String tk) => widget.lang == 'tk' ? tk : ru;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final n = await DatabaseHelper.instance.getNotifications();
    await DatabaseHelper.instance.markAllRead();
    if (mounted) setState(() => _notifs = n);
  }

  Color _typeColor(String t) {
    if (t == 'low_stock') return MC.orange;
    if (t == 'overdue') return MC.red;
    if (t == 'due_soon') return MC.goldLight;
    if (t == 'cargo_short') return MC.orange;
    return MC.muted;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_l('Уведомления', 'Habarnamalar'),
                  style: const TextStyle(fontSize: 14, color: MC.goldLight, fontWeight: FontWeight.w600)),
              TextButton(
                onPressed: () async {
                  await DatabaseHelper.instance.markAllRead();
                  _load();
                },
                child: Text(_l('Все прочитаны', 'Okaldy'),
                    style: const TextStyle(color: MC.gold, fontSize: 12)),
              ),
            ],
          ),
        ),
        Expanded(
          child: _notifs.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🔔', style: TextStyle(fontSize: 48)),
                      const SizedBox(height: 12),
                      Text(_l('Нет уведомлений', 'Habarnamalar yok'),
                          style: const TextStyle(color: MC.muted)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _notifs.length,
                  itemBuilder: (ctx, i) {
                    final n = _notifs[i];
                    final color = _typeColor(n['type'] as String? ?? '');
                    final isRead = (n['is_read'] as int? ?? 0) == 1;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isRead ? MC.surface : MC.surface2,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: isRead ? MC.border : color.withOpacity(0.4))),
                      child: Row(
                        children: [
                          Container(
                              width: 4,
                              height: 40,
                              decoration: BoxDecoration(
                                  color: color,
                                  borderRadius: BorderRadius.circular(2))),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(n['title'] as String? ?? '',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: MC.goldLight,
                                        fontWeight: isRead
                                            ? FontWeight.normal
                                            : FontWeight.w600)),
                                const SizedBox(height: 2),
                                Text(n['body'] as String? ?? '',
                                    style: const TextStyle(
                                        fontSize: 11, color: MC.muted)),
                              ],
                            ),
                          ),
                          Text(
                            (n['created_at'] as String? ?? '').length >= 10
                                ? (n['created_at'] as String).substring(5, 10)
                                : '',
                            style: const TextStyle(
                                fontSize: 10, color: MC.muted)),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
