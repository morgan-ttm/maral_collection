import 'package:flutter/material.dart';
import '../main.dart';
import '../db/database_helper.dart';

class CargoScreen extends StatefulWidget {
  final double rateCny;
  final double rateTmt;
  final String lang;
  const CargoScreen({super.key, required this.rateCny, required this.rateTmt, required this.lang});
  @override State<CargoScreen> createState() => _CargoScreenState();
}

class _CargoScreenState extends State<CargoScreen> {
  List<Map<String, dynamic>> _orders = [];
  bool _loading = true;
  String _l(String ru, String tk) => widget.lang == 'tk' ? tk : ru;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final o = await DatabaseHelper.instance.getCargoOrders();
      if (mounted) setState(() { _orders = o; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _loading = false; });
    }
  }

  Future<void> _newOrder() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: MC.surface,
      title: Text(_l('Новый заказ', 'Täze sargyt'), style: const TextStyle(color: MC.goldLight, fontSize: 15)),
      content: TextField(controller: ctrl, autofocus: true,
          style: const TextStyle(color: MC.goldPale),
          decoration: InputDecoration(labelText: _l('Название заказа', 'Sargyt ady'),
              hintText: _l('напр. Заказ от 28 мая', '28-nji maý sargyt'))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_l('Отмена','Bes'), style: const TextStyle(color: MC.muted))),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: Text(_l('Создать','Döret'))),
      ],
    ));
    if (name == null || name.isEmpty) return;
    final id = await DatabaseHelper.instance.insertCargoOrder(name, '');
    await _load();
    if (mounted) _openOrder({'id': id, 'name': name, 'status': 'draft', 'total_cny': 0.0});
  }

  void _openOrder(Map<String, dynamic> order) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => CargoOrderScreen(order: order, rateCny: widget.rateCny, rateTmt: widget.rateTmt, lang: widget.lang),
    )).then((_) => _load());
  }

  Color _statusColor(String s) => s == 'received' ? MC.green : s == 'shipped' ? MC.blue : s == 'ordered' ? MC.orange : MC.muted;
  String _statusLabel(String s) {
    if (widget.lang == 'tk') {
      return s == 'received' ? '✅ Alyndy' : s == 'shipped' ? '🚢 Ýolda' : s == 'ordered' ? '📦 Sargaldy' : '📝 Taýýarlanýar';
    }
    return s == 'received' ? '✅ Получено' : s == 'shipped' ? '🚢 Отправлено' : s == 'ordered' ? '📦 Заказано' : '📝 Черновик';
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      _loading ? const Center(child: CircularProgressIndicator(color: MC.gold))
          : _orders.isEmpty
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('📦', style: TextStyle(fontSize: 48)),
              const SizedBox(height: 12),
              Text(_l('Нет заказов\nСоздайте первый заказ из Китая', 'Sargyt ýok\nBirinji sargyt dörediň'),
                  style: const TextStyle(color: MC.muted, fontSize: 13), textAlign: TextAlign.center),
            ]))
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
              itemCount: _orders.length,
              itemBuilder: (ctx, i) {
                final o = _orders[i];
                final status = o['status'] as String? ?? 'draft';
                final totalCny = (o['total_cny'] as num?)?.toDouble() ?? 0;
                final totalTmt = totalCny / widget.rateCny * widget.rateTmt;
                return GestureDetector(
                  onTap: () => _openOrder(o),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: MC.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _statusColor(status).withOpacity(0.3)),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(o['name'] as String? ?? '',
                            style: const TextStyle(fontSize: 14, color: MC.goldLight, fontWeight: FontWeight.w600))),
                        Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: _statusColor(status).withOpacity(0.15), borderRadius: BorderRadius.circular(20)),
                          child: Text(_statusLabel(status), style: TextStyle(fontSize: 10, color: _statusColor(status), fontWeight: FontWeight.w600))),
                      ]),
                      const SizedBox(height: 8),
                      Row(children: [
                        _chip('¥ ${totalCny.toStringAsFixed(0)}', MC.gold),
                        const SizedBox(width: 6),
                        _chip('≈ ${totalTmt.toStringAsFixed(0)} TMT', MC.muted),
                        const Spacer(),
                        Text((o['created_at'] as String? ?? '').length >= 10
                            ? (o['created_at'] as String).substring(0, 10) : '',
                            style: const TextStyle(fontSize: 10, color: MC.muted)),
                      ]),
                    ]),
                  ),
                );
              }),
      // Floating add button
      Positioned(
        bottom: 16, right: 16,
        child: GestureDetector(
          onTap: _newOrder,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(color: MC.gold, borderRadius: BorderRadius.circular(30),
              boxShadow: [BoxShadow(color: MC.gold.withOpacity(0.4), blurRadius: 12, offset: const Offset(0,4))]),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.add, color: Colors.white, size: 22),
              const SizedBox(width: 8),
              Text(_l('Новый заказ', 'Täze sargyt'),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
            ]),
          ),
        ),
      ),
    ]);
  }

  Widget _chip(String t, Color c) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
    child: Text(t, style: TextStyle(fontSize: 11, color: c, fontWeight: FontWeight.w600)),
  );
}

