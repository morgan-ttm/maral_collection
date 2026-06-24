import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'dart:io';
import '../main.dart';
import '../db/database_helper.dart';

class SkladScreen extends StatefulWidget {
  final double rateCny, rateTmt;
  final String lang;
  const SkladScreen({super.key, required this.rateCny, required this.rateTmt, required this.lang});
  @override
  State<SkladScreen> createState() => _SkladScreenState();
}

class _SkladScreenState extends State<SkladScreen> {
  List<Map<String, dynamic>> _products = [];
  String _search = '';
  bool _loading = true;
  String _sortBy = 'date_new'; // date_new, date_old, name, qty_low, qty_high
  String _statusFilter = 'all'; // all, in_stock, in_transit, low
  DateTime? _dateFrom;
  DateTime? _dateTo;

  @override
  void initState() { super.initState(); _load(); }

  int _qtyOf(Map<String, dynamic> p) {
    if (p['no_size'] == 1) return (p['qty_simple'] as int?) ?? 0;
    return ['qty_xs','qty_s','qty_m','qty_l','qty_xl','qty_xxl','qty_3xl','qty_4xl','qty_5xl']
        .fold(0, (s, k) => s + ((p[k] as int?) ?? 0));
  }

  Future<void> _load() async {
    final data = _search.isEmpty
        ? await DatabaseHelper.instance.getAllProducts()
        : await DatabaseHelper.instance.searchProducts(_search);
    setState(() {
      // Hide in_stock items with 0 qty (sold out / already accepted)
      // Keep in_transit items visible even if qty=0 (will be received)
      // Show all products; 0-qty in_stock only shown in 'empty' filter
      _products = data;
      _loading = false;
    });
  }

  // Apply sort + status filter to products list
  List<Map<String, dynamic>> get _sorted {
    var list = List<Map<String, dynamic>>.from(_products);
    // Date range filter
    if (_dateFrom != null || _dateTo != null) {
      list = list.where((p) {
        final raw = (p['cargo_date'] ?? p['created_at'] ?? '') as String;
        if (raw.length < 10) return false;
        final d = DateTime.tryParse(raw.substring(0, 10));
        if (d == null) return false;
        // Compare at day level only (ignore time)
        final dDay = DateTime(d.year, d.month, d.day);
        if (_dateFrom != null) {
          final from = DateTime(_dateFrom!.year, _dateFrom!.month, _dateFrom!.day);
          if (dDay.isBefore(from)) return false;
        }
        if (_dateTo != null) {
          final to = DateTime(_dateTo!.year, _dateTo!.month, _dateTo!.day);
          if (dDay.isAfter(to)) return false;
        }
        return true;
      }).toList();
    }
    // Status filter
    if (_statusFilter == 'in_stock') {
      list = list.where((p) => (p['status'] as String? ?? 'in_stock') == 'in_stock').toList();
    } else if (_statusFilter == 'in_transit') {
      list = list.where((p) => p['status'] == 'in_transit').toList();
    } else if (_statusFilter == 'low') {
      list = list.where((p) => (p['status'] as String? ?? 'in_stock') == 'in_stock'
          && _getProductTotalQty(p) <= (p['min_stock'] as int? ?? 2)
          && _getProductTotalQty(p) > 0).toList();
    }
    // Sort
    int cmpDate(a, b) {
      final da = (a['created_at'] as String?) ?? (a['cargo_date'] as String?) ?? '';
      final dbb = (b['created_at'] as String?) ?? (b['cargo_date'] as String?) ?? '';
      return da.compareTo(dbb);
    }
    switch (_sortBy) {
      case 'date_new': list.sort((a,b) => cmpDate(b,a)); break;
      case 'date_old': list.sort((a,b) => cmpDate(a,b)); break;
      case 'name': list.sort((a,b) => (a['name'] as String? ?? '').compareTo(b['name'] as String? ?? '')); break;
      case 'qty_low': list.sort((a,b) => _getProductTotalQty(a).compareTo(_getProductTotalQty(b))); break;
      case 'qty_high': list.sort((a,b) => _getProductTotalQty(b).compareTo(_getProductTotalQty(a))); break;
    }
    return list;
  }

  int _totalQty() => _products
      .where((p) => (p['status'] as String? ?? 'in_stock') == 'in_stock')
      .fold(0, (s, p) => s + _getProductTotalQty(p));
  double _totalValue() => _products
      .where((p) => (p['status'] as String? ?? 'in_stock') == 'in_stock')
      .fold(0.0, (s, p) => s + _getProductTotalQty(p) * (p['sell_price'] as num).toDouble());
  double _expectedProfit() => _products
      .where((p) => (p['status'] as String? ?? 'in_stock') == 'in_stock')
      .fold(0.0, (s, p) => s + _getProductTotalQty(p) * ((p['sell_price'] as num) - (p['tmt_cost'] as num)).toDouble());
  int _lowStockCount() => _products.where((p) {
    final status = p['status'] as String? ?? 'in_stock';
    if (status != 'in_stock') return false;
    final qty = _getProductTotalQty(p);
    return qty > 0 && qty <= (p['min_stock'] as int? ?? 2);
  }).length;

  int _getProductTotalQty(Map<String, dynamic> p) {
    if (p['no_size'] == 1) return (p['qty_simple'] as int? ?? 0);
    return ['qty_xs','qty_s','qty_m','qty_l','qty_xl','qty_xxl','qty_3xl','qty_4xl','qty_5xl']
        .fold(0, (s, k) => s + (p[k] as int? ?? 0));
  }

