import 'package:flutter/material.dart';
import '../main.dart';
import '../db/database_helper.dart';

class ReturnsScreen extends StatefulWidget {
  final String lang;
  const ReturnsScreen({super.key, required this.lang});
  @override State<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends State<ReturnsScreen> {
  List<Map<String, dynamic>> _returns = [];
  List<Map<String, dynamic>> _allSales = [];
  bool _loading = true;
  String _l(String ru, String tk) => widget.lang == 'tk' ? tk : ru;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final r = await DatabaseHelper.instance.getReturns();
      final s = await DatabaseHelper.instance.getSales();
      if (mounted) setState(() { _returns = r; _allSales = s; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _loading = false; });
    }
  }

  void _showMessage(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? MC.red.withOpacity(0.9) : MC.green.withOpacity(0.9),
      duration: const Duration(seconds: 3)));
  }

  Future<void> _newReturn() async {
    if (_allSales.isEmpty) {
      _showMessage(_l('Нет продаж для возврата', 'Yzyna gaýtarmak üçin satuw ýok'), error: true);
      return;
    }

    Map<String, dynamic>? selectedSale;
    List<Map<String, dynamic>> saleItems = [];
    Map<String, dynamic>? selectedItem;
    int returnQty = 1;
    String reason = '';
    bool toStock = true;

    if (!mounted) return;
    await showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: MC.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, ss) => DraggableScrollableSheet(
        expand: false, initialChildSize: 0.9, minChildSize: 0.5,
        builder: (_, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(16,20,16,30), children: [
          Center(child: Container(width: 36, height: 4, margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(color: MC.border, borderRadius: BorderRadius.circular(2)))),
          Row(children: [
            const Icon(Icons.undo_rounded, color: MC.red, size: 20),
            const SizedBox(width: 8),
            Text(_l('Оформить возврат', 'Yzyna gaýtarmak'),
                style: const TextStyle(fontSize: 15, color: MC.goldLight, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 16),

          // STEP 1: Pick sale
          Text(_l('1. ВЫБЕРИТЕ ПРОДАЖУ', '1. SATUWY SAÝLAŇ'),
              style: const TextStyle(fontSize: 10, color: MC.gold, letterSpacing: 1, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          ..._allSales.take(30).map((sale) {
            final active = selectedSale?['id'] == sale['id'];
            return GestureDetector(
              onTap: () async {
                final items = await DatabaseHelper.instance.getSaleItems(sale['id'] as int);
                ss(() { selectedSale = sale; saleItems = items; selectedItem = null; returnQty = 1; });
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: active ? MC.gold.withOpacity(0.15) : MC.surface2,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: active ? MC.gold : MC.border)),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text((sale['date'] as String? ?? '').substring(0, 16),
                        style: const TextStyle(color: MC.goldPale, fontSize: 12, fontWeight: FontWeight.w500)),
                    Text('${(sale['total'] as num?)?.toStringAsFixed(0) ?? '0'} TMT'
                        '${(sale['inst_client'] as String? ?? '').isNotEmpty ? " · ${sale['inst_client']}" : ""}',
                        style: const TextStyle(color: MC.muted, fontSize: 11)),
                  ])),
                  if (active) const Icon(Icons.check_circle, color: MC.gold, size: 18),
                ]),
              ),
            );
          }),

          // STEP 2: Pick item
          if (saleItems.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(_l('2. ВЫБЕРИТЕ ТОВАР', '2. HARYT SAÝLAŇ'),
                style: const TextStyle(fontSize: 10, color: MC.gold, letterSpacing: 1, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            ...saleItems.map((item) {
              final active = selectedItem?['product_id'] == item['product_id'] &&
                  selectedItem?['size'] == item['size'] &&
                  selectedItem?['color'] == item['color'];
              return GestureDetector(
                onTap: () => ss(() { selectedItem = item; returnQty = 1; }),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: active ? MC.gold.withOpacity(0.15) : MC.surface2,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: active ? MC.gold : MC.border)),
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(item['product_name'] as String? ?? '',
                          style: const TextStyle(color: MC.goldPale, fontSize: 13, fontWeight: FontWeight.w500)),
                      Text([item['size'], item['color'], '${item['qty']} шт', '${item['price']} TMT']
                          .where((s) => s.toString().isNotEmpty && s != 'null').join(' · '),
                          style: const TextStyle(color: MC.muted, fontSize: 11)),
                    ])),
                    if (active) const Icon(Icons.check_circle, color: MC.gold, size: 18),
                  ]),
                ),
              );
            }),
          ],

          // STEP 3: Qty + reason
          if (selectedItem != null) ...[
            const SizedBox(height: 16),
            Text(_l('3. КОЛИЧЕСТВО', '3. SANY'),
                style: const TextStyle(fontSize: 10, color: MC.gold, letterSpacing: 1, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              GestureDetector(
                onTap: () { if (returnQty > 1) ss(() => returnQty--); },
                child: Container(width: 44, height: 44,
                  decoration: BoxDecoration(color: MC.red.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.remove, color: MC.red, size: 24))),
              const SizedBox(width: 24),
              Column(children: [
                Text('$returnQty', style: const TextStyle(fontSize: 40, color: MC.goldLight, fontWeight: FontWeight.w800)),
                Text(_l('шт', 'sany'), style: const TextStyle(color: MC.muted, fontSize: 11)),
              ]),
              const SizedBox(width: 24),
              GestureDetector(
                onTap: () {
                  final max = selectedItem!['qty'] as int? ?? 1;
                  if (returnQty < max) ss(() => returnQty++);
                },
                child: Container(width: 44, height: 44,
                  decoration: BoxDecoration(color: MC.green.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.add, color: MC.green, size: 24))),
            ]),
            const SizedBox(height: 12),
            // To stock toggle
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: MC.surface2, borderRadius: BorderRadius.circular(10)),
              child: Row(children: [
                Expanded(child: Text(_l('Вернуть на склад', 'Ammara gaýtar'),
                    style: const TextStyle(color: MC.goldPale, fontSize: 13))),
                Switch(value: toStock, onChanged: (v) => ss(() => toStock = v), activeColor: MC.green),
              ]),
            ),
            const SizedBox(height: 10),
            TextField(
              onChanged: (v) => reason = v,
              style: const TextStyle(color: MC.goldPale),
              decoration: InputDecoration(
                labelText: _l('Причина (необязательно)', 'Sebäp'),
                labelStyle: const TextStyle(color: MC.muted, fontSize: 13))),
            const SizedBox(height: 14),
            // Summary
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: MC.red.withOpacity(0.07), borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: MC.red.withOpacity(0.3))),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(_l('Возврат клиенту', 'Müşderä'), style: const TextStyle(color: MC.muted, fontSize: 12)),
                  Text('−${((selectedItem!['price'] as num).toDouble() * returnQty).toStringAsFixed(0)} TMT',
                      style: const TextStyle(color: MC.red, fontSize: 15, fontWeight: FontWeight.w700)),
                ]),
                if (toStock) ...[
                  const SizedBox(height: 4),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text(_l('Вернётся на склад', 'Ammara'), style: const TextStyle(color: MC.muted, fontSize: 12)),
                    Text('+$returnQty шт', style: const TextStyle(color: MC.green, fontSize: 13, fontWeight: FontWeight.w600)),
                  ]),
                ],
              ]),
            ),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                  backgroundColor: MC.red.withOpacity(0.75), foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () async {
                await DatabaseHelper.instance.insertReturn({
                  'sale_id': selectedSale!['id'],
                  'product_id': selectedItem!['product_id'],
                  'product_name': selectedItem!['product_name'],
                  'size': selectedItem!['size'] ?? '—',
                  'color': selectedItem!['color'] ?? '',
                  'qty': returnQty,
                  'price': selectedItem!['price'],
                  'reason': reason,
                  'returned_to_stock': toStock ? 1 : 0,
                });
                Navigator.pop(ctx);
                _load();
                _showMessage(_l('✅ Возврат оформлен', '✅ Yzyna gaýtaryldy'));
              },
              icon: const Icon(Icons.undo_rounded, size: 18),
              label: Text(_l('Оформить возврат', 'Yzyna gaýtar')),
            )),
          ],
        ]),
      )),
    );
  }

  double get _totalReturned => _returns.fold(0.0,
      (s, r) => s + ((r['price'] as num).toDouble() * (r['qty'] as int? ?? 1)));

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: MC.gold));

    return Stack(children: [
      Column(children: [
        // Summary
        Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: MC.surface, borderRadius: BorderRadius.circular(14),
              border: Border.all(color: MC.red.withOpacity(0.3))),
          child: Row(children: [
            _stat(_l('ВОЗВРАТОВ', 'YZYNA'), '${_returns.length}', MC.muted),
            Container(width: 1, height: 36, color: MC.border, margin: const EdgeInsets.symmetric(horizontal: 16)),
            _stat(_l('СУММА', 'JEMI'), '−${_totalReturned.toStringAsFixed(0)} TMT', MC.red),
          ]),
        ),
        Expanded(
          child: _returns.isEmpty
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('↩️', style: TextStyle(fontSize: 48)),
                  const SizedBox(height: 12),
                  Text(_l('Vozvraty net', 'Yzyna gaytarma yok'),
                      style: const TextStyle(color: MC.muted, fontSize: 13), textAlign: TextAlign.center),
                ]))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
                  itemCount: _returns.length,
                  itemBuilder: (ctx, i) {
                    final r = _returns[i];
                    final total = (r['price'] as num).toDouble() * (r['qty'] as int? ?? 1);
                    final color = (r['color'] as String? ?? '');
                    final size = (r['size'] as String? ?? '');
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: MC.surface, borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: MC.border)),
                      child: Row(children: [
                        Container(width: 36, height: 36,
                          decoration: BoxDecoration(color: MC.red.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                          child: const Icon(Icons.undo_rounded, color: MC.red, size: 18)),
                        const SizedBox(width: 10),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(r['product_name'] as String? ?? '',
                              style: const TextStyle(color: MC.goldPale, fontSize: 13, fontWeight: FontWeight.w500)),
                          Text([size, color, '${r['qty']} шт']
                              .where((s) => s.isNotEmpty && s != '—').join(' · '),
                              style: const TextStyle(color: MC.muted, fontSize: 11)),
                          if ((r['reason'] as String? ?? '').isNotEmpty)
                            Text(r['reason'] as String, style: const TextStyle(color: MC.muted, fontSize: 10)),
                        ])),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text('−${total.toStringAsFixed(0)} T',
                              style: const TextStyle(color: MC.red, fontSize: 13, fontWeight: FontWeight.w700)),
                          Text((r['created_at'] as String? ?? '').length >= 10
                              ? (r['created_at'] as String).substring(5, 10) : '',
                              style: const TextStyle(color: MC.muted, fontSize: 10)),
                          if ((r['returned_to_stock'] as int? ?? 0) == 1)
                            Text(_l('→ склад', '→ ammar'), style: const TextStyle(color: MC.green, fontSize: 9)),
                        ]),
                      ]),
                    );
                  }),
        ),
      ]),
      // Overlay button (no nested Scaffold)
      Positioned(bottom: 16, left: 16, right: 16,
        child: GestureDetector(
          onTap: _newReturn,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: MC.red.withOpacity(0.75),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(color: MC.red.withOpacity(0.3), blurRadius: 12, offset: const Offset(0,4))]),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.undo_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text(_l('Оформить возврат', 'Yzyna gaýtar'),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
            ]),
          ),
        )),
    ]);
  }

  Widget _stat(String label, String val, Color c) => Expanded(child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontSize: 9, color: MC.muted, letterSpacing: 1)),
      Text(val, style: TextStyle(fontSize: 16, color: c, fontWeight: FontWeight.w700)),
    ]));
}