// ===== ORDER DETAIL SCREEN =====
class CargoOrderScreen extends StatefulWidget {
  final Map<String, dynamic> order;
  final double rateCny;
  final double rateTmt;
  final String lang;
  const CargoOrderScreen({super.key, required this.order, required this.rateCny, required this.rateTmt, required this.lang});
  @override State<CargoOrderScreen> createState() => _CargoOrderScreenState();
}

class _CargoOrderScreenState extends State<CargoOrderScreen> {
  List<Map<String, dynamic>> _items = [];
  late String _status;
  String _l(String ru, String tk) => widget.lang == 'tk' ? tk : ru;
  final _sizes = ['—','XS','S','M','L','XL','XXL','3XL'];

  @override
  void initState() {
    super.initState();
    _status = widget.order['status'] as String? ?? 'draft';
    _load();
  }

  Future<void> _load() async {
    final items = await DatabaseHelper.instance.getCargoOrderItems(widget.order['id'] as int);
    if (mounted) setState(() => _items = items);
  }

  Future<void> _addItem() async {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final colorCtrl = TextEditingController();
    String size = 'XL';
    await showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: MC.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) => Padding(
        padding: EdgeInsets.only(left: 16, right: 16, top: 20, bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_l('Добавить товар в заказ', 'Sargyta haryt goş'),
              style: const TextStyle(fontSize: 14, color: MC.goldLight, fontWeight: FontWeight.w600)),
          const SizedBox(height: 14),
          TextField(controller: nameCtrl, style: const TextStyle(color: MC.goldPale),
              decoration: InputDecoration(labelText: _l('Название товара', 'Haryt ady'))),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: colorCtrl, style: const TextStyle(color: MC.goldPale),
                decoration: InputDecoration(labelText: _l('Цвет', 'Reňk')))),
            const SizedBox(width: 8),
            Expanded(child: DropdownButtonFormField<String>(
              value: size,
              dropdownColor: MC.surface2,
              style: const TextStyle(color: MC.goldPale),
              decoration: InputDecoration(labelText: _l('Размер','Ölçeg')),
              items: _sizes.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
              onChanged: (v) => setS(() => size = v!),
            )),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: priceCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(color: MC.goldPale),
                decoration: InputDecoration(labelText: _l('Цена ¥', 'Bahasy ¥')))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: qtyCtrl, keyboardType: TextInputType.number,
                style: const TextStyle(color: MC.goldPale),
                decoration: InputDecoration(labelText: _l('Кол-во', 'Sany')))),
          ]),
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              await DatabaseHelper.instance.addCargoItem(widget.order['id'] as int, {
                'product_name': nameCtrl.text.trim(),
                'color': colorCtrl.text.trim(),
                'size': size,
                'price_cny': double.tryParse(priceCtrl.text) ?? 0,
                'qty': int.tryParse(qtyCtrl.text) ?? 1,
              });
              if (mounted) { Navigator.pop(ctx); _load(); }
            },
            child: Text(_l('Добавить', 'Goş')),
          )),
        ]),
      )),
    );
  }

  // RECEIVE items with partial quantities
  Future<void> _receiveItem(Map<String, dynamic> item) async {
    final ordered = item['qty'] as int? ?? 1;
    final priceCny = (item['price_cny'] as num?)?.toDouble() ?? 0;
    final ctrl = TextEditingController(text: ordered.toString());

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final recv = int.tryParse(ctrl.text) ?? ordered;
          final shortage = (ordered - recv).clamp(0, ordered);
          final refundCny = shortage * priceCny;
          return AlertDialog(
            backgroundColor: MC.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(children: [
              const Icon(Icons.inventory_2_outlined, color: MC.gold, size: 18),
              const SizedBox(width: 8),
              Text(_l('Принять товар', 'Haryt kabul et'),
                  style: const TextStyle(color: MC.goldLight, fontSize: 14)),
            ]),
            content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item['product_name'] as String? ?? '',
                  style: const TextStyle(color: MC.goldPale, fontWeight: FontWeight.w600)),
              Text(
                [item['color'] ?? '', item['size'] ?? '']
                    .where((s) => s.isNotEmpty && s != 'null').join(' · '),
                style: const TextStyle(color: MC.muted, fontSize: 12)),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_l('Заказано', 'Sargaldy'),
                      style: const TextStyle(color: MC.muted, fontSize: 11)),
                  Text('$ordered шт',
                      style: const TextStyle(color: MC.goldLight, fontSize: 20, fontWeight: FontWeight.w700)),
                ])),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_l('Получено (факт)', 'Alnan'),
                      style: const TextStyle(color: MC.muted, fontSize: 11)),
                  TextField(
                    controller: ctrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setS(() {}),
                    style: const TextStyle(color: MC.green, fontSize: 20, fontWeight: FontWeight.w700),
                    decoration: const InputDecoration(
                      border: UnderlineInputBorder(
                          borderSide: BorderSide(color: MC.gold))),
                  ),
                ])),
              ]),
              if (shortage > 0) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: MC.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: MC.red.withOpacity(0.4))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_l('⚠️ Недостача: $shortage шт', '⚠️ Ýetmezçilik: $shortage sany'),
                        style: const TextStyle(color: MC.red, fontSize: 12, fontWeight: FontWeight.w600)),
                    if (priceCny > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        _l('Возврат от поставщика: ¥${refundCny.toStringAsFixed(0)}',
                           'Üpjünçiden yzyna: ¥${refundCny.toStringAsFixed(0)}'),
                        style: const TextStyle(color: MC.orange, fontSize: 11)),
                    ],
                  ]),
                ),
              ] else if (ordered > 1) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: MC.orange.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: MC.orange.withOpacity(0.25))),
                  child: Text(
                    _l('💡 Введите реальное полученное количество',
                       '💡 Hakyky alnan mukdary giriziň'),
                    style: const TextStyle(fontSize: 10, color: MC.orange, height: 1.5)),
                ),
              ],
            ]),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(_l('Отмена', 'Bes'),
                    style: const TextStyle(color: MC.muted))),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.check_circle_outline, size: 16),
                label: Text(recv == ordered
                    ? _l('Принять все', 'Hemmesini al')
                    : _l('Принять $recv шт', '$recv sany al')),
                style: ElevatedButton.styleFrom(
                    backgroundColor: recv < ordered ? MC.orange : null),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed != true) return;
    final actualReceived = int.tryParse(ctrl.text) ?? ordered;
    await DatabaseHelper.instance.receiveCargoItem(
        widget.order['id'] as int, item, actualReceived, widget.rateCny, widget.rateTmt);

    if (actualReceived < ordered) {
      await DatabaseHelper.instance.addNotification(
        'cargo_short',
        '⚠️ Недостача в заказе',
        '${item['product_name']}: заказано $ordered, получено $actualReceived',
        refId: widget.order['id'] as int);
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_l(
          '✅ Принято: $actualReceived шт → склад',
          '✅ Alyndy: $actualReceived sany → ammar')),
        backgroundColor: MC.green.withOpacity(0.9),
      ));
      _load();
    }
  }


  Future<void> _updateStatus(String status) async {
    await DatabaseHelper.instance.updateCargoOrderStatus(widget.order['id'] as int, status);
    if (mounted) setState(() => _status = status);
  }

  double get _totalCny => _items.fold(0, (s, i) => s + ((i['price_cny'] as num?)?.toDouble() ?? 0) * ((i['qty'] as int?) ?? 1));
  double get _totalTmt => _totalCny / widget.rateCny * widget.rateTmt;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MC.bg,
      appBar: AppBar(
        backgroundColor: MC.surface,
        foregroundColor: MC.goldLight,
        title: Text(widget.order['name'] as String? ?? '', style: const TextStyle(fontSize: 15)),
        actions: [
          PopupMenuButton<String>(
            color: MC.surface2,
            icon: const Icon(Icons.more_vert, color: MC.gold),
            onSelected: _updateStatus,
            itemBuilder: (_) => [
              PopupMenuItem(value: 'draft', child: Text(_l('📝 Черновик','📝 Taýýarlanýar'), style: const TextStyle(color: MC.goldPale))),
              PopupMenuItem(value: 'ordered', child: Text(_l('📦 Заказано','📦 Sargaldy'), style: const TextStyle(color: MC.goldPale))),
              PopupMenuItem(value: 'shipped', child: Text(_l('🚢 В пути','🚢 Ýolda'), style: const TextStyle(color: MC.goldPale))),
              PopupMenuItem(value: 'received', child: Text(_l('✅ Получено','✅ Alyndy'), style: const TextStyle(color: MC.goldPale))),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addItem,
        backgroundColor: MC.gold,
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: Column(children: [
        // Summary bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          color: MC.surface,
          child: Row(children: [
            _sumChip('ИТОГО ¥', '${_totalCny.toStringAsFixed(0)}', MC.gold),
            const SizedBox(width: 8),
            _sumChip('≈ TMT', _totalTmt.toStringAsFixed(0), MC.muted),
            const SizedBox(width: 8),
            _sumChip(_l('позиций','haryt'), '${_items.length}', MC.blue),
          ]),
        ),
        const Divider(height: 1, color: MC.border),
        // Status selector
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(children: [
            for (final s in [('draft',_l('Черновик','Taýýar')), ('ordered',_l('Заказано','Sargaldy')),
                             ('shipped',_l('В пути','Ýolda')), ('received',_l('Получено','Alyndy'))])
              GestureDetector(
                onTap: () => _updateStatus(s.$1),
                child: Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _status == s.$1 ? MC.gold.withOpacity(0.2) : MC.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _status == s.$1 ? MC.gold : MC.border),
                  ),
                  child: Text(s.$2, style: TextStyle(fontSize: 11,
                      color: _status == s.$1 ? MC.goldLight : MC.muted,
                      fontWeight: _status == s.$1 ? FontWeight.w600 : FontWeight.normal)),
                ),
              ),
          ]),
        ),
        // Items list
        Expanded(child: _items.isEmpty
          ? Center(child: Text(_l('Нет товаров\nНажмите + чтобы добавить', 'Haryt ýok\n+ basyň'),
              style: const TextStyle(color: MC.muted, fontSize: 13), textAlign: TextAlign.center))
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
              itemCount: _items.length,
              itemBuilder: (ctx, i) {
                final item = _items[i];
                final priceCny = (item['price_cny'] as num?)?.toDouble() ?? 0;
                final qty = item['qty'] as int? ?? 1;
                final color = item['color'] as String? ?? '';
                final size = item['size'] as String? ?? '';
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: MC.surface, borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: MC.border)),
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(item['product_name'] as String? ?? '',
                          style: const TextStyle(color: MC.goldPale, fontSize: 13, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 3),
                      Row(children: [
                        if (color.isNotEmpty) ...[
                          Container(width: 9, height: 9, decoration: BoxDecoration(
                            color: MC.muted, shape: BoxShape.circle)),
                          const SizedBox(width: 4),
                          Text(color, style: const TextStyle(color: MC.muted, fontSize: 11)),
                          const SizedBox(width: 8),
                        ],
                        if (size.isNotEmpty && size != '—')
                          Text(size, style: const TextStyle(color: MC.muted, fontSize: 11)),
                      ]),
                      const SizedBox(height: 4),
                      Row(children: [
                        Text('¥${priceCny.toStringAsFixed(0)} × $qty = ¥${(priceCny*qty).toStringAsFixed(0)}',
                            style: const TextStyle(color: MC.gold, fontSize: 11, fontWeight: FontWeight.w600)),
                      ]),
                    ])),
                    // Receive button
                    if (_status == 'shipped' || _status == 'ordered')
                      GestureDetector(
                        onTap: () => _receiveItem(item),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: MC.green.withOpacity(0.15), borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: MC.green.withOpacity(0.4))),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.inventory_2_outlined, size: 16, color: MC.green),
                            const SizedBox(height: 2),
                            Text(_l('Принять','Kabul'), style: const TextStyle(fontSize: 9, color: MC.green, fontWeight: FontWeight.w600)),
                          ]),
                        ),
                      ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () async {
                        await DatabaseHelper.instance.deleteCargoItem(item['id'] as int, widget.order['id'] as int);
                        _load();
                      },
                      child: Container(padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(color: MC.red.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                        child: const Icon(Icons.close, size: 14, color: MC.red)),
                    ),
                  ]),
                );
              })),
      ]),
    );
  }

  Widget _sumChip(String label, String val, Color c) => Column(mainAxisSize: MainAxisSize.min, children: [
    Text(label, style: const TextStyle(fontSize: 8, color: MC.muted, letterSpacing: 0.5)),
    Text(val, style: TextStyle(fontSize: 14, color: c, fontWeight: FontWeight.w700)),
  ]);
}