  List<String> _getSizes(Map<String, dynamic> p) {
    if (p['no_size'] == 1) return [];
    final keys = {'XS':'qty_xs','S':'qty_s','M':'qty_m','L':'qty_l','XL':'qty_xl','XXL':'qty_xxl','3XL':'qty_3xl','4XL':'qty_4xl','5XL':'qty_5xl'};
    return keys.entries.where((e) => (p[e.value] as int? ?? 0) > 0)
        .map((e) => '${e.key}:${p[e.value]}').toList();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      color: MC.gold,
      child: _loading
          ? const Center(child: CircularProgressIndicator(color: MC.gold))
          : SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                _buildStats(),
                const SizedBox(height: 8),
                _buildSearch(),
                const SizedBox(height: 8),
                // Sort & filter bar
                _buildSortBar(),
                const SizedBox(height: 8),
                // If filter/sort active (not default), show flat sorted list
                if (_statusFilter != 'all' || _sortBy != 'date_new')
                  ..._sorted.map(_buildProductCard)
                else
                ...() {
                  final transit = _products.where((p) => p['status'] == 'in_transit').toList();
                  final reserved = _products.where((p) => p['status'] == 'reserved').toList();
                  final inStock = _products.where((p) => (p['status'] as String? ?? 'in_stock') == 'in_stock' && _qtyOf(p) > 0).toList();
                  return [
                    if (transit.isNotEmpty) ...[
                      Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                        child: Row(children: [
                          const Text('🚚', style: TextStyle(fontSize: 13)),
                          const SizedBox(width: 6),
                          Text(widget.lang == 'tk' ? 'Ýolda (satylmaýar)' : 'В пути (недоступно)',
                              style: const TextStyle(fontSize: 11, color: MC.orange, fontWeight: FontWeight.w600)),
                          const SizedBox(width: 6),
                          Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: MC.orange.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
                            child: Text('${transit.length}', style: const TextStyle(fontSize: 10, color: MC.orange, fontWeight: FontWeight.w700))),
                        ])),
                      ...transit.map(_buildProductCard),
                    ],
                    if (reserved.isNotEmpty) ...[
                      Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                        child: Row(children: [
                          const Text('🔒', style: TextStyle(fontSize: 13)),
                          const SizedBox(width: 6),
                          Text(widget.lang == 'tk' ? 'Bronlanan' : 'Забронировано',
                              style: const TextStyle(fontSize: 11, color: MC.goldLight, fontWeight: FontWeight.w600)),
                        ])),
                      ...reserved.map(_buildProductCard),
                    ],
                    if (inStock.isNotEmpty) ...[
                      Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                        child: Row(children: [
                          const Text('✅', style: TextStyle(fontSize: 13)),
                          const SizedBox(width: 6),
                          Text(widget.lang == 'tk' ? 'Ammarda' : 'На складе',
                              style: TextStyle(fontSize: 11, color: MC.green, fontWeight: FontWeight.w600)),
                          const SizedBox(width: 6),
                          Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: MC.green.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
                            child: Text('${inStock.length}', style: const TextStyle(fontSize: 10, color: MC.green, fontWeight: FontWeight.w700))),
                        ])),
                      ...inStock.map(_buildProductCard),
                    ],
                  ];
                }(),
                if (_products.isEmpty)
                  Center(child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(widget.lang == 'tk' ? 'Haryt ýok' : 'Товаров нет — добавьте первый!',
                        style: const TextStyle(color: MC.muted)),
                  )),
              ]),
            ),
    );
  }

  Widget _buildStats() {
    return GridView.count(
      crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 2.2,
      children: [
        _statCard(widget.lang == 'tk' ? 'Ammarda' : 'На складе', _totalQty().toString(), widget.lang == 'tk' ? 'haryt' : 'позиций', MC.goldLight),
        _statCard(widget.lang == 'tk' ? 'Gymmaty' : 'Стоимость', _totalValue().toStringAsFixed(0), 'TMT', MC.goldLight),
        _statCard(widget.lang == 'tk' ? 'Garaş. girdeji' : 'Ожид. прибыль', _expectedProfit().toStringAsFixed(0), 'TMT', MC.goldLight),
        _statCard(widget.lang == 'tk' ? 'Az galdy' : 'Мало остатков', _lowStockCount().toString(), widget.lang == 'tk' ? 'haryt' : 'товаров', MC.orange),
        _statCard(widget.lang == 'tk' ? 'Ýolda' : 'В пути', _products.where((p) => p['status'] == 'in_transit').length.toString(), widget.lang == 'tk' ? 'haryt' : 'позиций', MC.goldLight),
      ],
    );
  }

  Widget _statCard(String label, String value, String unit, Color valueColor) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: MC.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: MC.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(label, style: const TextStyle(fontSize: 11, color: MC.muted)),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500, color: valueColor)),
        Text(unit, style: const TextStyle(fontSize: 10, color: MC.muted)),
      ]),
    );
  }

  Widget _buildSearch() {
    return TextField(
      onChanged: (v) { _search = v; _load(); },
      style: const TextStyle(color: MC.goldPale),
      decoration: InputDecoration(
        hintText: widget.lang == 'tk' ? 'Gözleg...' : 'Поиск товара...',
        prefixIcon: const Icon(Icons.search, color: MC.muted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
    );
  }

  Widget _buildPhotoThumb(Map<String, dynamic> p) {
    final photos = [p['photo'], p['photo2'], p['photo3']]
        .where((ph) => ph != null && (ph as String).isNotEmpty)
        .cast<String>().toList();
    if (photos.isEmpty) {
      return Container(width: 70, height: 70,
          decoration: BoxDecoration(color: MC.surface2, borderRadius: BorderRadius.circular(9)),
          child: const Center(child: Text('👗', style: TextStyle(fontSize: 28))));
    }
    return GestureDetector(
      onTap: () => _showPhotoGallery(context, photos, p['name']?.toString() ?? ''),
      child: SizedBox(width: 70, height: 70,
        child: Stack(children: [
          ClipRRect(borderRadius: BorderRadius.circular(9),
              child: AppImage(path: photos[0], fit: BoxFit.cover, width: 70, height: 70)),
          if (photos.length > 1)
            Positioned(bottom: 2, right: 2, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
              child: Text('+${photos.length}', style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700)))),
          Positioned(top: 2, right: 2, child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(4)),
            child: const Icon(Icons.zoom_in, size: 10, color: Colors.white))),
        ]),
      ),
    );
  }

  void _showPhotoGallery(BuildContext ctx, List<String> photos, String name) {
    int current = 0;
    showDialog(context: ctx, barrierColor: Colors.black87, builder: (dctx) =>
      StatefulBuilder(builder: (dctx, setSt) => GestureDetector(
        onTap: () => Navigator.pop(dctx),
        onHorizontalDragEnd: (d) {
          if (d.primaryVelocity! < 0 && current < photos.length - 1) setSt(() => current++);
          else if (d.primaryVelocity! > 0 && current > 0) setSt(() => current--);
        },
        child: Dialog(backgroundColor: Colors.transparent, insetPadding: const EdgeInsets.all(12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ClipRRect(borderRadius: BorderRadius.circular(14),
                child: AppImage(path: photos[current], fit: BoxFit.contain, width: double.infinity, height: 400)),
            if (photos.length > 1) ...[
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(photos.length, (i) =>
                Container(width: i == current ? 20 : 7, height: 7, margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: i == current ? MC.gold : MC.muted.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(4))))),
            ],
            const SizedBox(height: 8),
            Text(name, style: const TextStyle(color: MC.goldPale, fontSize: 12)),
          ]),
        ),
      )),
    );
  }

  Widget _buildSortBar() {
    String l(String ru, String tk) => widget.lang == 'tk' ? tk : ru;
    final hasDateFilter = _dateFrom != null || _dateTo != null;
    final fmt = (DateTime? d) => d == null ? '' : '${d.day.toString().padLeft(2,'0')}.${d.month.toString().padLeft(2,'0')}.${d.year}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Status filters
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          _filterChip(l('Все','Ählisi'), 'all', _statusFilter, (v) => setState(() => _statusFilter = v)),
          _filterChip(l('✅ Есть','✅ Bar'), 'in_stock', _statusFilter, (v) => setState(() => _statusFilter = v)),
          _filterChip(l('🚚 В пути','🚚 Ýolda'), 'in_transit', _statusFilter, (v) => setState(() => _statusFilter = v)),
          _filterChip(l('⚠️ Мало','⚠️ Az'), 'low', _statusFilter, (v) => setState(() => _statusFilter = v)),
          _filterChip(l('❌ Кончились','❌ Gutardy'), 'empty', _statusFilter, (v) => setState(() => _statusFilter = v)),
        ]),
      ),
      const SizedBox(height: 6),
      // Date range row
      Row(children: [
        Expanded(child: GestureDetector(
          onTap: () async {
            final d = await showDatePicker(context: context,
              initialDate: _dateFrom ?? DateTime.now().subtract(const Duration(days: 30)),
              firstDate: DateTime(2023), lastDate: DateTime.now(),
              builder: (ctx, child) => Theme(data: ThemeData.dark().copyWith(
                colorScheme: const ColorScheme.dark(primary: Color(0xFFC9956A), surface: Color(0xFF0F3D2E))),
                child: child!));
            if (d != null) setState(() => _dateFrom = d);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: _dateFrom != null ? MC.gold.withOpacity(0.15) : MC.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _dateFrom != null ? MC.gold : MC.border)),
            child: Row(children: [
              Icon(Icons.calendar_today, size: 12, color: _dateFrom != null ? MC.gold : MC.muted),
              const SizedBox(width: 5),
              Text(_dateFrom != null ? l('От ${fmt(_dateFrom)}','${fmt(_dateFrom)}-den')
                  : l('С даты...','Başlangyç...'),
                  style: TextStyle(fontSize: 11, color: _dateFrom != null ? MC.goldLight : MC.muted)),
            ]),
          ),
        )),
        const SizedBox(width: 6),
        Expanded(child: GestureDetector(
          onTap: () async {
            final d = await showDatePicker(context: context,
              initialDate: _dateTo ?? DateTime.now(),
              firstDate: DateTime(2023), lastDate: DateTime.now().add(const Duration(days: 1)),
              builder: (ctx, child) => Theme(data: ThemeData.dark().copyWith(
                colorScheme: const ColorScheme.dark(primary: Color(0xFFC9956A), surface: Color(0xFF0F3D2E))),
                child: child!));
            if (d != null) setState(() => _dateTo = d);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: _dateTo != null ? MC.gold.withOpacity(0.15) : MC.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _dateTo != null ? MC.gold : MC.border)),
            child: Row(children: [
              Icon(Icons.calendar_today, size: 12, color: _dateTo != null ? MC.gold : MC.muted),
              const SizedBox(width: 5),
              Text(_dateTo != null ? l('До ${fmt(_dateTo)}','${fmt(_dateTo)}-e çenli')
                  : l('По дату...','Soňy...'),
                  style: TextStyle(fontSize: 11, color: _dateTo != null ? MC.goldLight : MC.muted)),
            ]),
          ),
        )),
        if (hasDateFilter) ...[
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () => setState(() { _dateFrom = null; _dateTo = null; }),
            child: Container(
              width: 32, height: 32,
              decoration: BoxDecoration(color: MC.red.withOpacity(0.1), borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: MC.red.withOpacity(0.3))),
              child: const Icon(Icons.close, size: 16, color: MC.red))),
        ],
      ]),
      const SizedBox(height: 6),
      // Sort chips
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          Padding(padding: const EdgeInsets.only(right: 6),
            child: Text(l('Сорт.:','Tertip:'), style: const TextStyle(fontSize: 10, color: MC.muted))),
          _sortChip(l('Новые','Täze'), 'date_new'),
          _sortChip(l('Старые','Köne'), 'date_old'),
          _sortChip(l('А→Я','A→Z'), 'name'),
          _sortChip(l('Мало↑','Az↑'), 'qty_low'),
          _sortChip(l('Много↑','Köp↑'), 'qty_high'),
        ]),
      ),
    ]);
  }

  Widget _filterChip(String label, String val, String current, void Function(String) onTap) {
    final active = current == val;
    return GestureDetector(
      onTap: () => onTap(val),
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? MC.gold.withOpacity(0.2) : MC.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? MC.gold : MC.border)),
        child: Text(label, style: TextStyle(fontSize: 11,
            color: active ? MC.goldLight : MC.muted,
            fontWeight: active ? FontWeight.w600 : FontWeight.normal)),
      ),
    );
  }

  Widget _sortChip(String label, String val) {
    final active = _sortBy == val;
    return GestureDetector(
      onTap: () => setState(() => _sortBy = val),
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? MC.surface3 : MC.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: active ? MC.goldLight.withOpacity(0.5) : MC.border)),
        child: Text(label, style: TextStyle(fontSize: 10,
            color: active ? MC.goldLight : MC.muted,
            fontWeight: active ? FontWeight.w600 : FontWeight.normal)),
      ),
    );
  }

  Widget _buildProductCard(Map<String, dynamic> p) {
    final qty = _getProductTotalQty(p);
    final minStock = p['min_stock'] as int? ?? 2;
    final sizes = _getSizes(p);
    final photo = p['photo'] as String?;
    final photo2 = p['photo2'] as String?;
    final photo3 = p['photo3'] as String?;
    final photos = [photo, photo2, photo3].where((ph) => ph != null && ph.isNotEmpty).cast<String>().toList();
    final sell = (p['sell_price'] as num).toDouble();
    final cost = (p['tmt_cost'] as num).toDouble();

    Color stockColor = qty > minStock ? MC.green : qty > 0 ? MC.orange : MC.red;
    final status = p['status'] as String? ?? 'in_stock';
    final statusBadge = status == 'in_transit' ? '🚚 В пути' : status == 'reserved' ? '🔒 Бронь' : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: MC.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: MC.border, width: 0.8)),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(children: [
          // Photo — tap cycles through photo1/2/3
          _buildPhotoThumb(p),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p['name'], style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: MC.goldPale), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text('${sell.toStringAsFixed(2)} TMT', style: const TextStyle(fontSize: 13, color: MC.gold, fontWeight: FontWeight.w500)),
            Text('себест: ${cost.toStringAsFixed(2)}', style: const TextStyle(fontSize: 10, color: MC.muted)),
            const SizedBox(height: 4),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: stockColor.withOpacity(0.2), borderRadius: BorderRadius.circular(20), border: Border.all(color: stockColor.withOpacity(0.4))),
                child: Text('$qty шт', style: TextStyle(fontSize: 10, color: stockColor, fontWeight: FontWeight.w500)),
              ),
              const SizedBox(width: 4),
              Expanded(child: Text(sizes.join(' '), style: const TextStyle(fontSize: 10, color: MC.muted), overflow: TextOverflow.ellipsis)),
            ]),
            if ((p['note'] as String?)?.isNotEmpty == true)
              Text('💬 ${p['note']}', style: const TextStyle(fontSize: 10, color: MC.muted, fontStyle: FontStyle.italic)),
            _buildColorQtyRow(p),
            () {
              final cd = (p['cargo_date'] as String?) ?? '';
              final ca = (p['created_at'] as String?) ?? '';
              final displayDate = cd.length >= 10 ? cd.substring(0,10) : ca.length >= 10 ? ca.substring(0,10) : '';
              final label = cd.length >= 10 ? '🚚 $displayDate' : displayDate.isNotEmpty ? '📅 $displayDate' : '';
              return label.isNotEmpty ? Text(label, style: const TextStyle(fontSize: 10, color: MC.muted)) : const SizedBox.shrink();
            }(),
            if (false) Text('🚚 ${((p['cargo_date'] as String?) ?? '').length >= 10 ? (p['cargo_date'] as String).substring(0, 10) : (p['cargo_date'] ?? '')}',
                  style: const TextStyle(fontSize: 10, color: MC.orange)),
            if ((p['arrival_date'] as String?)?.isNotEmpty == true)
              Text('📦 ${((p['arrival_date'] as String?) ?? '').length >= 10 ? (p['arrival_date'] as String).substring(0, 10) : (p['arrival_date'] ?? '')}',
                  style: const TextStyle(fontSize: 10, color: MC.green)),
          ])),
          Column(mainAxisSize: MainAxisSize.min, children: [
            if ((p['status'] as String? ?? 'in_stock') == 'in_transit')
              GestureDetector(
                onTap: () => _acceptShipment(p),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  margin: const EdgeInsets.only(bottom: 4),
                  decoration: BoxDecoration(color: MC.green.withOpacity(0.2), borderRadius: BorderRadius.circular(8), border: Border.all(color: MC.green.withOpacity(0.5))),
                  child: Text(widget.lang == 'tk' ? 'Kabul et' : 'Принять', style: const TextStyle(fontSize: 10, color: MC.green, fontWeight: FontWeight.w500)),
                ),
              ),
            Row(mainAxisSize: MainAxisSize.min, children: [
              GestureDetector(
                onTap: () => _showEditProduct(p),
                child: Container(
                  padding: const EdgeInsets.all(6), margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(color: MC.gold.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.edit_outlined, size: 15, color: MC.gold),
                ),
              ),
              GestureDetector(
                onTap: () => _confirmDelete(p['id'] as int, p['name'] as String),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: MC.red.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.close, size: 15, color: MC.red),
                ),
              ),
            ]),
          ]),
        ]),
      ),
    );
  }


  static const Map<String, int> _colorHex = {
    'Белый': 0xFFF5F5F5, 'Чёрный': 0xFF1A1A1A, 'Красный': 0xFFE53935,
    'Синий': 0xFF1E88E5, 'Зелёный': 0xFF43A047, 'Жёлтый': 0xFFFDD835,
    'Розовый': 0xFFEC407A, 'Серый': 0xFF757575, 'Бежевый': 0xFFD7B89C,
    'Коричневый': 0xFF795548, 'Фиолетовый': 0xFF7B1FA2, 'Оранжевый': 0xFFFB8C00,
    'Голубой': 0xFF29B6F6, 'Бордовый': 0xFF880E4F, 'Мятный': 0xFF80CBC4,
    'Хаки': 0xFF8D9440, 'Лавандовый': 0xFF9575CD, 'Коралловый': 0xFFFF7043,
  };

  Widget _buildColorDots(Map<String, dynamic> p) {
    final colorStr = p['color'] as String? ?? '';
    if (colorStr.isEmpty) return const SizedBox.shrink();
    final colors = colorStr.split(',').where((c) => c.isNotEmpty).toList();
    if (colors.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(spacing: 4, children: colors.map((c) {
        final hex = _colorHex[c] ?? 0xFF888888;
        final color = Color(hex);
        final isLight = color.computeLuminance() > 0.5;
        return Tooltip(
          message: c,
          child: Container(
            width: 20, height: 20,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white24, width: 1),
            ),
            child: Center(child: Text(c[0],
              style: TextStyle(fontSize: 9, color: isLight ? Colors.black87 : Colors.white, fontWeight: FontWeight.w700))),
          ),
        );
      }).toList()),
    );
  }


  void _showSkuDetail(Map<String, dynamic> p) async {
    final colors = await DatabaseHelper.instance.getProductColors(p['id'] as int);
    if (!mounted) return;
    showModalBottomSheet(
      context: context, backgroundColor: MC.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => Padding(padding: const EdgeInsets.all(16), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('SKU: ${p['name']}', style: const TextStyle(fontSize: 15, color: MC.goldLight, fontWeight: FontWeight.w500)),
        const SizedBox(height: 12),
        if (colors.isEmpty)
          Text(widget.lang == 'tk' ? 'Reňk girişi ýok' : 'Цвета не указаны', style: const TextStyle(color: MC.muted))
        else
          ...colors.map((c) {
            final hex = _colorHex[c['color']] ?? 0xFF888888;
            final clr = Color(hex);
            final isLight = clr.computeLuminance() > 0.5;
            final sizes = ['XS','S','M','L','XL','XXL','3XL'];
            final sizeToCol = {'XS':'qty_xs','S':'qty_s','M':'qty_m','L':'qty_l','XL':'qty_xl','XXL':'qty_xxl','3XL':'qty_3xl'};
            final qtys = sizes.map((s) => '${s}:${c[sizeToCol[s] ?? 'qty_simple'] ?? 0}').where((s) => !s.endsWith(':0')).join('  ');
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Container(width: 32, height: 32,
                  decoration: BoxDecoration(color: clr, shape: BoxShape.circle, border: Border.all(color: Colors.white24)),
                  child: Center(child: Text((c['color'] as String)[0],
                    style: TextStyle(color: isLight ? Colors.black87 : Colors.white, fontWeight: FontWeight.w700)))),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c['color'] as String, style: const TextStyle(fontSize: 13, color: MC.text, fontWeight: FontWeight.w500)),
                  if (qtys.isNotEmpty)
                    Text(qtys, style: const TextStyle(fontSize: 11, color: MC.muted)),
                ])),
              ]),
            );
          }),
      ])),
    );
  }

  // Show qty by color from product_colors table
  Widget _buildColorQtyRow(Map<String, dynamic> p) {
    final colorStr = p['color'] as String? ?? '';
    if (colorStr.isEmpty) return const SizedBox.shrink();
    // We'll use FutureBuilder to get color data
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: DatabaseHelper.instance.getProductColors(p['id'] as int),
      builder: (ctx, snap) {
        if (!snap.hasData || snap.data!.isEmpty) return const SizedBox.shrink();
        final colors = snap.data!;
        final sizeKeys = ['qty_xs','qty_s','qty_m','qty_l','qty_xl','qty_xxl','qty_3xl','qty_4xl','qty_5xl','qty_simple'];
        final sizeLabels = ['XS','S','M','L','XL','XXL','3XL','4XL','5XL','—'];
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: colors.map((c) {
              final colorName = c['color'] as String? ?? '';
              final hex = _colorHex[colorName] ?? 0xFF888888;
              final clr = Color(hex);
              final isLight = clr.computeLuminance() > 0.5;
              // Build size breakdown
              final parts = <String>[];
              for (int i = 0; i < sizeKeys.length; i++) {
                final qty = c[sizeKeys[i]] as int? ?? 0;
                if (qty > 0) parts.add('${sizeLabels[i]}:$qty');
              }
              final total = sizeKeys.fold(0, (s, k) => s + (c[k] as int? ?? 0));
              if (total == 0) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(children: [
                  Container(width: 14, height: 14,
                    decoration: BoxDecoration(color: clr, shape: BoxShape.circle,
                        border: Border.all(color: Colors.white24)),
                    child: Center(child: Text(colorName.isNotEmpty ? colorName[0] : '',
                        style: TextStyle(fontSize: 7, color: isLight ? Colors.black87 : Colors.white,
                            fontWeight: FontWeight.w700)))),
                  const SizedBox(width: 6),
                  Text('$colorName: ', style: const TextStyle(fontSize: 10, color: MC.muted)),
                  Text(parts.isNotEmpty ? parts.join(' ') : '$total шт',
                      style: const TextStyle(fontSize: 10, color: MC.text, fontWeight: FontWeight.w500)),
                  const SizedBox(width: 4),
                  Text('($total)', style: const TextStyle(fontSize: 10, color: MC.gold)),
                ]),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  void _showPhotoZoomLegacy(BuildContext ctx, String photoPath, String name) {
    showDialog(
      context: ctx,
      barrierColor: Colors.black87,
      builder: (c) => GestureDetector(
        onTap: () => Navigator.pop(c),
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ClipRRect(borderRadius: BorderRadius.circular(12),
              child: AppImage(path: photoPath, fit: BoxFit.contain, width: double.infinity, height: 420)),
            const SizedBox(height: 8),
            Text(name, style: const TextStyle(color: MC.goldLight, fontSize: 14, fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            const Text('Нажмите чтобы закрыть', style: TextStyle(color: MC.muted, fontSize: 11)),
          ]),
        ),
      ),
    );
  }


  void _showSocialPost(Map<String, dynamic> p) {
    final name = p['name'] as String? ?? '';
    final price = (p['sell_price'] as num?)?.toStringAsFixed(0) ?? '0';
    final note = p['note'] as String? ?? '';
    final colors = (p['color'] as String? ?? '').split(',').where((c) => c.isNotEmpty).toList();

    final sizeMap = <String, String>{
      'XS': 'qty_xs', 'S': 'qty_s', 'M': 'qty_m', 'L': 'qty_l',
      'XL': 'qty_xl', 'XXL': 'qty_xxl', '3XL': 'qty_3xl',
    };
    final sizes = <String>[];
    sizeMap.forEach((size, col) {
      if ((p[col] as int? ?? 0) > 0) sizes.add('$size: ${p[col]}');
    });
    if ((p['qty_simple'] as int? ?? 0) > 0) sizes.add('${p['qty_simple']}шт');

    final colorStr = colors.isNotEmpty ? '\nCвета: ${colors.join(", ")}' : '';
    final sizeStr = sizes.isNotEmpty ? '\nРазмеры: ${sizes.join(", ")}' : '';
    final noteStr = note.isNotEmpty ? '\n$note' : '';

    final ru = 'Maral Collection\n\n$name\n'
        'Цена: $price TMT$colorStr$sizeStr$noteStr\n\n'
        'Заказ в директ!\n\n'
        '#MaralCollection #Ashgabat #Turkmenistan #Moda';

    final tk = 'Maral Collection\n\n$name\n'
        'Bahasy: $price TMT$colorStr$sizeStr\n\n'
        'Sargyt DM!\n\n'
        '#MaralCollection #Ashgabat #Turkmenistan #Moda';

    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: MC.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7, maxChildSize: 0.9, minChildSize: 0.5,
        expand: false,
        builder: (c2, scroll) => SingleChildScrollView(
          controller: scroll,
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Пост для соцсетей', style: TextStyle(fontSize: 15, color: MC.goldLight, fontWeight: FontWeight.w500)),
            const SizedBox(height: 16),
            _postCard('Instagram/TikTok (RU)', ru, ctx),
            const SizedBox(height: 12),
            _postCard('TM dili', tk, ctx),
            const SizedBox(height: 12),
            if (sizes.isNotEmpty) ...[
              const Text('SKU', style: TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w600, letterSpacing: 0.8)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 6, children: sizeMap.entries
                .where((e) => (p[e.value] as int? ?? 0) > 0)
                .map((e) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: MC.gold.withOpacity(0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: MC.border)),
                  child: Column(children: [
                    Text(e.key, style: const TextStyle(fontSize: 12, color: MC.gold, fontWeight: FontWeight.w600)),
                    Text('${p[e.value]}шт', style: const TextStyle(fontSize: 12, color: MC.goldPale)),
                  ]),
                )).toList()),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _postCard(String label, String text, BuildContext ctx) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: MC.surface2, borderRadius: BorderRadius.circular(10), border: Border.all(color: MC.border)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(label, style: const TextStyle(fontSize: 11, color: MC.gold, fontWeight: FontWeight.w500)),
        GestureDetector(
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: text));
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Скопировано!'), backgroundColor: Color(0xFF8FD45F)));
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: MC.gold.withOpacity(0.2), borderRadius: BorderRadius.circular(8)),
            child: const Text('Копировать', style: TextStyle(fontSize: 11, color: MC.gold)),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      SelectableText(text, style: const TextStyle(fontSize: 12, color: MC.text, height: 1.6)),
    ]),
  );

  void _showEditProduct(Map<String, dynamic> p) {
    final nameCtrl = TextEditingController(text: p['name'] as String? ?? '');
    final priceCtrl = TextEditingController(text: (p['sell_price'] as num?)?.toStringAsFixed(2) ?? '');
    final noteCtrl = TextEditingController(text: p['note'] as String? ?? '');
    final minCtrl = TextEditingController(text: '${p['min_stock'] ?? 2}');
    String status = p['status'] as String? ?? 'in_stock';

    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: MC.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) => Padding(
        padding: EdgeInsets.only(left: 16, right: 16, top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.edit_outlined, size: 16, color: MC.gold),
            const SizedBox(width: 8),
            Text(widget.lang == 'tk' ? 'Haryt üýtget' : 'Редактировать товар',
                style: const TextStyle(fontSize: 14, color: MC.goldLight, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 14),
          TextField(controller: nameCtrl,
              style: const TextStyle(color: MC.goldPale),
              decoration: InputDecoration(labelText: widget.lang=='tk'?'Ady':'Название')),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: priceCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(color: MC.goldPale),
                decoration: InputDecoration(labelText: widget.lang=='tk'?'Baha (TMT)':'Цена продажи (TMT)'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: minCtrl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: MC.goldPale),
                decoration: InputDecoration(labelText: widget.lang=='tk'?'Min. sany':'Мин. остаток'))),
          ]),
          const SizedBox(height: 8),
          TextField(controller: noteCtrl,
              style: const TextStyle(color: MC.goldPale),
              decoration: InputDecoration(labelText: widget.lang=='tk'?'Bellik':'Заметка')),
          const SizedBox(height: 8),
          // Status selector
          Text(widget.lang=='tk' ? 'ÝAGDAÝY' : 'СТАТУС',
              style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
          const SizedBox(height: 6),
          Row(children: [
            for (final s in [('in_stock','✅ ${widget.lang=='tk'?'Ammarda':'На складе'}'),
                             ('in_transit','🚚 ${widget.lang=='tk'?'Ýolda':'В пути'}'),
                             ('reserved','🔒 ${widget.lang=='tk'?'Bronlanan':'Бронь'}')])
              Expanded(child: Padding(padding: const EdgeInsets.only(right: 4),
                child: GestureDetector(
                  onTap: () => setS(() => status = s.$1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      color: status == s.$1 ? MC.gold.withOpacity(0.2) : MC.surface2,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: status == s.$1 ? MC.gold : MC.border)),
                    child: Text(s.$2, textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 9, color: status==s.$1 ? MC.goldLight : MC.muted)),
                  ),
                ))),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: OutlinedButton(
              onPressed: () => Navigator.pop(ctx),
              style: OutlinedButton.styleFrom(foregroundColor: MC.muted, side: const BorderSide(color: MC.border)),
              child: Text(widget.lang=='tk'?'Bes et':'Отмена'),
            )),
            const SizedBox(width: 10),
            Expanded(child: ElevatedButton(
              onPressed: () async {
                await DatabaseHelper.instance.updateProduct(p['id'] as int, {
                  'name': nameCtrl.text.trim(),
                  'sell_price': double.tryParse(priceCtrl.text) ?? p['sell_price'],
                  'note': noteCtrl.text.trim(),
                  'min_stock': int.tryParse(minCtrl.text) ?? 2,
                  'status': status,
                });
                if (mounted) { Navigator.pop(ctx); _load(); }
              },
              child: Text(widget.lang=='tk'?'Sakla':'Сохранить'),
            )),
          ]),
        ]),
      )),
    );
  }

  void _acceptShipment(Map<String, dynamic> p) async {
    final name = p['name'] as String? ?? '';
    final pid = p['id'] as int;
    final l = widget.lang;
    String t(String ru, String tk) => l == 'tk' ? tk : ru;
    final isRemainder = name.contains('(остаток)');

    // Load colors for this product
    final colorRows = await DatabaseHelper.instance.getProductColors(pid);

    if (!mounted) return;

    if (colorRows.isEmpty) {
      // === NO COLORS: simple counter ===
      final ordered = (p['qty_simple'] as int?) ?? 1;
      final ctrl = TextEditingController(text: ordered.toString());

      final ok = await showDialog<bool>(context: context, builder: (ctx) =>
        StatefulBuilder(builder: (ctx, ss) {
          final recv = int.tryParse(ctrl.text) ?? ordered;
          final diff = ordered - recv;
          return AlertDialog(
            backgroundColor: MC.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(t('Принять: $name', 'Kabul et: $name'),
                style: const TextStyle(color: MC.goldLight, fontSize: 13)),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(color: MC.surface2, borderRadius: BorderRadius.circular(10)),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(t('Заказано:', 'Sargaldy:'), style: const TextStyle(color: MC.muted, fontSize: 12)),
                  Text('$ordered шт', style: const TextStyle(color: MC.muted, fontSize: 14, fontWeight: FontWeight.w600)),
                ])),
              const SizedBox(height: 14),
              Text(t('ПОЛУЧЕНО ФАКТ', 'ALNAN'), style: const TextStyle(fontSize: 9, color: MC.green, letterSpacing: 1.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                GestureDetector(
                  onTap: () { if (recv>0){ ctrl.text='${recv-1}'; ss((){}); } },
                  child: Container(width: 44, height: 44,
                    decoration: BoxDecoration(color: MC.red.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.remove, color: MC.red, size: 24))),
                const SizedBox(width: 24),
                Column(children: [
                  Text('$recv', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w800,
                      color: diff > 0 ? MC.orange : MC.green)),
                  Text('шт', style: const TextStyle(fontSize: 11, color: MC.muted)),
                ]),
                const SizedBox(width: 24),
                GestureDetector(
                  onTap: () { ctrl.text='${recv+1}'; ss((){}); },
                  child: Container(width: 44, height: 44,
                    decoration: BoxDecoration(color: MC.green.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.add, color: MC.green, size: 24))),
              ]),
              if (diff > 0) ...[
                const SizedBox(height: 10),
                Container(padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: MC.red.withOpacity(0.08), borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: MC.red.withOpacity(0.35))),
                  child: Text(t('⚠️ Недостача: $diff шт', '⚠️ Ýetmez: $diff sany'),
                      style: const TextStyle(color: MC.red, fontSize: 12, fontWeight: FontWeight.w600))),
              ],
            ]),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false),
                  child: Text(t('Отмена','Bes'), style: const TextStyle(color: MC.muted))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: MC.green),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(recv == ordered
                    ? t('Принять всё','Hemmesini')
                    : t('Принять $recv шт','$recv sany'))),
            ],
          );
        }));
      if (ok != true || !mounted) return;
      final qty = int.tryParse(ctrl.text) ?? ordered;
      await DatabaseHelper.instance.updateProduct(pid, {
        'status': 'in_stock',
        'qty_simple': qty,
      });
      String msg = t('✅ Принято $qty шт → На складе', '✅ $qty sany → Ammarda');
      if (qty < ordered && !isRemainder) {
        final remaining = ordered - qty;
        await DatabaseHelper.instance.insertProduct({
          'name': '${p['name']} (ост.)',
          'sell_price': p['sell_price'] ?? 0,
          'tmt_cost': p['tmt_cost'] ?? 0,
          'status': 'in_transit',
          'no_size': 1,
          'qty_simple': remaining,
          'photo': p['photo'],
          'cargo_date': p['cargo_date'],
          'note': 'Не пришло $remaining шт.',
          'created_at': DateTime.now().toIso8601String(),
        });
        msg += t('  |  ⏳ Остаток $remaining шт → В пути', '  |  ⏳ $remaining sany → Ýolda');
      } else if (isRemainder) {
        msg = t('✅ Остаток $qty шт → На складе', '✅ Galyndy $qty sany → Ammarda');
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: MC.green.withOpacity(0.9),
        duration: const Duration(seconds: 4)));

    } else {
      // === WITH COLORS: per-color counter ===
      final Map<String, int> ordered = {};
      final Map<String, TextEditingController> ctrls = {};
      for (final row in colorRows) {
        final c = row['color'] as String? ?? '';
        if (c.isEmpty) continue;
        final qty = (row['qty_simple'] as int? ?? 0) +
            (row['qty_xl'] as int? ?? 0) + (row['qty_l'] as int? ?? 0) +
            (row['qty_m'] as int? ?? 0) + (row['qty_s'] as int? ?? 0) +
            (row['qty_xs'] as int? ?? 0) + (row['qty_xxl'] as int? ?? 0) +
            (row['qty_3xl'] as int? ?? 0);
        ordered[c] = qty;
        ctrls[c] = TextEditingController(text: qty.toString());
      }

      final ok = await showModalBottomSheet<bool>(
        context: context, isScrollControlled: true, backgroundColor: MC.surface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
        builder: (ctx) => StatefulBuilder(builder: (ctx, ss) => Padding(
          padding: EdgeInsets.only(left: 16, right: 16, top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 36, height: 4, decoration: BoxDecoration(color: MC.border, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 14),
            Text(t('Принять: $name', 'Kabul et: $name'),
                style: const TextStyle(fontSize: 14, color: MC.goldLight, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(t('Укажите сколько пришло каждого цвета', 'Her reňk mukdaryny giriziň'),
                style: const TextStyle(fontSize: 11, color: MC.muted)),
            const SizedBox(height: 14),
            ...ctrls.entries.map((e) {
              final color = e.key;
              final ctrl = e.value;
              final ord = ordered[color] ?? 0;
              final recv = int.tryParse(ctrl.text) ?? ord;
              final diff = ord - recv;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: diff > 0 ? MC.red.withOpacity(0.06) : MC.surface2,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: diff > 0 ? MC.red.withOpacity(0.4) : MC.border)),
                child: Row(children: [
                  Container(width: 26, height: 26,
                    decoration: BoxDecoration(color: Color(_colorHexVal(color)), shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(color, style: const TextStyle(color: MC.goldPale, fontSize: 13, fontWeight: FontWeight.w500)),
                    Text(t('Заказано: $ord', 'Sargaldy: $ord'), style: const TextStyle(color: MC.muted, fontSize: 10)),
                    if (diff > 0) Text(t('Недостача: $diff', 'Ýetmez: $diff'),
                        style: const TextStyle(color: MC.red, fontSize: 10, fontWeight: FontWeight.w600)),
                  ])),
                  GestureDetector(
                    onTap: () { if (recv>0){ ctrl.text='${recv-1}'; ss((){}); } },
                    child: Container(width: 36, height: 36,
                      decoration: BoxDecoration(color: MC.red.withOpacity(0.12), borderRadius: BorderRadius.circular(9)),
                      child: const Icon(Icons.remove, color: MC.red, size: 20))),
                  const SizedBox(width: 8),
                  SizedBox(width: 40, child: Text('$recv',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800,
                          color: diff > 0 ? MC.orange : MC.green))),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () { ctrl.text='${recv+1}'; ss((){}); },
                    child: Container(width: 36, height: 36,
                      decoration: BoxDecoration(color: MC.green.withOpacity(0.12), borderRadius: BorderRadius.circular(9)),
                      child: const Icon(Icons.add, color: MC.green, size: 20))),
                ]),
              );
            }),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: OutlinedButton(
                onPressed: () => Navigator.pop(ctx, false),
                style: OutlinedButton.styleFrom(foregroundColor: MC.muted, side: const BorderSide(color: MC.border)),
                child: Text(t('Отмена','Bes')))),
              const SizedBox(width: 10),
              Expanded(child: ElevatedButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.check_circle_outline, size: 16),
                style: ElevatedButton.styleFrom(backgroundColor: MC.green),
                label: Text(t('На склад','Ammara')))),
            ]),
          ]),
        )));

      if (ok != true || !mounted) return;

      int totalQty = 0;
      final dbInst = await DatabaseHelper.instance.database;
      for (final e in ctrls.entries) {
        final recv = int.tryParse(e.value.text) ?? 0;
        totalQty += recv;
        await dbInst.update('product_colors', {'qty_simple': recv},
            where: 'product_id = ? AND color = ?', whereArgs: [pid, e.key]);
      }
      // Sum what was ordered vs received per color
      int totalOrdered = 0;
      for (final o in ordered.values) totalOrdered += o;
      
      await DatabaseHelper.instance.updateProduct(pid, {'status': 'in_stock', 'qty_simple': totalQty});
      
      // Create remainder product for missing items
      if (totalQty < totalOrdered && !isRemainder) {
        final shortages = <String>[];
        for (final e in ordered.entries) {
          final recv = int.tryParse(ctrls[e.key]?.text ?? '${e.value}') ?? e.value;
          if (recv < e.value) shortages.add('${e.key}: ${e.value - recv} шт');
        }
        if (shortages.isNotEmpty) {
          await DatabaseHelper.instance.insertProduct({
            'name': '${p['name']} (остаток)',
            'sell_price': p['sell_price'] ?? 0,
            'tmt_cost': p['tmt_cost'] ?? 0,
            'status': 'in_transit',
            'no_size': 1,
            'qty_simple': totalOrdered - totalQty,
            'photo': p['photo'],
            'cargo_date': p['cargo_date'],
            'note': 'Не пришло: ${shortages.join(', ')}',
            'created_at': DateTime.now().toIso8601String(),
          });
        }
      }
    }

    if (mounted) {
      setState(() => _statusFilter = 'all'); // show all groups after accept
      _load();
    }
  }

  int _colorHexVal(String name) {
    const m = {
      'Белый': 0xFFF5F5F5,'Чёрный': 0xFF212121,'Красный': 0xFFE53935,
      'Синий': 0xFF1E88E5,'Зелёный': 0xFF43A047,'Жёлтый': 0xFFFDD835,
      'Розовый': 0xFFEC407A,'Серый': 0xFF757575,'Бежевый': 0xFFD7CCC8,
      'Коричневый': 0xFF6D4C41,'Фиолетовый': 0xFF8E24AA,'Оранжевый': 0xFFFF7043,
      'Голубой': 0xFF29B6F6,'Бордовый': 0xFFC62828,'Мятный': 0xFF80CBC4,
      'Хаки': 0xFF827717,'Лавандовый': 0xFFCE93D8,'Коралловый': 0xFFFF8A65,
    };
    return m[name] ?? 0xFF8FBAA0;
  }

  void _confirmDelete(int id, String name) {
    showDialog(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: MC.surface,
      title: Text(widget.lang == 'tk' ? 'Pozmak?' : 'Удалить товар?', style: const TextStyle(color: MC.goldLight)),
      content: Text(name, style: const TextStyle(color: MC.muted)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена', style: TextStyle(color: MC.muted))),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: MC.red),
          onPressed: () async { await DatabaseHelper.instance.deleteProduct(id); Navigator.pop(ctx); _load(); },
          child: const Text('Удалить'),
        ),
      ],
    ));
  }
}
