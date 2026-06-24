import 'package:flutter/material.dart';
import '../main.dart';
import '../db/database_helper.dart';
import 'dashboard_screen.dart';
import 'sklad_screen.dart';
import 'add_product_screen.dart';
import 'kassa_screen.dart';
import 'wallet_screen.dart';
import 'instalment_screen.dart';
import 'other_screens.dart';
import 'crm_screen.dart';
import 'ai_screen.dart';
import 'social_screen.dart';
import 'sync_screen.dart';
import 'cargo_screen.dart';
import 'returns_screen.dart';
import 'notifications_screen.dart';

class MainScreen extends StatefulWidget {
  final VoidCallback? onSetupPin;
  const MainScreen({super.key, this.onSetupPin});
  @override State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with SingleTickerProviderStateMixin {
  int _idx = 0;
  double _rateCny = 6.7;
  double _rateTmt = 19.7;
  String _lang = 'ru';
  bool _menuOpen = false;
  int _unreadCount = 0;
  late AnimationController _animCtrl;
  late Animation<double> _slideAnim;
  late Animation<double> _fadeAnim;

  static const _nav = [
    {'icon': Icons.dashboard_rounded,              'ru': 'Главная',       'tk': 'Baş'},
    {'icon': Icons.inventory_2_rounded,            'ru': 'Склад',         'tk': 'Ammar'},
    {'icon': Icons.add_circle_rounded,             'ru': 'Добавить',      'tk': 'Goşmak'},
    {'icon': Icons.point_of_sale_rounded,          'ru': 'Касса',         'tk': 'Kassa'},
    {'icon': Icons.account_balance_wallet_rounded, 'ru': 'Кошелёк',       'tk': 'Halta'},
    {'icon': Icons.schedule_rounded,               'ru': 'Рассрочка',     'tk': 'Möhletli'},
    {'icon': Icons.bar_chart_rounded,              'ru': 'Отчёт',         'tk': 'Hasabat'},
    {'icon': Icons.receipt_long_rounded,           'ru': 'Расходы',       'tk': 'Çykdajy'},
    {'icon': Icons.people_rounded,                 'ru': 'Клиенты',       'tk': 'Müşderi'},
    {'icon': Icons.campaign_rounded,               'ru': 'Посты',         'tk': 'Postlar'},
    {'icon': Icons.auto_awesome_rounded,           'ru': 'ИИ',            'tk': 'AI'},
    {'icon': Icons.cloud_sync_rounded,             'ru': 'Синхронизация', 'tk': 'Sinhron.'},
    {'icon': Icons.help_rounded,                   'ru': 'Помощь',           'tk': 'Kömek'},
    {'icon': Icons.undo_rounded,                    'ru': 'Возвраты',         'tk': 'Yzyna'},
    {'icon': Icons.notifications_rounded,           'ru': 'Уведомления',      'tk': 'Habarlar'},
  ];

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
    _slideAnim = Tween<double>(begin: -1.0, end: 0.0)
        .animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic));
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0)
        .animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut));
    _loadSettings();
  }

  @override void dispose() { _animCtrl.dispose(); super.dispose(); }

  Future<void> _loadSettings() async {
    final cny = await DatabaseHelper.instance.getRate('rate_cny');
    final tmt = await DatabaseHelper.instance.getRate('rate_tmt');
    final lang = await DatabaseHelper.instance.getSetting('lang') ?? 'ru';
    final unread = await DatabaseHelper.instance.getUnreadCount();
    // Check notifications on startup
    await DatabaseHelper.instance.checkAndCreateNotifications();
    final newUnread = await DatabaseHelper.instance.getUnreadCount();
    if (mounted) setState(() { _rateCny = cny; _rateTmt = tmt; _lang = lang; _unreadCount = newUnread; });
  }

  void _toggleMenu() {
    setState(() => _menuOpen = !_menuOpen);
    if (_menuOpen) _animCtrl.forward(); else _animCtrl.reverse();
  }
  void _closeMenu() { setState(() => _menuOpen = false); _animCtrl.reverse(); }
  void _navigate(int i) { setState(() => _idx = i); _closeMenu(); }
  String _l(String ru, String tk) => _lang == 'tk' ? tk : ru;

  Widget _screen() {
    switch (_idx) {
      case 0:  return DashboardScreen(rateCny: _rateCny, rateTmt: _rateTmt, lang: _lang);
      case 1:  return SkladScreen(rateCny: _rateCny, rateTmt: _rateTmt, lang: _lang);
      case 2:  return AddProductScreen(rateCny: _rateCny, rateTmt: _rateTmt, lang: _lang);
      case 3:  return KassaScreen(rateCny: _rateCny, rateTmt: _rateTmt, lang: _lang);
      case 4:  return WalletScreen(rateCny: _rateCny, rateTmt: _rateTmt, lang: _lang);
      case 5:  return InstalmentScreen(lang: _lang);
      case 6:  return ReportScreen(lang: _lang);
      case 7:  return ExpensesScreen(lang: _lang);
      case 8:  return CrmScreen(lang: _lang);
      case 9:  return SocialScreen(lang: _lang);
      case 10: return AiScreen(lang: _lang);
      case 11: return SyncScreen(lang: _lang);
      case 12: return GuideScreen(lang: _lang);
      case 13: return ReturnsScreen(lang: _lang);
      case 14: return NotificationsScreen(lang: _lang);
      default: return DashboardScreen(rateCny: _rateCny, rateTmt: _rateTmt, lang: _lang);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MC.bg,
      body: Stack(children: [
        Column(children: [
          _header(),
          Expanded(child: _screen()),
        ]),
        if (_menuOpen)
          GestureDetector(
            onTap: _closeMenu,
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Container(color: Colors.black.withOpacity(0.65)),
            ),
          ),
        AnimatedBuilder(
          animation: _slideAnim,
          builder: (ctx, child) => Transform.translate(
            offset: Offset(MediaQuery.of(ctx).size.width * 0.82 * _slideAnim.value, 0),
            child: child,
          ),
          child: _drawer(),
        ),
      ]),
    );
  }

  Widget _header() {
    final cur = _nav[_idx];
    return SafeArea(bottom: false, child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Row(children: [
        // Menu button
        GestureDetector(
          onTap: _toggleMenu,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 40, height: 40,
            decoration: BoxDecoration(
              color: _menuOpen ? const Color(0x33B8975A) : MC.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _menuOpen ? const Color(0x55B8975A) : MC.border),
            ),
            child: Icon(_menuOpen ? Icons.close_rounded : Icons.menu_rounded,
                size: 18, color: _menuOpen ? MC.gold : MC.textSub),
          ),
        ),
        const SizedBox(width: 10),
        // Logo
        Container(width: 34, height: 34,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [Color(0xFFB8975A), Color(0xFF7A5A2A)],
                begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Center(child: Text('M', style: TextStyle(
              fontSize: 17, color: Colors.white, fontWeight: FontWeight.w800))),
        ),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('MARAL', style: TextStyle(fontSize: 12, color: MC.text,
              fontWeight: FontWeight.w800, letterSpacing: 2)),
          const Text('COLLECTION', style: TextStyle(fontSize: 7, color: MC.muted,
              letterSpacing: 2.5, fontWeight: FontWeight.w500)),
        ]),
        const Spacer(),
        // Section indicator
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: MC.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: MC.border),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(cur['icon'] as IconData, size: 12, color: MC.gold),
            const SizedBox(width: 5),
            Text(_l(cur['ru'] as String, cur['tk'] as String),
                style: const TextStyle(fontSize: 11, color: MC.textSub, fontWeight: FontWeight.w500)),
          ]),
        ),
        const SizedBox(width: 6),
        // Notification bell
        GestureDetector(
          onTap: () {
          setState(() { _idx = 14; _unreadCount = 0; });
          DatabaseHelper.instance.markAllRead();
        },
          child: Stack(children: [
            Container(padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: MC.surface, borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: MC.border)),
              child: const Icon(Icons.notifications_outlined, size: 16, color: MC.muted)),
            if (_unreadCount > 0) Positioned(top: 0, right: 0,
              child: Container(width: 14, height: 14,
                decoration: const BoxDecoration(color: MC.red, shape: BoxShape.circle),
                child: Center(child: Text('$_unreadCount', style: const TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.w700))))),
          ]),
        ),
        const SizedBox(width: 6),
        // Rates
        GestureDetector(
          onTap: _showRateDialog,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
                color: MC.surface, borderRadius: BorderRadius.circular(20),
                border: Border.all(color: MC.border)),
            child: Text('¥${_rateCny.toStringAsFixed(1)} · ${_rateTmt.toStringAsFixed(1)}T',
                style: const TextStyle(fontSize: 9, color: MC.gold, fontWeight: FontWeight.w600)),
          ),
        ),
        const SizedBox(width: 6),
        GestureDetector(
          onTap: () async {
            final n = _lang == 'ru' ? 'tk' : 'ru';
            await DatabaseHelper.instance.setSetting('lang', n);
            if (mounted) setState(() => _lang = n);
          },
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
                color: MC.surface, borderRadius: BorderRadius.circular(20),
                border: Border.all(color: MC.border)),
            child: Text(_lang == 'ru' ? '🇷🇺' : '🇹🇲', style: const TextStyle(fontSize: 14)),
          ),
        ),
      ]),
    ));
  }

  Widget _drawer() {
    return SizedBox(
      width: MediaQuery.of(context).size.width * 0.82,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0xFF0E1224), Color(0xFF090C16)],
          ),
          border: Border(right: BorderSide(color: MC.border)),
        ),
        child: SafeArea(child: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(18, 18, 18, 12), child: Row(children: [
            Container(width: 44, height: 44,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFB8975A), Color(0xFF7A5020)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Center(child: Text('MC', style: TextStyle(
                  fontSize: 14, color: Colors.white, fontWeight: FontWeight.w800)))),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Maral Collection', style: TextStyle(
                  fontSize: 14, color: MC.text, fontWeight: FontWeight.w700)),
              Text(_l('Магазин одежды', 'Egin-eşik dükany'),
                  style: const TextStyle(fontSize: 11, color: MC.textSub)),
            ]),
          ])),
          const Divider(color: MC.border, height: 1),
          Expanded(child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            itemCount: _nav.length,
            itemBuilder: (ctx, i) {
              final active = _idx == i;
              final n = _nav[i];
              return GestureDetector(
                onTap: () => _navigate(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  margin: const EdgeInsets.symmetric(vertical: 2),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: active ? const Color(0x22B8975A) : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: active ? const Color(0x44B8975A) : Colors.transparent),
                  ),
                  child: Row(children: [
                    Container(width: 30, height: 30,
                      decoration: BoxDecoration(
                        color: active ? const Color(0x33B8975A) : MC.surface,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(n['icon'] as IconData, size: 15,
                          color: active ? MC.gold : MC.textSub)),
                    const SizedBox(width: 12),
                    Expanded(child: Text(_l(n['ru'] as String, n['tk'] as String),
                        style: TextStyle(fontSize: 13,
                            color: active ? MC.goldLight : MC.text,
                            fontWeight: active ? FontWeight.w600 : FontWeight.w400))),
                    if (active) Container(width: 5, height: 5,
                        decoration: const BoxDecoration(color: MC.gold, shape: BoxShape.circle)),
                  ]),
                ),
              );
            },
          )),
          Padding(padding: const EdgeInsets.all(12), child: GestureDetector(
            onTap: () { _closeMenu(); _showPinSetup(); },
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: MC.surface, borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: MC.border)),
              child: Row(children: [
                const Icon(Icons.lock_rounded, size: 14, color: MC.textSub),
                const SizedBox(width: 8),
                Text(_l('PIN-код', 'PIN'), style: const TextStyle(fontSize: 12, color: MC.textSub)),
                const Spacer(),
                Text('v2.0', style: TextStyle(fontSize: 10, color: MC.muted.withOpacity(0.5))),
              ]),
            ),
          )),
        ])),
      ),
    );
  }

  void _showPinSetup() {
    showModalBottomSheet(context: context, backgroundColor: MC.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 36, height: 4, decoration: BoxDecoration(color: MC.border, borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 16),
        const Text('🔒 PIN-защита', style: TextStyle(fontSize: 15, color: MC.text, fontWeight: FontWeight.w600)),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: ElevatedButton(
            onPressed: () { Navigator.pop(ctx); widget.onSetupPin?.call(); },
            child: const Text('Установить / Изменить PIN'))),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, child: ElevatedButton(
            onPressed: () async {
              await DatabaseHelper.instance.setSetting('app_pin', '');
              if (mounted) { Navigator.pop(ctx); ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('PIN удалён'))); }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: MC.surface2, foregroundColor: MC.textSub),
            child: const Text('Убрать PIN'))),
      ])));
  }

  void _showRateDialog() {
    final c1 = TextEditingController(text: _rateCny.toString());
    final c2 = TextEditingController(text: _rateTmt.toString());
    showDialog(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: MC.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Курсы валют', style: TextStyle(color: MC.text, fontSize: 15, fontWeight: FontWeight.w600)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: c1, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(color: MC.text),
            decoration: const InputDecoration(labelText: '\$1 = ? ¥')),
        const SizedBox(height: 8),
        TextField(controller: c2, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(color: MC.text),
            decoration: const InputDecoration(labelText: '\$1 = ? TMT')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx),
            child: Text(_l('Отмена','Bes et'), style: const TextStyle(color: MC.textSub))),
        ElevatedButton(onPressed: () async {
              final cny = double.tryParse(c1.text) ?? _rateCny;
              final tmt = double.tryParse(c2.text) ?? _rateTmt;
              await DatabaseHelper.instance.setSetting('rate_cny', cny.toString());
              await DatabaseHelper.instance.setSetting('rate_tmt', tmt.toString());
              if (mounted) { setState(() { _rateCny = cny; _rateTmt = tmt; }); Navigator.pop(ctx); }
            },
            child: Text(_l('Сохранить','Sakla'))),
      ],
    ));
  }
}
