import 'package:flutter/material.dart';
import 'dart:io';
import '../main.dart';
import '../db/database_helper.dart';

class KassaScreen extends StatefulWidget {
  final double rateCny, rateTmt;
  final String lang;
  const KassaScreen({super.key, required this.rateCny, required this.rateTmt, required this.lang});
  @override State<KassaScreen> createState() => _KassaScreenState();
}

class _KassaScreenState extends State<KassaScreen> {
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _cart = [];
  // Cache: productId -> list of color rows (for stock limit check)
  final Map<int, List<Map<String, dynamic>>> _colorStocks = {};
  String _search = '';
  double _discount = 0;
  String _discountType = 'pct';
  Map<String, dynamic>? _lastReceipt;
  bool _loading = false;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final data = _search.isEmpty
          ? await DatabaseHelper.instance.getAllProducts()
          : await DatabaseHelper.instance.searchProducts(_search);
      if (mounted) {
        final filtered = data.where((p) {
          final status = p['status'] as String? ?? 'in_stock';
          return _getTotalQty(p) > 0 && status == 'in_stock';
        }).toList();
        // Load color stocks for products that have colors
        for (final p in filtered) {
          final colorStr = p['color'] as String? ?? '';
          if (colorStr.contains(',') || colorStr.isNotEmpty) {
            final colors = await DatabaseHelper.instance.getProductColors(p['id'] as int);
            if (colors.isNotEmpty) _colorStocks[p['id'] as int] = colors;
          }
        }
        setState(() => _products = filtered);
      }
    } catch (e) {
      debugPrint('Load error: $e');
    }
  }

  String _sizeToCol(String size) {
    const m = {'XS':'qty_xs','S':'qty_s','M':'qty_m','L':'qty_l',
      'XL':'qty_xl','XXL':'qty_xxl','3XL':'qty_3xl','—':'qty_simple'};
    return m[size] ?? 'qty_simple';
  }

  int _getTotalQty(Map<String, dynamic> p) {
    try {
      if (p['no_size'] == 1) return (p['qty_simple'] as int?) ?? 0;
      return ['qty_xs','qty_s','qty_m','qty_l','qty_xl','qty_xxl','qty_3xl','qty_4xl','qty_5xl']
          .fold(0, (s, k) => s + ((p[k] as int?) ?? 0));
    } catch (e) { return 0; }
  }

  List<MapEntry<String, int>> _getAvailSizes(Map<String, dynamic> p) {
    try {
      if (p['no_size'] == 1) {
        final qty = (p['qty_simple'] as int?) ?? 0;
        return qty > 0 ? [MapEntry('—', qty)] : [];
      }
      final keys = {'XS':'qty_xs','S':'qty_s','M':'qty_m','L':'qty_l','XL':'qty_xl',
                    'XXL':'qty_xxl','3XL':'qty_3xl','4XL':'qty_4xl','5XL':'qty_5xl'};
      return keys.entries
          .where((e) => ((p[e.value] as int?) ?? 0) > 0)
          .map((e) => MapEntry(e.key, (p[e.value] as int?) ?? 0))
          .toList();
    } catch (e) { return []; }
  }

  void _addToCart(Map<String, dynamic> p, String size, {String? color}) {
    try {
      if (!mounted) return;
      final existing = _cart.indexWhere((i) => i['id'] == p['id'] && i['size'] == size && i['color'] == (color ?? ''));
      if (existing >= 0) {
        // Use per-color stock if color is set
        int maxQty;
        final cartColor = _cart[existing]['color'] as String? ?? '';
        if (cartColor.isNotEmpty && _colorStocks.containsKey(p['id'] as int)) {
          final colorRow = _colorStocks[p['id'] as int]!
              .where((c) => c['color'] == cartColor).toList();
          if (colorRow.isNotEmpty) {
            // Sum qty for this color across all sizes (or just qty_simple if no_size)
            final cr = colorRow.first;
            final noSize = (p['no_size'] as int? ?? 0) == 1 || size == '—';
            maxQty = noSize
                ? (cr['qty_simple'] as int? ?? 0)
                : (cr[_sizeToCol(size)] as int? ?? 0);
          } else {
            maxQty = 999;
          }
        } else {
          final sizes = _getAvailSizes(p);
          final sizeEntry = sizes.where((e) => e.key == size).toList();
          maxQty = sizeEntry.isNotEmpty ? sizeEntry.first.value : 1;
        }
        if (_cart[existing]['qty'] < maxQty) {
          setState(() => _cart[existing]['qty']++);
        } else {
          _showSnack(widget.lang == 'tk'
            ? 'Bu reňkden ýeterlik ýok: $maxQty sany'
            : 'Этого цвета только $maxQty шт на складе');
        }
      } else {
        setState(() => _cart.add({
          'id': p['id'],
          'name': p['name'] ?? '',
          'size': size,
          'color': color ?? '',
          'price': (p['sell_price'] as num?)?.toDouble() ?? 0.0,
          'cost': (p['tmt_cost'] as num?)?.toDouble() ?? 0.0,
          'photo': p['photo'],
          'qty': 1,
        }));
      }
      if (Navigator.canPop(context)) Navigator.pop(context);
    } catch (e) {
      debugPrint('addToCart error: $e');
    }
  }

  double get _subtotal => _cart.fold(0.0, (s, i) => s + ((i['price'] as num?)?.toDouble() ?? 0.0) * ((i['qty'] as int?) ?? 1));
  double get _discountAmt => _discountType == 'pct' ? _subtotal * _discount / 100 : _discount;
  double get _total => (_subtotal - _discountAmt).clamp(0.0, double.infinity);

  Future<void> _completeSale(bool isInst) async {
    if (_cart.isEmpty) {
      _showSnack(widget.lang == 'tk' ? 'Sebet boş' : 'Корзина пуста');
      return;
    }
    if (isInst) { _showInstalmentDialog(); return; }
    await _processSale(false, null);
  }

  Future<void> _processSale(bool isInst, String? instClient) async {
    try {
      setState(() => _loading = true);
      final cost = _cart.fold(0.0, (s, i) => s + ((i['cost'] as num?)?.toDouble() ?? 0) * ((i['qty'] as int?) ?? 1));
      final now = DateTime.now().toIso8601String();

      final saleId = await DatabaseHelper.instance.insertSale({
        'date': now,
        'total': _total,
        'subtotal': _subtotal,
        'discount': _discountAmt,
        'discount_type': _discountType,
        'cost': cost,
        'is_instalment': isInst ? 1 : 0,
        'inst_client': instClient ?? '',
        'created_at': now,
      }, _cart.map((i) => {
        'product_id': i['id'],
        'product_name': i['name'],
        'size': i['size'],
        'color': i['color'] ?? '',
        'price': i['price'],
        'cost': i['cost'],
        'qty': i['qty'],
      }).toList());

      // Update stock only for regular sales (instalment handles stock separately)
      if (!isInst) {
        for (final item in _cart) {
          final pid = item['id'] as int;
          final size = item['size'] as String;
          final qty = item['qty'] as int;
          final color = item['color'] as String? ?? '';
          await DatabaseHelper.instance.updateProductStock(pid, size, -qty);
          if (color.isNotEmpty) {
            await DatabaseHelper.instance.updateProductColorStock(pid, color, size, -qty);
          }
        }
      }

      if (!isInst) {
        final bal = await DatabaseHelper.instance.getWalletBalance();
        await DatabaseHelper.instance.updateWalletBalance(bal + _total);
        await DatabaseHelper.instance.insertWalletHistory({
          'type': 'income',
          'category': 'Продажа',
          'description': 'Продажа: ' + _cart.map((i) => i['name']).join(', '),
          'amount': _total,
          'date': now,
          'created_at': now,
        });
      }

      final receiptItems = List<Map<String, dynamic>>.from(_cart);
      final receiptTotal = _total;
      final receiptDiscount = _discountAmt;

      if (mounted) {
        setState(() {
          _lastReceipt = {'items': receiptItems, 'total': receiptTotal, 'discountAmt': receiptDiscount, 'isInst': isInst, 'instClient': instClient};
          _cart.clear();
          _discount = 0;
          _loading = false;
        });
      }
      await _load();
      _showSnack(widget.lang == 'tk' ? '✓ Satuw resmileşdirildi' : '✓ Продажа оформлена!');
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _showSnack('Ошибка: $e');
      debugPrint('Sale error: $e');
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: MC.surface2, duration: const Duration(seconds: 2)));
  }

  void _showInstalmentDialog() {
    final nameCtrl = TextEditingController();
    final downCtrl = TextEditingController(text: '0');
    final dueCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: MC.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(left: 16, right: 16, top: 20, bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('⏳ Рассрочка', style: TextStyle(fontSize: 15, color: MC.goldLight, fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          Text(widget.lang == 'tk' ? 'Jemi: ' + _total.toStringAsFixed(2) + ' TMT' : 'Сумма: ' + _total.toStringAsFixed(2) + ' TMT',
              style: const TextStyle(fontSize: 12, color: MC.muted)),
          const SizedBox(height: 12),
          TextField(controller: nameCtrl, style: const TextStyle(color: MC.goldPale),
              decoration: InputDecoration(labelText: widget.lang == 'tk' ? 'Müşderiniň ady / telefony' : 'Имя / телефон клиента')),
          const SizedBox(height: 8),
          TextField(controller: downCtrl, keyboardType: TextInputType.number,
              style: const TextStyle(color: MC.goldPale),
              decoration: InputDecoration(labelText: widget.lang == 'tk' ? 'Ilkinji töleg (TMT)' : 'Первоначальный взнос (TMT)')),
          const SizedBox(height: 8),
          TextField(controller: dueCtrl, style: const TextStyle(color: MC.goldPale),
              decoration: const InputDecoration(labelText: 'Срок погашения', hintText: '30.06.2026')),
          const SizedBox(height: 8),
          TextField(controller: noteCtrl, style: const TextStyle(color: MC.goldPale),
              decoration: const InputDecoration(labelText: 'Заметка')),
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Введите имя клиента')));
                return;
              }
              final down = double.tryParse(downCtrl.text) ?? 0;
              final now = DateTime.now().toIso8601String();
              final cost = _cart.fold(0.0, (s, i) => s + ((i['cost'] as num?)?.toDouble() ?? 0) * ((i['qty'] as int?) ?? 1));

              await DatabaseHelper.instance.insertInstalment({
                'client_name': nameCtrl.text.trim(),
                'client_phone': '',
                'note': noteCtrl.text,
                'total': _total,
                'down_payment': down,
                'remaining': _total - down,
                'due_date': dueCtrl.text,
                'paid': 0,
                'created_at': now,
              }, _cart.map((i) => {
                'product_name': i['name'],
                'size': i['size'],
                'qty': i['qty'],
                'price': i['price'],
              }).toList());

              for (final item in _cart) {
                final pid = item['id'] as int;
                final size = item['size'] as String;
                final qty = -(item['qty'] as int);
                final color = item['color'] as String? ?? '';
                await DatabaseHelper.instance.updateProductStock(pid, size, qty);
                if (color.isNotEmpty) {
                  await DatabaseHelper.instance.updateProductColorStock(pid, color, size, qty);
                }
              }

              if (down > 0) {
                final bal = await DatabaseHelper.instance.getWalletBalance();
                await DatabaseHelper.instance.updateWalletBalance(bal + down);
                await DatabaseHelper.instance.insertWalletHistory({
                  'type': 'income',
                  'category': 'Рассрочка',
                  'description': 'Рассрочка взнос: ' + nameCtrl.text,
                  'amount': down,
                  'date': now,
                  'created_at': now,
                });
              }

              if (mounted) Navigator.pop(ctx);
              await _processSale(true, nameCtrl.text.trim());
            },
            child: Text(widget.lang == 'tk' ? 'Möhletli resmileşdir' : 'Оформить рассрочку'),
          )),
        ]),
      ),
    );
  }

  static const Map<String, int> _colorHexKassa = {
    'Белый': 0xFFF5F5F5, 'Чёрный': 0xFF1A1A1A, 'Красный': 0xFFE53935,
    'Синий': 0xFF1E88E5, 'Зелёный': 0xFF43A047, 'Жёлтый': 0xFFFDD835,
    'Розовый': 0xFFEC407A, 'Серый': 0xFF757575, 'Бежевый': 0xFFD7B89C,
    'Коричневый': 0xFF795548, 'Фиолетовый': 0xFF7B1FA2, 'Оранжевый': 0xFFFB8C00,
    'Голубой': 0xFF29B6F6, 'Бордовый': 0xFF880E4F, 'Мятный': 0xFF80CBC4,
    'Хаки': 0xFF8D9440, 'Лавандовый': 0xFF9575CD, 'Коралловый': 0xFFFF7043,
  };

  void _showSizePicker(Map<String, dynamic> p) async {
    // Check if product has colors
    final colorStr = p['color'] as String? ?? '';
    final colors = colorStr.split(',').where((c) => c.isNotEmpty).toList();
    
    if (colors.length > 1) {
      // First pick color, then size
      final colorData = await DatabaseHelper.instance.getProductColors(p['id'] as int);
      if (!mounted) return;
      _showColorThenSizePicker(p, colorData, colors);
      return;
    }
    
    final sizes = _getAvailSizes(p);
    if (sizes.isEmpty) {
      _showSnack(widget.lang == 'tk' ? 'Ýok' : 'Нет в наличии');
      return;
    }
    if (sizes.length == 1) {
      _addToCart(p, sizes[0].key, color: colors.isNotEmpty ? colors[0] : null);
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: MC.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p['name']?.toString() ?? '', style: const TextStyle(fontSize: 14, color: MC.text, fontWeight: FontWeight.w500)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: sizes.map((e) => GestureDetector(
            onTap: () { Navigator.pop(ctx); _addToCart(p, e.key, color: colors.isNotEmpty ? colors[0] : null); },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(color: MC.surface2, borderRadius: BorderRadius.circular(8), border: Border.all(color: MC.border)),
              child: Column(children: [
                Text(e.key, style: const TextStyle(fontSize: 14, color: MC.goldLight, fontWeight: FontWeight.w500)),
                Text(e.value.toString() + ' шт', style: const TextStyle(fontSize: 10, color: MC.muted)),
              ]),
            ),
          )).toList()),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  void _showColorThenSizePicker(Map<String, dynamic> p, List<Map<String, dynamic>> colorData, List<String> colors) {
    showModalBottomSheet(
      context: context, backgroundColor: MC.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p['name']?.toString() ?? '', style: const TextStyle(fontSize: 14, color: MC.text, fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          Text(widget.lang == 'tk' ? 'Reňk saýlaň:' : 'Выберите цвет:', style: const TextStyle(fontSize: 12, color: MC.muted)),
          const SizedBox(height: 12),
          ...colorData.map((c) {
            final colorName = c['color'] as String? ?? '';
            final hex = _colorHexKassa[colorName] ?? 0xFF888888;
            final clr = Color(hex);
            final isLight = clr.computeLuminance() > 0.5;
            // Get available sizes for this color
            final isNoSize = (p['no_size'] as int? ?? 0) == 1;
            final List<MapEntry<String, int>> availSizes;
            if (isNoSize) {
              // Simple qty product - use qty_simple
              final qty = c['qty_simple'] as int? ?? 0;
              availSizes = qty > 0 ? [MapEntry('—', qty)] : [];
            } else {
              final sizeToCol = {'XS':'qty_xs','S':'qty_s','M':'qty_m','L':'qty_l',
                  'XL':'qty_xl','XXL':'qty_xxl','3XL':'qty_3xl'};
              availSizes = sizeToCol.entries
                  .where((e) => (c[e.value] as int? ?? 0) > 0)
                  .map((e) => MapEntry(e.key, c[e.value] as int))
                  .toList();
            }
            if (availSizes.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(width: 20, height: 20,
                      decoration: BoxDecoration(color: clr, shape: BoxShape.circle, border: Border.all(color: Colors.white24)),
                      child: Center(child: Text(colorName.isNotEmpty ? colorName[0] : '',
                          style: TextStyle(fontSize: 10, color: isLight ? Colors.black87 : Colors.white, fontWeight: FontWeight.w700)))),
                  const SizedBox(width: 8),
                  Text(colorName, style: const TextStyle(fontSize: 13, color: MC.text, fontWeight: FontWeight.w500)),
                ]),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: availSizes.map((e) => GestureDetector(
                  onTap: () { Navigator.pop(ctx); _addToCart(p, e.key, color: colorName); },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                        color: clr.withOpacity(0.15), borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: clr.withOpacity(0.5))),
                    child: Column(children: [
                      Text(e.key, style: TextStyle(fontSize: 14, color: clr, fontWeight: FontWeight.w600)),
                      Text('${e.value} шт', style: const TextStyle(fontSize: 10, color: MC.muted)),
                    ]),
                  ),
                )).toList()),
              ]),
            );
          }),
        ]),
      ),
    );
  }

  void _showPhotoZoom(String? photoPath, String name) {
    if (photoPath == null || photoPath.isEmpty) return;
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => GestureDetector(
        onTap: () => Navigator.pop(ctx),
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AppImage(path: photoPath, fit: BoxFit.contain,
                  width: double.infinity, height: 400),
            ),
            const SizedBox(height: 8),
            Text(name, style: const TextStyle(color: MC.goldLight, fontSize: 14, fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            const Text('Нажмите чтобы закрыть', style: TextStyle(color: MC.muted, fontSize: 11)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          _buildSearch(),
          const SizedBox(height: 8),
          _buildProductList(),
          const SizedBox(height: 8),
          _buildCart(),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: ElevatedButton.icon(
              onPressed: _loading ? null : () => _completeSale(false),
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: Text(widget.lang == 'tk' ? 'Resmileşdir' : 'Оформить'),
            )),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(
              onPressed: _loading ? null : () => _completeSale(true),
              icon: const Icon(Icons.hourglass_bottom, size: 18),
              label: Text(widget.lang == 'tk' ? 'Möhletli' : 'Рассрочка'),
              style: ElevatedButton.styleFrom(backgroundColor: MC.surface2, foregroundColor: MC.goldLight),
            )),
          ]),
          if (_lastReceipt != null) ...[const SizedBox(height: 12), _buildReceipt()],
          const SizedBox(height: 20),
        ]),
      ),
      if (_loading)
        Container(color: Colors.black45, child: const Center(
          child: CircularProgressIndicator(color: MC.gold))),
    ]);
  }

  Widget _buildSearch() => TextField(
    onChanged: (v) { _search = v; _load(); },
    style: const TextStyle(color: MC.goldPale),
    decoration: InputDecoration(
      hintText: widget.lang == 'tk' ? 'Gözleg...' : 'Поиск товара...',
      prefixIcon: const Icon(Icons.search, color: MC.muted),
    ),
  );

  Widget _buildProductList() => Card(
    color: MC.surface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: MC.border, width: 0.8)),
    child: Padding(padding: const EdgeInsets.all(12), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.lang == 'tk' ? 'HARYT SAÝLA' : 'ВЫБРАТЬ ТОВАР',
            style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
        const SizedBox(height: 8),
        if (_products.isEmpty)
          Center(child: Padding(padding: const EdgeInsets.all(16),
              child: Text(widget.lang == 'tk' ? 'Haryt ýok' : 'Нет товаров',
                  style: const TextStyle(color: MC.muted))))
        else
          ..._products.map((p) {
            final photo = p['photo'] as String?;
            final hasPhoto = photo != null && photo.isNotEmpty;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                GestureDetector(
                  onTap: () => _showPhotoZoom(photo, p['name']?.toString() ?? ''),
                  child: Container(
                    width: 52, height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: hasPhoto ? MC.gold.withOpacity(0.4) : MC.border),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: hasPhoto
                          ? AppImage(path: photo, fit: BoxFit.cover)
                          : Container(color: MC.surface2,
                              child: const Center(child: Text('👗', style: TextStyle(fontSize: 22)))),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p['name']?.toString() ?? '',
                      style: const TextStyle(fontSize: 13, color: MC.text, fontWeight: FontWeight.w500),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text((p['sell_price'] as num?)?.toStringAsFixed(2) ?? '0' + ' TMT · ' + _getTotalQty(p).toString() + ' шт',
                      style: const TextStyle(fontSize: 11, color: MC.muted)),
                ])),
                ElevatedButton(
                  onPressed: () => _showSizePicker(p),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    minimumSize: Size.zero,
                  ),
                  child: const Text('+', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
                ),
              ]),
            );
          }),
      ],
    )),
  );

  Widget _buildCart() => Card(
    color: MC.surface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: MC.border, width: 0.8)),
    child: Padding(padding: const EdgeInsets.all(12), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.lang == 'tk' ? 'SEBET' : 'КОРЗИНА',
            style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
        const SizedBox(height: 8),
        if (_cart.isEmpty)
          Text(widget.lang == 'tk' ? 'Sebet boş' : 'Корзина пуста',
              style: const TextStyle(color: MC.muted, fontSize: 12))
        else
          ..._cart.map((item) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item['name'].toString() + ' [' + item['size'].toString() + ']',
                    style: const TextStyle(fontSize: 13, color: MC.goldPale)),
                Text((((item['price'] as num?)?.toDouble() ?? 0) * ((item['qty'] as int?) ?? 1)).toStringAsFixed(2) + ' TMT',
                    style: const TextStyle(fontSize: 11, color: MC.gold)),
              ])),
              Row(children: [
                GestureDetector(
                  onTap: () => setState(() {
                    if (item['qty'] > 1) item['qty']--;
                    else _cart.remove(item);
                  }),
                  child: Container(width: 28, height: 28,
                    decoration: BoxDecoration(color: MC.surface2, borderRadius: BorderRadius.circular(14), border: Border.all(color: MC.border)),
                    child: const Icon(Icons.remove, size: 16, color: MC.muted)),
                ),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(item['qty'].toString(), style: const TextStyle(color: MC.text, fontSize: 14))),
                GestureDetector(
                  onTap: () {
                    final prod = _products.firstWhere(
                      (p) => p['id'] == item['id'], orElse: () => {});
                    if (prod.isNotEmpty) {
                      final cartColor = item['color'] as String? ?? '';
                      int avail;
                      if (cartColor.isNotEmpty && _colorStocks.containsKey(item['id'] as int)) {
                        final colorRow = _colorStocks[item['id'] as int]!
                            .where((c) => c['color'] == cartColor).toList();
                        if (colorRow.isNotEmpty) {
                          final cr = colorRow.first;
                          final noSize = (prod['no_size'] as int? ?? 0) == 1 || item['size'] == '—';
                          avail = noSize
                              ? (cr['qty_simple'] as int? ?? 0)
                              : (cr[_sizeToCol(item['size'] as String? ?? '—')] as int? ?? 0);
                        } else { avail = 999; }
                      } else {
                        final sizes = _getAvailSizes(prod);
                        avail = sizes.where((e) => e.key == item['size']).fold(0, (s, e) => e.value);
                      }
                      final inCart = _cart.where((c) => c['id'] == item['id'] && c['size'] == item['size'] && c['color'] == item['color']).fold(0, (s, c) => s + (c['qty'] as int));
                      if (inCart >= avail) {
                        _showSnack(widget.lang == 'tk' ? 'Bu reňkden diňe $avail sany bar' : 'Этого цвета только $avail шт');
                        return;
                      }
                    }
                    setState(() => item['qty']++);
                  },
                  child: Container(width: 28, height: 28,
                    decoration: BoxDecoration(color: MC.gold.withOpacity(0.2), borderRadius: BorderRadius.circular(14), border: Border.all(color: MC.border)),
                    child: const Icon(Icons.add, size: 16, color: MC.gold)),
                ),
              ]),
            ]),
          )),
        const Divider(color: MC.border, height: 20),
        Row(children: [
          Expanded(child: TextField(
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(color: MC.text, fontSize: 13),
            decoration: InputDecoration(
              labelText: widget.lang == 'tk' ? 'Arzanladyş' : 'Скидка',
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
            onChanged: (v) => setState(() => _discount = double.tryParse(v) ?? 0),
          )),
          const SizedBox(width: 8),
          DropdownButton<String>(
            value: _discountType,
            dropdownColor: MC.surface2,
            style: const TextStyle(color: MC.goldPale),
            items: const [
              DropdownMenuItem(value: 'pct', child: Text('%')),
              DropdownMenuItem(value: 'amt', child: Text('TMT')),
            ],
            onChanged: (v) => setState(() => _discountType = v!),
          ),
        ]),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(widget.lang == 'tk' ? 'Jemi:' : 'Итого:',
              style: const TextStyle(color: MC.muted, fontSize: 13)),
          Text(_total.toStringAsFixed(2) + ' TMT',
              style: const TextStyle(color: MC.goldLight, fontSize: 22, fontWeight: FontWeight.w500)),
        ]),
      ],
    )),
  );

  Widget _buildReceipt() {
    final r = _lastReceipt!;
    final items = r['items'] as List;
    return Card(
      color: MC.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: MC.gold)),
      child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [
        const Text('Maral Collection', style: TextStyle(fontSize: 14, color: MC.goldLight, fontWeight: FontWeight.w500)),
        Text(DateTime.now().toString().substring(0, 16), style: const TextStyle(fontSize: 10, color: MC.muted)),
        const Divider(color: MC.border),
        ...items.map((i) {
          final clr = (i['color'] as String? ?? '');
          final sz = i['size']?.toString() ?? '—';
          final label = '$sz${clr.isNotEmpty ? ' · $clr' : ''}';
          return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Expanded(child: Text('${i['name']} [$label] ×${i['qty']}',
                style: const TextStyle(fontSize: 12, color: MC.muted))),
            Text((((i['price'] as num?)?.toDouble() ?? 0) * ((i['qty'] as int?) ?? 1)).toStringAsFixed(2) + ' TMT',
                style: const TextStyle(fontSize: 12, color: MC.goldPale)),
          ]);
        }),
        const Divider(color: MC.border),
        if ((r['discountAmt'] as double) > 0)
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(widget.lang == 'tk' ? 'Arzanladyş' : 'Скидка', style: const TextStyle(fontSize: 12, color: MC.muted)),
            Text('−' + (r['discountAmt'] as double).toStringAsFixed(2) + ' TMT',
                style: const TextStyle(fontSize: 12, color: MC.green)),
          ]),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(widget.lang == 'tk' ? 'Jemi' : 'Итого',
              style: const TextStyle(fontSize: 13, color: MC.goldLight, fontWeight: FontWeight.w500)),
          Text(((r['total'] as num?)?.toDouble() ?? 0).toStringAsFixed(2) + ' TMT',
              style: const TextStyle(fontSize: 18, color: MC.goldLight, fontWeight: FontWeight.w600)),
        ]),
        if (r['isInst'] == true)
          Container(margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: MC.gold.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
              child: Row(children: [
                const Icon(Icons.hourglass_bottom, size: 14, color: MC.goldLight),
                const SizedBox(width: 6),
                Expanded(child: Text((widget.lang == 'tk' ? 'Möhletli: ' : 'Рассрочка: ') + (r['instClient'] ?? ''),
                    style: const TextStyle(fontSize: 11, color: MC.goldLight))),
              ])),
      ])),
    );
  }
}
