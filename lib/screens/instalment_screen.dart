import 'package:flutter/material.dart';
import '../main.dart';
import '../db/database_helper.dart';

class InstalmentScreen extends StatefulWidget {
  final String lang;
  const InstalmentScreen({super.key, required this.lang});
  @override State<InstalmentScreen> createState() => _InstalmentScreenState();
}

class _InstalmentScreenState extends State<InstalmentScreen> {
  List<Map<String, dynamic>> _items = [];
  String _filter = 'active'; // active, overdue, paid, all
  String _l(String ru, String tk) => widget.lang == 'tk' ? tk : ru;

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final data = await DatabaseHelper.instance.getInstalments();
    if (mounted) setState(() => _items = data);
  }

  List<Map<String, dynamic>> get _filtered {
    final now = DateTime.now();
    switch (_filter) {
      case 'overdue':
        return _items.where((i) {
          if ((i['paid'] as int? ?? 0) == 1) return false;
          final due = i['due_date'] as String?;
          if (due == null || due.isEmpty) return false;
          try { return DateTime.parse(due).isBefore(now); } catch(_) { return false; }
        }).toList();
      case 'paid': return _items.where((i) => (i['paid'] as int? ?? 0) == 1).toList();
      case 'active': return _items.where((i) => (i['paid'] as int? ?? 0) == 0).toList();
      default: return _items;
    }
  }

  bool _isOverdue(Map<String, dynamic> inst) {
    if ((inst['paid'] as int? ?? 0) == 1) return false;
    final due = inst['due_date'] as String?;
    if (due == null || due.isEmpty) return false;
    try { return DateTime.parse(due).isBefore(DateTime.now()); } catch(_) { return false; }
  }

  bool _isDueSoon(Map<String, dynamic> inst) {
    if ((inst['paid'] as int? ?? 0) == 1) return false;
    final due = inst['due_date'] as String?;
    if (due == null || due.isEmpty) return false;
    try {
      final d = DateTime.parse(due);
      final diff = d.difference(DateTime.now()).inDays;
      return diff >= 0 && diff <= 3;
    } catch(_) { return false; }
  }

  Future<void> _payFull(Map<String, dynamic> inst) async {
    final bal = await DatabaseHelper.instance.getWalletBalance();
    await DatabaseHelper.instance.payInstalment(inst['id'] as int, (inst['remaining'] as num).toDouble(), bal);
    _load();
  }

  Future<void> _payPartial(Map<String, dynamic> inst) async {
    final ctrl = TextEditingController();
    final amount = await showDialog<double>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: MC.surface,
      title: Text(_l('Частичная оплата', 'Bölekleýin töleg'), style: const TextStyle(color: MC.goldLight, fontSize: 14)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('${_l('Остаток', 'Galyndy')}: ${(inst['remaining'] as num).toStringAsFixed(0)} TMT',
            style: const TextStyle(color: MC.muted, fontSize: 13)),
        const SizedBox(height: 10),
        TextField(controller: ctrl, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autofocus: true, style: const TextStyle(color: MC.goldPale),
            decoration: InputDecoration(labelText: _l('Сумма оплаты (TMT)', 'Töleg mukdary (TMT)'))),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_l('Отмена','Bes'), style: const TextStyle(color: MC.muted))),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx, double.tryParse(ctrl.text)),
          child: Text(_l('Принять','Kabul et'))),
      ],
    ));
    if (amount == null || amount <= 0) return;
    final bal = await DatabaseHelper.instance.getWalletBalance();
    await DatabaseHelper.instance.payInstalment(inst['id'] as int, amount, bal);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final active = _items.where((i) => (i['paid'] as int? ?? 0) == 0).toList();
    final overdue = active.where(_isOverdue).toList();
    final dueSoon = active.where(_isDueSoon).toList();
    final totalDebt = active.fold(0.0, (s, i) => s + (i['remaining'] as num).toDouble());
    final totalExpected = _items.fold(0.0, (s, i) => s + (i['total'] as num).toDouble());

    return SingleChildScrollView(padding: const EdgeInsets.all(12), child: Column(children: [
      // Summary cards
      Row(children: [
        Expanded(child: _statCard(_l('Активных', 'Işjeň'), '${active.length}', _l('рассрочек', 'möhletli'))),
        const SizedBox(width: 8),
        Expanded(child: _statCard(_l('Долг', 'Bergisi'), totalDebt.toStringAsFixed(0), 'TMT', MC.orange)),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: _statCard(_l('Просрочено', 'Möhleti geçen'), '${overdue.length}', _l('шт', 'sany'), MC.red)),
        const SizedBox(width: 8),
        Expanded(child: _statCard(_l('Срок скоро', 'Möhleti ýakyn'), '${dueSoon.length}', _l('через 3 дня', '3 günde'), MC.goldLight)),
      ]),
      const SizedBox(height: 10),

      // Overdue alert
      if (overdue.isNotEmpty)
        Container(
          width: double.infinity, margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: MC.red.withOpacity(0.1), borderRadius: BorderRadius.circular(12),
              border: Border.all(color: MC.red.withOpacity(0.4))),
          child: Row(children: [
            const Icon(Icons.warning_rounded, color: MC.red, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(
              _l('${overdue.length} рассрочек просрочено! Общая сумма: ${overdue.fold(0.0, (s,i) => s+(i['remaining'] as num).toDouble()).toStringAsFixed(0)} TMT',
                 '${overdue.length} möhletli töleg geçdi! Jemi: ${overdue.fold(0.0, (s,i) => s+(i['remaining'] as num).toDouble()).toStringAsFixed(0)} TMT'),
              style: const TextStyle(color: MC.red, fontSize: 12, fontWeight: FontWeight.w500))),
          ]),
        ),

      // Filter tabs
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final tab in [('active', _l('Активные','Işjeň')), ('overdue', _l('Просрочены','Geçen')),
                             ('paid', _l('Оплачены','Tölenilen')), ('all', _l('Все','Ählisi'))])
            GestureDetector(
              onTap: () => setState(() => _filter = tab.$1),
              child: Container(
                margin: const EdgeInsets.only(right: 6, bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _filter == tab.$1 ? MC.gold.withOpacity(0.2) : MC.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _filter == tab.$1 ? MC.gold : MC.border)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(tab.$2, style: TextStyle(fontSize: 11,
                      color: _filter == tab.$1 ? MC.goldLight : MC.muted,
                      fontWeight: _filter == tab.$1 ? FontWeight.w600 : FontWeight.normal)),
                  if (tab.$1 == 'overdue' && overdue.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    Container(width: 16, height: 16, decoration: const BoxDecoration(color: MC.red, shape: BoxShape.circle),
                        child: Center(child: Text('${overdue.length}', style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700)))),
                  ],
                ]),
              ),
            ),
        ]),
      ),

      // List
      if (_filtered.isEmpty)
        Container(padding: const EdgeInsets.all(20),
          child: Text(_l('Нет рассрочек', 'Möhletli ýok'), style: const TextStyle(color: MC.muted), textAlign: TextAlign.center))
      else
        ..._filtered.map((inst) {
          final isPaid = (inst['paid'] as int? ?? 0) == 1;
          final overdue_ = _isOverdue(inst);
          final dueSoon_ = _isDueSoon(inst);
          final borderColor = isPaid ? MC.green.withOpacity(0.3)
              : overdue_ ? MC.red.withOpacity(0.5)
              : dueSoon_ ? MC.orange.withOpacity(0.5)
              : MC.border;
          return Card(
            color: MC.surface, margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: borderColor)),
            child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(inst['client_name'] as String? ?? '',
                    style: const TextStyle(color: MC.goldLight, fontWeight: FontWeight.w600, fontSize: 14))),
                if (isPaid)
                  _badge(_l('✅ Оплачено','✅ Tölenildi'), MC.green)
                else if (overdue_)
                  _badge(_l('🔴 Просрочено','🔴 Geçdi'), MC.red)
                else if (dueSoon_)
                  _badge(_l('🟡 Скоро','🟡 Ýakyn'), MC.orange)
                else
                  _badge(_l('⏳ Активна','⏳ Işjeň'), MC.muted),
              ]),
              const SizedBox(height: 4),
              if ((inst['client_phone'] as String? ?? '').isNotEmpty)
                Text(inst['client_phone'] as String, style: const TextStyle(color: MC.muted, fontSize: 12)),
              const SizedBox(height: 8),
              Row(children: [
                _infoCol(_l('Итого','Jemi'), '${(inst['total'] as num).toStringAsFixed(0)} T'),
                _infoCol(_l('Взнос','Töleg'), '${(inst['down_payment'] as num).toStringAsFixed(0)} T'),
                _infoCol(_l('Остаток','Galyndy'), '${(inst['remaining'] as num).toStringAsFixed(0)} T',
                    color: isPaid ? MC.green : MC.orange),
                if ((inst['due_date'] as String? ?? '').isNotEmpty)
                  _infoCol(_l('Дата','Möhlet'), ((inst['due_date'] as String?) ?? '').length >= 10 ? (inst['due_date'] as String).substring(0,10) : (inst['due_date'] ?? '—'),
                      color: overdue_ ? MC.red : dueSoon_ ? MC.orange : MC.muted),
              ]),
              if (!isPaid) ...[
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: OutlinedButton(
                    onPressed: () => _payPartial(inst),
                    style: OutlinedButton.styleFrom(foregroundColor: MC.gold, side: const BorderSide(color: MC.border),
                        padding: const EdgeInsets.symmetric(vertical: 8)),
                    child: Text(_l('Частично','Bölekleýin'), style: const TextStyle(fontSize: 12)),
                  )),
                  const SizedBox(width: 8),
                  Expanded(child: ElevatedButton(
                    onPressed: () => _payFull(inst),
                    style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 8)),
                    child: Text(_l('Всю сумму','Doly töle'), style: const TextStyle(fontSize: 12)),
                  )),
                ]),
              ],
            ])),
          );
        }),
    ]));
  }

  Widget _statCard(String label, String val, String unit, [Color? c]) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: MC.surface, borderRadius: BorderRadius.circular(12),
        border: Border.all(color: (c ?? MC.gold).withOpacity(0.3))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontSize: 10, color: MC.muted)),
      Text(val, style: TextStyle(fontSize: 22, color: c ?? MC.goldLight, fontWeight: FontWeight.w700)),
      Text(unit, style: const TextStyle(fontSize: 10, color: MC.muted)),
    ]),
  );

  Widget _infoCol(String label, String val, {Color? color}) => Expanded(child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontSize: 9, color: MC.muted)),
      Text(val, style: TextStyle(fontSize: 12, color: color ?? MC.goldPale, fontWeight: FontWeight.w500)),
    ]));

  Widget _badge(String text, Color c) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: c.withOpacity(0.15), borderRadius: BorderRadius.circular(20)),
    child: Text(text, style: TextStyle(fontSize: 10, color: c, fontWeight: FontWeight.w600)));
}
