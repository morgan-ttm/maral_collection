import 'package:flutter/material.dart';
import '../main.dart';
import '../db/database_helper.dart';

class DashboardScreen extends StatefulWidget {
  final double rateCny, rateTmt;
  final String lang;
  const DashboardScreen({super.key, required this.rateCny, required this.rateTmt, required this.lang});
  @override State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _abc = [];
  List<Map<String, dynamic>> _lowStock = [];
  List<Map<String, dynamic>> _inTransit = [];
  double _balance = 0;
  bool _loading = true;

  String _l(String ru, String tk) => widget.lang == 'tk' ? tk : ru;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final db = DatabaseHelper.instance;
    final stats = await db.getReportStats('month');
    final abc = await db.getAbcAnalysis();
    final products = await db.getAllProducts();
    final balance = await db.getWalletBalance();
    final inStockProducts = products.where((p) => (p['status'] as String? ?? 'in_stock') == 'in_stock').toList();
    final lowStock = inStockProducts.where((p) {
      final qty = _getQty(p);
      return qty > 0 && qty <= (p['min_stock'] as int? ?? 2);
    }).toList();
    final inTransit = products.where((p) => p['status'] == 'in_transit').toList();
    setState(() {
      _products = products;
      _stats = stats;
      _abc = abc;
      _lowStock = lowStock;
      _inTransit = inTransit;
      _balance = balance;
      _loading = false;
    });
  }

  int _getQty(Map<String, dynamic> p) {
    if (p['no_size'] == 1) return p['qty_simple'] as int? ?? 0;
    return ['qty_xs','qty_s','qty_m','qty_l','qty_xl','qty_xxl','qty_3xl','qty_4xl','qty_5xl']
        .fold(0, (s, k) => s + (p[k] as int? ?? 0));
  }

  // ABC Analysis
  String _getAbcClass(int index, int total) {
    if (total == 0) return 'C';
    final pct = index / total;
    if (pct < 0.2) return 'A';
    if (pct < 0.5) return 'B';
    return 'C';
  }

  // ROI
  double get _roi => (_stats['roi'] as num?)?.toDouble() ?? 0;

  double get _stockValue => _products
      .where((p) => (p['status'] as String? ?? 'in_stock') == 'in_stock')
      .fold(0.0, (s, p) {
        final qty = _getQty(p);
        final cost = (p['tmt_cost'] as num?)?.toDouble() ?? 0;
        return s + qty * cost;
      });

  // Forecast - days until balance runs out
  int get _forecastDays {
    final dailyExpense = ((_stats['expenses'] as num?)?.toDouble() ?? 0) / 30;
    if (dailyExpense == 0) return 999;
    return (_balance / dailyExpense).floor();
  }

  // Days of stock remaining based on sales rate
  String _stockForecast() {
    final sales = (_stats['sales_count'] as num?)?.toDouble() ?? 0;
    if (sales == 0) return '∞';
    final dailySales = sales / 30;
    // Get total items
    return '~${(30 / dailySales).toStringAsFixed(0)} дн';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: MC.gold));

    return RefreshIndicator(
      onRefresh: _load,
      color: MC.gold,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          // === TOP WIDGETS ===
          Row(children: [
            Expanded(child: _bigCard(
              _l('Прибыль\nза месяц', 'Aýlyk\ngirdeji'),
              (_stats['net_profit'] as num?)?.toStringAsFixed(0) ?? '0',
              'TMT',
              (_stats['net_profit'] as num? ?? 0) >= 0 ? MC.green : MC.red,
              Icons.trending_up,
            )),
            const SizedBox(width: 8),
            Expanded(child: _bigCard(
              _l('Остаток\nв кассе', 'Kasadaky\nbalans'),
              _balance.toStringAsFixed(0),
              'TMT',
              MC.goldLight,
              Icons.account_balance_wallet_outlined,
            )),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _bigCard(
              _l('ROI\nмесяц', 'ROI\naý'),
              _roi.toStringAsFixed(1),
              '%',
              _roi >= 20 ? MC.green : _roi >= 0 ? MC.orange : MC.red,
              Icons.percent,
            )),
            const SizedBox(width: 8),
            Expanded(child: _bigCard(
              _l('Товаров\nв пути', 'Ýoldaky\nharyt'),
              _inTransit.length.toString(),
              _l('позиций', 'haryt'),
              MC.orange,
              Icons.local_shipping_outlined,
            )),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _bigCard(
              _l('Стоимость\nсклада', 'Ammaryň\nbahasy'),
              _stockValue.toStringAsFixed(0),
              'TMT',
              MC.goldLight,
              Icons.inventory_2_outlined,
            )),
            const SizedBox(width: 8),
            Expanded(child: _bigCard(
              _l('Продаж\nсегодня', 'Şu günki\nsatuw'),
              ((_stats['sales_count_today'] as num?)?.toStringAsFixed(0) ?? _stats['sales_count']?.toString() ?? '0'),
              _l('чеков', 'çek'),
              MC.muted,
              Icons.receipt_long_outlined,
            )),
          ]),
          const SizedBox(height: 8),

          // === PROFIT BREAKDOWN ===
          Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: MC.border, width: 0.8)),
            child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('💹', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Text(_l('ПРИБЫЛЬ ДЕТАЛЬНО', 'GIRDEJI JIKME-JIK'), style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w600, letterSpacing: 1.2)),
              ]),
              const SizedBox(height: 12),
              _profitRow(_l('Выручка', 'Girdeji'), (_stats['revenue'] as num?)?.toDouble() ?? 0, MC.goldLight),
              _profitRow(_l('- Себестоимость', '- Özüne düş.'), -((_stats['cost'] as num?)?.toDouble() ?? 0), MC.muted),
              _profitRow(_l('= Валовая прибыль', '= Brut girdeji'), (_stats['gross_profit'] as num?)?.toDouble() ?? 0, MC.green),
              _profitRow(_l('- Операц. расходы', '- Çykdajylar'), -((_stats['expenses'] as num?)?.toDouble() ?? 0), MC.orange),
              const Divider(color: MC.border, height: 16),
              _profitRow(_l('= ЧИСТАЯ ПРИБЫЛЬ', '= ARASSA GIRDEJI'), (_stats['net_profit'] as num?)?.toDouble() ?? 0,
                  ((_stats['net_profit'] as num?)?.toDouble() ?? 0) >= 0 ? MC.green : MC.red),
            ]))),
          const SizedBox(height: 8),

          // === FORECAST ===
          Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: MC.border, width: 0.8)),
            child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('🔮', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Text(_l('ПРОГНОЗ', 'ÇAKLAMA'), style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w600, letterSpacing: 1.2)),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: _forecastItem(
                  _l('Баланс хватит на', 'Balans ýeter'),
                  _forecastDays > 365 ? _l('> года', '> 1 ýyl') : '$_forecastDays ${_l('дн.', 'gün')}',
                  _forecastDays > 30 ? MC.green : MC.red,
                )),
                const SizedBox(width: 12),
                Expanded(child: _forecastItem(
                  _l('Темп продаж', 'Satuw depgini'),
                  _stockForecast(),
                  MC.goldLight,
                )),
                const SizedBox(width: 12),
                Expanded(child: _forecastItem(
                  _l('Выручка/день', 'Girdeji/gün'),
                  '${((_stats['today_revenue'] as num?)?.toStringAsFixed(0) ?? '0')} T',
                  MC.goldLight,
                )),
              ]),
            ]))),
          const SizedBox(height: 8),

          // === ABC ANALYSIS ===
          if (_abc.isNotEmpty)
            Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: MC.border, width: 0.8)),
              child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Text('📊', style: TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Text(_l('ABC АНАЛИЗ', 'ABC DERŇEW'), style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w600, letterSpacing: 1.2)),
                  const Spacer(),
                  _abcLegend(),
                ]),
                const SizedBox(height: 4),
                Text(_l('A — хиты, B — средние, C — аутсайдеры', 'A — hitler, B — ortaça, C — gowşak'),
                    style: const TextStyle(fontSize: 10, color: MC.muted)),
                const SizedBox(height: 10),
                ..._abc.take(8).toList().asMap().entries.map((e) {
                  final item = e.value;
                  final cls = _getAbcClass(e.key, _abc.length);
                  final clsColor = cls == 'A' ? MC.green : cls == 'B' ? MC.gold : MC.red;
                  final lastSale = item['last_sale']?.toString().substring(0, 10) ?? '-';
                  final now = DateTime.now();
                  final isStale = item['last_sale'] != null &&
                      now.difference(DateTime.parse(item['last_sale'])).inDays > 30;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Container(
                        width: 24, height: 24,
                        decoration: BoxDecoration(color: clsColor.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
                        child: Center(child: Text(cls, style: TextStyle(fontSize: 11, color: clsColor, fontWeight: FontWeight.w700))),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(item['product_name']?.toString() ?? '', style: const TextStyle(fontSize: 12, color: MC.goldPale),
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (isStale)
                          Text(_l('⚠️ Не продаётся 30+ дней', '⚠️ 30+ gün satylmady'),
                              style: const TextStyle(fontSize: 10, color: MC.orange)),
                      ])),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('${item['total_qty']} ${_l('шт', 'sany')}', style: const TextStyle(fontSize: 11, color: MC.muted)),
                        Text('${(item['total_revenue'] as num?)?.toStringAsFixed(0)} T',
                            style: const TextStyle(fontSize: 12, color: MC.gold, fontWeight: FontWeight.w500)),
                      ]),
                    ]),
                  );
                }),
              ]))),
          const SizedBox(height: 8),

          // === LOW STOCK ALERT ===
          if (_lowStock.isNotEmpty)
            Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: BorderSide(color: MC.orange.withOpacity(0.5))),
              child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Text('⚠️', style: TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Text(_l('ЗАКАНЧИВАЕТСЯ', 'AZ GALDY'), style: const TextStyle(fontSize: 10, color: MC.orange, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
                ],),
                const SizedBox(height: 10),
                ..._lowStock.map((p) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    const Icon(Icons.warning_amber_outlined, size: 14, color: MC.orange),
                    const SizedBox(width: 8),
                    Expanded(child: Text(p['name']?.toString() ?? '', style: const TextStyle(fontSize: 12, color: MC.goldPale))),
                    Text('${_getQty(p)} ${_l('шт', 'sany')}', style: const TextStyle(fontSize: 12, color: MC.orange, fontWeight: FontWeight.w500)),
                  ]),
                )),
              ]))),
          const SizedBox(height: 8),

          // === IN TRANSIT ===
          if (_inTransit.isNotEmpty)
            Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: MC.border, width: 0.8)),
              child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Text('🚚', style: TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Text(_l('ТОВАРЫ В ПУТИ', 'ÝOLDAKY HARYTLAR'), style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w600, letterSpacing: 1.2)),
                ]),
                const SizedBox(height: 10),
                ..._inTransit.map((p) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    const Text('📦', style: TextStyle(fontSize: 14)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(p['name']?.toString() ?? '', style: const TextStyle(fontSize: 12, color: MC.goldPale))),
                    Text('${(p['sell_price'] as num?)?.toStringAsFixed(0)} TMT',
                        style: const TextStyle(fontSize: 12, color: MC.gold)),
                  ]),
                )),
              ]))),
          const SizedBox(height: 20),
        ]),
      ),
    );
  }


  Widget _profitRow(String label, double value, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: TextStyle(fontSize: 12, color: value < 0 ? MC.muted : MC.goldPale)),
      Text(
        '${value >= 0 ? "+" : ""}${value.toStringAsFixed(0)} TMT',
        style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.w500),
      ),
    ]),
  );

  Widget _bigCard(String label, String value, String unit, Color color, IconData icon) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: MC.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: color.withOpacity(0.15), width: 0.8),
      gradient: LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [MC.surface2, MC.surface, MC.bg.withOpacity(0.8)],
        stops: const [0, 0.5, 1],
      ),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Container(width: 32, height: 32,
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 16, color: color)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(unit, style: TextStyle(fontSize: 9, color: color, fontWeight: FontWeight.w600, letterSpacing: 0.5))),
      ]),
      const SizedBox(height: 12),
      Text(value, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: color,
          letterSpacing: -0.5)),
      const SizedBox(height: 3),
      Text(label, style: const TextStyle(fontSize: 11, color: MC.textSub, height: 1.3)),
    ]),
  );

  Widget _forecastItem(String label, String value, Color color) => Column(children: [
    Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: color)),
    const SizedBox(height: 2),
    Text(label, style: const TextStyle(fontSize: 10, color: MC.muted), textAlign: TextAlign.center),
  ]);

  Widget _abcLegend() => Row(mainAxisSize: MainAxisSize.min, children: [
    _dot(MC.green, 'A'),
    const SizedBox(width: 4),
    _dot(MC.gold, 'B'),
    const SizedBox(width: 4),
    _dot(MC.red, 'C'),
  ]);

  Widget _dot(Color color, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
    const SizedBox(width: 2),
    Text(label, style: TextStyle(fontSize: 10, color: color)),
  ]);
}
