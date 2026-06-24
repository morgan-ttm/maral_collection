import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../main.dart';
import '../db/database_helper.dart';
import '../services/supabase_service.dart';

class AddProductScreen extends StatefulWidget {
  final double rateCny, rateTmt;
  final String lang;
  const AddProductScreen({super.key, required this.rateCny, required this.rateTmt, required this.lang});
  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _nameCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _cnyCtrl = TextEditingController();
  final _markupPctCtrl = TextEditingController(text: '30');
  final _markupTmtCtrl = TextEditingController(text: '0');
  final _minStockCtrl = TextEditingController(text: '2');
  final _customPriceCtrl = TextEditingController();
  final _weightCtrl = TextEditingController(text: '0');
  final _cargoRateCtrl = TextEditingController();
  final _defectPctCtrl = TextEditingController(text: '0');
  final _deliveryPerUnitCtrl = TextEditingController(text: '0');
  DateTime? _cargoDate;
  DateTime? _arrivalDate;
  final _defectCtrl = TextEditingController(text: '0');
  bool _useCustomPrice = false;
  String _status = 'in_stock';
  List<String> _selectedColors = [];
  final Map<String, Map<String, TextEditingController>> _colorSizeCtrl = {};
  final Map<String, int> _colorHexMap = {
    'Белый': 0xFFF5F5F5,
    'Чёрный': 0xFF1A1A1A,
    'Красный': 0xFFE53935,
    'Синий': 0xFF1E88E5,
    'Зелёный': 0xFF43A047,
    'Жёлтый': 0xFFFDD835,
    'Розовый': 0xFFEC407A,
    'Серый': 0xFF757575,
    'Бежевый': 0xFFD7B89C,
    'Коричневый': 0xFF795548,
    'Фиолетовый': 0xFF7B1FA2,
    'Оранжевый': 0xFFFB8C00,
    'Голубой': 0xFF29B6F6,
    'Бордовый': 0xFF880E4F,
    'Мятный': 0xFF80CBC4,
    'Хаки': 0xFF8D9440,
    'Лавандовый': 0xFF9575CD,
    'Коралловый': 0xFFFF7043,
  };
  // SKU matrix: colorName -> {sizeName -> TextEditingController}
  final Map<String, Map<String, TextEditingController>> _skuMatrix = {};
  // Simple mode: color -> qty (when no_size)
  final Map<String, TextEditingController> _colorQtyCtrl = {};

  String _category = 'Платья';
  bool _noSize = true;  // default: simple qty, no sizes
  bool _saving = false;
  String? _photoPath;
  String? _photo2Path;
  String? _photo3Path;
  Map<String, TextEditingController> _sizeCtrl = {};
  final _simpleQtyCtrl = TextEditingController(text: '');

  // Calculated prices
  double _usd = 0, _tmtCost = 0, _sellPrice = 0;

  final List<String> _sizes = ['XS','S','M','L','XL','XXL','3XL','4XL','5XL'];
  final List<String> _categories = ['Платья','Блузки','Брюки','Куртки','Аксессуары','Парфюм','Другое'];

  @override
  void initState() {
    super.initState();
    for (final s in _sizes) _sizeCtrl[s] = TextEditingController(text: '0');
  }

  @override
  void dispose() {
    for (final c in _sizeCtrl.values) c.dispose();
    _nameCtrl.dispose(); _noteCtrl.dispose(); _cnyCtrl.dispose();
    _markupPctCtrl.dispose(); _markupTmtCtrl.dispose();
    _minStockCtrl.dispose(); _simpleQtyCtrl.dispose();
    _customPriceCtrl.dispose();
    _weightCtrl.dispose();
    _cargoRateCtrl.dispose();
    _defectPctCtrl.dispose();
    _deliveryPerUnitCtrl.dispose();
    _defectCtrl.dispose();
    super.dispose();
  }

  void _calcPrice() {
    final cny = double.tryParse(_cnyCtrl.text) ?? 0;
    if (cny <= 0) { setState(() { _usd = 0; _tmtCost = 0; _sellPrice = 0; }); return; }
    final usd = cny / widget.rateCny;
    final tmt = usd * widget.rateTmt;
    final pct = double.tryParse(_markupPctCtrl.text) ?? 0;
    final tmtAdd = double.tryParse(_markupTmtCtrl.text) ?? 0;
    if (_useCustomPrice) {
      _sellPrice = double.tryParse(_customPriceCtrl.text) ?? _sellPrice;
    }
    final sell = tmtAdd > 0 ? tmt + tmtAdd : tmt * (1 + pct / 100);
    setState(() { _usd = usd; _tmtCost = tmt; _sellPrice = sell; });
  }

  void _syncFromPct() {
    final cny = double.tryParse(_cnyCtrl.text) ?? 0;
    final pct = double.tryParse(_markupPctCtrl.text) ?? 0;
    if (cny > 0) {
      final tmt = (cny / widget.rateCny) * widget.rateTmt;
      _markupTmtCtrl.text = (tmt * pct / 100).toStringAsFixed(2);
    }
    _calcPrice();
  }

  void _syncFromTmt() {
    final cny = double.tryParse(_cnyCtrl.text) ?? 0;
    final addTmt = double.tryParse(_markupTmtCtrl.text) ?? 0;
    if (cny > 0) {
      final tmt = (cny / widget.rateCny) * widget.rateTmt;
      if (tmt > 0) _markupPctCtrl.text = (addTmt / tmt * 100).toStringAsFixed(1);
    }
    _calcPrice();
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 70, maxWidth: 800);
    if (picked != null) setState(() => _photoPath = picked.path);
  }

  void _showImagePicker() {
    showModalBottomSheet(context: context, backgroundColor: MC.surface, builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: const Icon(Icons.camera_alt, color: MC.gold),
          title: Text(widget.lang == 'tk' ? 'Kamera' : 'Камера', style: const TextStyle(color: MC.goldPale)),
          onTap: () { Navigator.pop(ctx); _pickImage(ImageSource.camera); },
        ),
        ListTile(
          leading: const Icon(Icons.photo_library, color: MC.gold),
          title: Text(widget.lang == 'tk' ? 'Galereýa' : 'Галерея', style: const TextStyle(color: MC.goldPale)),
          onTap: () { Navigator.pop(ctx); _pickImage(ImageSource.gallery); },
        ),
      ]),
    ));
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final name = _nameCtrl.text.trim();
    final cny = double.tryParse(_cnyCtrl.text) ?? 0;
    // Allow saving if: name is filled AND (CNY price OR custom price is set)
    final hasPrice = _useCustomPrice
        ? (double.tryParse(_customPriceCtrl.text) ?? 0) > 0
        : cny > 0;
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(widget.lang == 'tk' ? 'Adyny giriziň' : 'Введите название товара'),
        backgroundColor: MC.red,
      ));
      setState(() => _saving = false);
      return;
    }
    if (!hasPrice) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(widget.lang == 'tk' ? 'Bahany giriziň' : 'Введите цену товара'),
        backgroundColor: MC.red,
      ));
      setState(() => _saving = false);
      return;
    }

    final pct = double.tryParse(_markupPctCtrl.text) ?? 0;
    final tmtAdd = double.tryParse(_markupTmtCtrl.text) ?? 0;
    if (_useCustomPrice) {
      _sellPrice = double.tryParse(_customPriceCtrl.text) ?? _sellPrice;
    }

    Map<String, dynamic> product = {
      'name': name,
      'category': _category,
      'note': _noteCtrl.text,
      'photo': _photoPath,
      'photo2': _photo2Path,
      'photo3': _photo3Path,
      'cny_price': cny,
      'usd_price': _usd,
      'tmt_cost': _tmtCost,
      'sell_price': _sellPrice,
      'markup_pct': pct,
      'markup_tmt': tmtAdd,
      'min_stock': int.tryParse(_minStockCtrl.text) ?? 2,
      'status': _status,
      // cargo_date and arrival_date saved after insert
      'no_size': _noSize ? 1 : 0,
      'qty_xs': 0, 'qty_s': 0, 'qty_m': 0, 'qty_l': 0, 'qty_xl': 0,
      'qty_xxl': 0, 'qty_3xl': 0, 'qty_4xl': 0, 'qty_5xl': 0, 'qty_simple': 0,
      'created_at': DateTime.now().toIso8601String(),
      'color': _selectedColors.join(','),
    };

    if (_noSize) {
      if (_selectedColors.isNotEmpty && _skuMatrix.isNotEmpty) {
        // Sum qty across all colors from SKU matrix (color -> {'—': ctrl})
        final total = _skuMatrix.values.fold(0, (s, colorMap) =>
            s + (int.tryParse(colorMap['—']?.text ?? '0') ?? 0));
        product['qty_simple'] = total > 0 ? total : (int.tryParse(_simpleQtyCtrl.text) ?? 1);
      } else {
        product['qty_simple'] = int.tryParse(_simpleQtyCtrl.text) ?? 1;
      }
    } else if (_selectedColors.isNotEmpty) {
      // Colors selected: sum qty PER SIZE across all colors for main product table
      // This is what kassa reads to show available sizes
      final colToField = {'qty_xs':'qty_xs','qty_s':'qty_s','qty_m':'qty_m','qty_l':'qty_l',
        'qty_xl':'qty_xl','qty_xxl':'qty_xxl','qty_3xl':'qty_3xl','qty_simple':'qty_simple'};
      final sizeToCol = {'XS':'qty_xs','S':'qty_s','M':'qty_m','L':'qty_l','XL':'qty_xl',
        'XXL':'qty_xxl','3XL':'qty_3xl','—':'qty_simple'};
      // Sum each size across all colors
      final sizeTotals = <String, int>{};
      int grandTotal = 0;
      for (final colorSizes in _skuMatrix.values) {
        for (final entry in colorSizes.entries) {
          final qty = int.tryParse(entry.value?.text ?? '0') ?? 0;
          final col = sizeToCol[entry.key] ?? 'qty_simple';
          sizeTotals[col] = (sizeTotals[col] ?? 0) + qty;
          grandTotal += qty;
        }
      }
      if (grandTotal == 0) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(widget.lang == 'tk' ? 'SKU matrisasynda mukdary giriziň' : 'Укажите количество в SKU матрице'),
          backgroundColor: MC.red,
        ));
        return;
      }
      // Apply summed sizes to product
      sizeTotals.forEach((col, qty) { product[col] = qty; });
      product['qty_simple'] = grandTotal;
    } else {
      // No colors: use general size fields
      final sizeColMap = {'XS':'qty_xs','S':'qty_s','M':'qty_m','L':'qty_l','XL':'qty_xl',
        'XXL':'qty_xxl','3XL':'qty_3xl','4XL':'qty_4xl','5XL':'qty_5xl'};
      int total = 0;
      for (final e in sizeColMap.entries) {
        final v = int.tryParse(_sizeCtrl[e.key]!.text) ?? 0;
        product[e.value] = v;
        total += v;
      }
      if (total == 0) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(widget.lang == 'tk' ? 'Azyndan bir ölçeg giriziň' : 'Укажите количество хотя бы для одного размера'),
          backgroundColor: MC.red,
        ));
        return;
      }
      product['qty_simple'] = total;
    }

    try {
      final productId = await DatabaseHelper.instance.insertProduct(product);

      // Save dates separately (columns may not exist on old DB installs)
      if (_cargoDate != null || _arrivalDate != null) {
        try {
          await DatabaseHelper.instance.updateProduct(productId, {
            if (_cargoDate != null) 'cargo_date': _cargoDate!.toIso8601String(),
            if (_arrivalDate != null) 'arrival_date': _arrivalDate!.toIso8601String(),
          });
        } catch (e) { debugPrint('Dates save skipped: $e'); }
      }
      // Upload photo to Supabase (keep local if fails)
      for (final slot in [
        [_photoPath, productId.toString()],
        [_photo2Path, '${productId}_2'],
        [_photo3Path, '${productId}_3'],
      ]) {
        final path = slot[0] as String?;
        final id = slot[1] as String;
        if (path != null && path.isNotEmpty && !path.startsWith('http')) {
          try {
            final url = await SupabaseService.instance.uploadPhoto(path, id);
            if (url != null && url.isNotEmpty) {
              final field = id.endsWith('_2') ? 'photo2' : id.endsWith('_3') ? 'photo3' : 'photo';
              await DatabaseHelper.instance.updateProduct(productId, {field: url});
            }
          } catch (e) { debugPrint('Photo upload skipped: $e'); }
        }
      }

      // Save per-color quantities
      if (_selectedColors.isNotEmpty) {
        final sizeToCol = {'XS':'qty_xs','S':'qty_s','M':'qty_m','L':'qty_l','XL':'qty_xl',
          'XXL':'qty_xxl','3XL':'qty_3xl','—':'qty_simple'};
        final colorData = _selectedColors.map((c) {
          final colorSizes = _skuMatrix[c] ?? {};
          final row = <String, dynamic>{'color': c, 'product_id': productId};
          if (_noSize) {
            row['qty_simple'] = int.tryParse(_skuMatrix[c]?['—']?.text ?? '0') ?? 0;
          } else {
            for (final sz in colorSizes.keys) {
              row[sizeToCol[sz] ?? 'qty_simple'] = int.tryParse(colorSizes[sz]?.text ?? '0') ?? 0;
            }
          }
          return row;
        }).toList();
        await DatabaseHelper.instance.setProductColors(productId, colorData);
      }

      // Clear form
      if (mounted) {
        _nameCtrl.clear(); _noteCtrl.clear(); _cnyCtrl.clear();
        _markupPctCtrl.text = '30'; _markupTmtCtrl.text = '0';
        _simpleQtyCtrl.text = '';
        for (final c in _sizeCtrl.values) c.text = '';
        setState(() {
          _photoPath = null; _photo2Path = null; _photo3Path = null;
          _usd = 0; _tmtCost = 0; _sellPrice = 0;
          _selectedColors.clear();
          for (final c in _colorQtyCtrl.values) c.dispose();
          _colorQtyCtrl.clear();
          for (final m in _skuMatrix.values) { for (final c in m.values) c.dispose(); }
          _skuMatrix.clear();
          _saving = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(widget.lang == 'tk' ? '✓ Haryt goşuldy!' : '✓ Товар добавлен на склад!'),
          backgroundColor: MC.green.withOpacity(0.9),
          duration: const Duration(seconds: 2),
        ));
      }
    } catch (e) {
      debugPrint('Save error: $e');
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Ошибка: ${e.toString().substring(0, e.toString().length.clamp(0, 80))}'),
          backgroundColor: MC.red.withOpacity(0.9),
          duration: const Duration(seconds: 4),
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MC.bg,
      body: SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(children: [
        _buildPhotoCard(),
        const SizedBox(height: 8),
        _buildInfoCard(),
        const SizedBox(height: 8),
        // Only show general sizes if NO colors selected
        if (_selectedColors.isEmpty) _buildSizesCard()
        else Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: MC.surface2.withOpacity(0.3), borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            const Icon(Icons.info_outline, size: 14, color: MC.muted),
            const SizedBox(width: 8),
            Expanded(child: Text(
              widget.lang=='tk'
                ? 'Ölçegler reňk matrisasynda görkezilýär'
                : 'Количество задаётся в SKU матрице выше по каждому цвету',
              style: const TextStyle(fontSize: 11, color: MC.muted))),
          ]),
        ),
        const SizedBox(height: 8),
        _buildPriceCard(),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: ElevatedButton(
          onPressed: _saving ? null : _save,
          child: _saving
            ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Text(widget.lang == 'tk' ? 'Ammara goş' : 'Добавить на склад'),
        )),
        const SizedBox(height: 20),
      ]),
    ));  // SingleChildScrollView
  }  // Scaffold closes implicitly via body

  Widget _buildPhotoCard() {
    return Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: MC.border)), child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.lang == 'tk' ? 'HARYDYŇ SURATY (3 sany)' : 'ФОТО ТОВАРА (до 3 шт)',
            style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
        const SizedBox(height: 10),
        // Main photo — large
        GestureDetector(
          onTap: () => _showImagePickerFor(1),
          child: Container(
            width: double.infinity, height: _photoPath != null ? 180 : 100,
            decoration: BoxDecoration(color: MC.surface2, borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _photoPath != null ? MC.gold.withOpacity(0.4) : MC.border, width: 1.5)),
            child: _photoPath != null
                ? Stack(children: [
                    ClipRRect(borderRadius: BorderRadius.circular(10),
                        child: AppImage(path: _photoPath, fit: BoxFit.cover, width: double.infinity, height: 180)),
                    Positioned(top: 6, right: 6, child: GestureDetector(
                      onTap: () => setState(() => _photoPath = null),
                      child: Container(padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(color: MC.red.withOpacity(0.85), borderRadius: BorderRadius.circular(12)),
                          child: const Icon(Icons.close, size: 14, color: Colors.white)),
                    )),
                    Positioned(bottom: 6, left: 8,
                        child: Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                            child: Text(widget.lang=='tk' ? 'Esasy surat' : 'Главное фото',
                                style: const TextStyle(fontSize: 9, color: Colors.white)))),
                  ])
                : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.add_photo_alternate_outlined, color: MC.muted, size: 32),
                    const SizedBox(height: 8),
                    Text(widget.lang == 'tk' ? 'Esasy surat' : 'Главное фото',
                        style: const TextStyle(color: MC.muted, fontSize: 12)),
                  ]),
          ),
        ),
        const SizedBox(height: 8),
        // Photo 2 and 3 — side by side
        Row(children: [
          Expanded(child: _buildSmallPhoto(2, _photo2Path, (v) => setState(() => _photo2Path = v))),
          const SizedBox(width: 8),
          Expanded(child: _buildSmallPhoto(3, _photo3Path, (v) => setState(() => _photo3Path = v))),
        ]),
      ]),
    ));
  }

  Widget _buildSmallPhoto(int num, String? path, void Function(String?) onSet) {
    return GestureDetector(
      onTap: () => _showImagePickerFor(num),
      child: Container(
        height: 80,
        decoration: BoxDecoration(color: MC.surface2, borderRadius: BorderRadius.circular(10),
            border: Border.all(color: path != null ? MC.gold.withOpacity(0.3) : MC.border)),
        child: path != null
            ? Stack(children: [
                ClipRRect(borderRadius: BorderRadius.circular(10),
                    child: AppImage(path: path, fit: BoxFit.cover, width: double.infinity, height: 80)),
                Positioned(top: 4, right: 4, child: GestureDetector(
                  onTap: () => onSet(null),
                  child: Container(padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(color: MC.red.withOpacity(0.85), borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.close, size: 12, color: Colors.white)),
                )),
              ])
            : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.add_a_photo_outlined, color: MC.muted, size: 20),
                const SizedBox(height: 4),
                Text('${widget.lang=='tk'?'Surat':'Фото'} $num',
                    style: const TextStyle(color: MC.muted, fontSize: 10)),
              ]),
      ),
    );
  }

  Future<void> _showImagePickerFor(int slot) async {
    final src = await showModalBottomSheet<ImageSource>(
      context: context, backgroundColor: MC.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.camera_alt, color: MC.gold),
            title: Text(widget.lang=='tk'?'Kamera':'Камера', style: const TextStyle(color: MC.goldPale)),
            onTap: () => Navigator.pop(ctx, ImageSource.camera)),
        ListTile(leading: const Icon(Icons.photo_library, color: MC.gold),
            title: Text(widget.lang=='tk'?'Galereýa':'Галерея', style: const TextStyle(color: MC.goldPale)),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
      ])),
    );
    if (src == null) return;
    final xfile = await ImagePicker().pickImage(source: src, imageQuality: 80);
    if (xfile == null) return;
    setState(() {
      if (slot == 1) _photoPath = xfile.path;
      else if (slot == 2) _photo2Path = xfile.path;
      else _photo3Path = xfile.path;
    });
  }

  Widget _buildInfoCard() {
    return Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: BorderSide(color: MC.border)), child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.lang == 'tk' ? 'MAGLUMAT' : 'ИНФОРМАЦИЯ', style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
        const SizedBox(height: 10),
        TextField(controller: _nameCtrl, style: const TextStyle(color: MC.goldPale),
            decoration: InputDecoration(labelText: widget.lang == 'tk' ? 'Harydyň ady' : 'Название товара', hintText: 'Платье, блузка...')),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _category,
          dropdownColor: MC.surface2,
          style: const TextStyle(color: MC.goldPale),
          decoration: InputDecoration(labelText: widget.lang == 'tk' ? 'Kategoriýa' : 'Категория'),
          items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
          onChanged: (v) => setState(() => _category = v!),
        ),
        const SizedBox(height: 8),
        TextField(controller: _noteCtrl, style: const TextStyle(color: MC.goldPale),
            decoration: InputDecoration(labelText: widget.lang == 'tk' ? 'Bellik' : 'Заметка', hintText: 'Особенности товара...')),
        const SizedBox(height: 8),
        _buildColorSection(),
        const SizedBox(height: 8),
        TextField(controller: _minStockCtrl, keyboardType: TextInputType.number, style: const TextStyle(color: MC.goldPale),
            decoration: InputDecoration(labelText: widget.lang == 'tk' ? 'Min. galyndy' : 'Мин. остаток (уведомление)')),
        const SizedBox(height: 8),
        // Cargo and arrival dates
        Row(children: [
          Expanded(child: GestureDetector(
            onTap: () async {
              final d = await showDatePicker(context: context, initialDate: DateTime.now(),
                  firstDate: DateTime(2020), lastDate: DateTime(2030),
                  builder: (ctx, child) => Theme(data: ThemeData.dark(), child: child!));
              if (d != null) setState(() => _cargoDate = d);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(color: MC.surface2, borderRadius: BorderRadius.circular(9), border: Border.all(color: MC.border)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.lang=='tk'?'Kargo senesi':'Дата карго', style: const TextStyle(fontSize: 10, color: MC.muted)),
                Text(_cargoDate != null ? '${_cargoDate!.day}.${_cargoDate!.month}.${_cargoDate!.year}' : widget.lang=='tk'?'Saýla':'Выбрать',
                    style: TextStyle(fontSize: 12, color: _cargoDate != null ? MC.goldPale : MC.muted)),
              ]),
            ),
          )),
          const SizedBox(width: 8),
          Expanded(child: GestureDetector(
            onTap: () async {
              final d = await showDatePicker(context: context, initialDate: DateTime.now(),
                  firstDate: DateTime(2020), lastDate: DateTime(2030),
                  builder: (ctx, child) => Theme(data: ThemeData.dark(), child: child!));
              if (d != null) setState(() => _arrivalDate = d);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(color: MC.surface2, borderRadius: BorderRadius.circular(9), border: Border.all(color: MC.border)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.lang=='tk'?'Gelen senesi':'Дата прибытия', style: const TextStyle(fontSize: 10, color: MC.muted)),
                Text(_arrivalDate != null ? '${_arrivalDate!.day}.${_arrivalDate!.month}.${_arrivalDate!.year}' : widget.lang=='tk'?'Saýla':'Выбрать',
                    style: TextStyle(fontSize: 12, color: _arrivalDate != null ? MC.goldPale : MC.muted)),
              ]),
            ),
          )),
        ]),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _status,
          dropdownColor: MC.surface2,
          style: const TextStyle(color: MC.goldPale),
          decoration: InputDecoration(labelText: widget.lang == 'tk' ? 'Ýagdaý' : 'Статус товара'),
          items: [
            DropdownMenuItem(value: 'in_stock', child: Text(widget.lang=='tk'?'Bar':'В наличии')),
            DropdownMenuItem(value: 'in_transit', child: Row(children: [Text('🚚  '), Text(widget.lang=='tk'?'Ýolda (Cargo)':'В пути (Cargo)')])),
            DropdownMenuItem(value: 'reserved', child: Row(children: [Text('🔒  '), Text(widget.lang=='tk'?'Bronlanan':'Бронь')])),
          ],
          onChanged: (v) => setState(() => _status = v!),
        ),
      ]),
    ));
  }

  Widget _buildColorSection() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(widget.lang == 'tk' ? 'REŇKLER (islege bagly)' : 'ЦВЕТА ТОВАРА (необязательно)',
          style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: _colorHexMap.entries.map((e) {
        final isSelected = _selectedColors.contains(e.key);
        final color = Color(e.value);
        final isLight = color.computeLuminance() > 0.5;
        return GestureDetector(
          onTap: () {
            setState(() {
              if (isSelected) {
                _selectedColors.remove(e.key);
                _colorQtyCtrl.remove(e.key);
                _skuMatrix.remove(e.key);
              } else {
                _selectedColors.add(e.key);
                _colorQtyCtrl[e.key] = TextEditingController(text: '');
                // Initialize size matrix for this color
                final sizes = _noSize ? ['—'] : ['XS','S','M','L','XL','XXL','3XL'];
                _skuMatrix[e.key] = {for (final s in sizes) s: TextEditingController(text: '')};
              }
            });
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? Colors.white : color.withOpacity(0.3),
                width: isSelected ? 2.5 : 1,
              ),
              boxShadow: isSelected ? [BoxShadow(color: color.withOpacity(0.5), blurRadius: 6, spreadRadius: 1)] : null,
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (isSelected) Icon(Icons.check, size: 14, color: isLight ? Colors.black87 : Colors.white),
              if (isSelected) const SizedBox(width: 4),
              Text(e.key, style: TextStyle(fontSize: 11, color: isLight ? Colors.black87 : Colors.white, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400)),
            ]),
          ),
        );
      }).toList()),
      if (_selectedColors.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(
          widget.lang == 'tk' ? 'SKU MATRISASY (reňk × ölçeg)' : 'SKU МАТРИЦА (цвет × размер)',
          style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.5)),
        const SizedBox(height: 8),
        ..._selectedColors.map((colorName) {
          final hex = _colorHexMap[colorName] ?? 0xFF888888;
          final clr = Color(hex);
          final isLight = clr.computeLuminance() > 0.5;
          final sizeMap = _skuMatrix[colorName] ?? {};
          final sizes = _noSize ? ['—'] : ['XS','S','M','L','XL','XXL','3XL'];
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: clr.withOpacity(0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: clr.withOpacity(0.3)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 24, height: 24,
                  decoration: BoxDecoration(color: clr, shape: BoxShape.circle,
                      border: Border.all(color: Colors.white24)),
                  child: Center(child: Text(colorName[0],
                    style: TextStyle(fontSize: 11, color: isLight ? Colors.black87 : Colors.white, fontWeight: FontWeight.w700)))),
                const SizedBox(width: 8),
                Text(colorName, style: const TextStyle(fontSize: 13, color: MC.text, fontWeight: FontWeight.w500)),
              ]),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: sizes.map((sz) {
                final ctrl = sizeMap[sz] ?? TextEditingController(text: '0');
                return SizedBox(width: 60, child: Column(children: [
                  Text(sz, style: const TextStyle(fontSize: 10, color: MC.muted)),
                  const SizedBox(height: 2),
                  TextField(controller: ctrl, keyboardType: TextInputType.number,
                    style: const TextStyle(color: MC.text, fontSize: 12),
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(
                      contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      counterText: '',
                    ), maxLength: 3),
                ]));
              }).toList()),
            ]),
          );
        }),
      ],
    ]);
  }

  Widget _buildSizesCard() {
    return Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: BorderSide(color: MC.border)), child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.lang == 'tk' ? 'ÖLÇEGLER' : 'КОЛИЧЕСТВО ПО РАЗМЕРАМ', style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
        const SizedBox(height: 10),
        // Toggle no-size
        GestureDetector(
          onTap: () => setState(() => _noSize = !_noSize),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: MC.surface2.withOpacity(0.5), borderRadius: BorderRadius.circular(9)),
            child: Row(children: [
              Expanded(child: Text(widget.lang == 'tk' ? 'Ölçegsiz haryt (şaý-sepler, kosmetika...)' : 'Товар без размеров (бижутерия, косметика...)',
                  style: const TextStyle(fontSize: 12, color: MC.muted))),
              Switch(value: _noSize, onChanged: (v) => setState(() => _noSize = v), activeColor: MC.gold),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        if (_noSize)
          TextField(controller: _simpleQtyCtrl, keyboardType: TextInputType.number, style: const TextStyle(color: MC.goldPale),
              decoration: InputDecoration(labelText: widget.lang == 'tk' ? 'Mukdary' : 'Количество (шт)'))
        else
          GridView.count(
            crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6, crossAxisSpacing: 6, childAspectRatio: 2.2,
            children: _sizes.map((sz) => Row(children: [
              SizedBox(width: 32, child: Text(sz, style: const TextStyle(fontSize: 11, color: MC.muted, fontWeight: FontWeight.w500))),
              Expanded(child: TextField(
                controller: _sizeCtrl[sz],
                keyboardType: TextInputType.number,
                style: const TextStyle(color: MC.text, fontSize: 13),
                decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6)),
              )),
            ])).toList(),
          ),
      ]),
    ));
  }

  Widget _buildPriceCard() {
    return Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: MC.border, width: 0.8)), child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.lang == 'tk' ? 'BAHA HASAPLAMAK' : 'РАСЧЁТ ЦЕНЫ', style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
        const SizedBox(height: 10),
        // Custom price toggle
        GestureDetector(
          onTap: () => setState(() => _useCustomPrice = !_useCustomPrice),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: _useCustomPrice ? MC.gold.withOpacity(0.15) : MC.surface2,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: _useCustomPrice ? MC.gold : MC.border),
            ),
            child: Row(children: [
              Icon(_useCustomPrice ? Icons.toggle_on : Icons.toggle_off,
                  color: _useCustomPrice ? MC.gold : MC.muted, size: 26),
              const SizedBox(width: 10),
              Text(
                widget.lang == 'tk' ? 'Oz bahamy goy' : 'Своя цена (без расчёта)',
                style: TextStyle(fontSize: 13, color: _useCustomPrice ? MC.goldLight : MC.muted),
              ),
            ]),
          ),
        ),
        if (_useCustomPrice) ...[
          TextField(
            controller: _customPriceCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(color: MC.goldPale),
            onChanged: (v) => setState(() => _sellPrice = double.tryParse(v) ?? 0),
            decoration: InputDecoration(
              labelText: widget.lang == 'tk' ? 'Satuw bahasy (TMT)' : 'Цена продажи (TMT)',
              suffixText: 'TMT',
            ),
          ),
        ] else ...[
          TextField(
            controller: _cnyCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(color: MC.goldPale),
            onChanged: (_) => _calcPrice(),
            decoration: InputDecoration(
              labelText: widget.lang == 'tk' ? 'Satyn alysh bahasy (Y)' : 'Закупочная цена (¥)',
              hintText: '85',
            ),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(
              controller: _markupPctCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: MC.goldPale),
              onChanged: (_) => _syncFromPct(),
              decoration: InputDecoration(labelText: widget.lang == 'tk' ? '% goşmak' : '% Наценка'),
            )),
            const SizedBox(width: 8),
            Expanded(child: TextField(
              controller: _markupTmtCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: MC.goldPale),
              onChanged: (_) => _syncFromTmt(),
              decoration: InputDecoration(labelText: widget.lang == 'tk' ? '+ TMT mukdar' : '+ TMT сумма'),
            )),
          ]),
        ],
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: MC.surface2.withOpacity(0.5), borderRadius: BorderRadius.circular(9)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.lang == 'tk' ? 'KARGO (islege bagly)' : 'КАРГО (необязательно)',
                style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextField(controller: _weightCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(color: MC.text, fontSize: 12), onChanged: (_) => _calcPrice(),
                  decoration: InputDecoration(labelText: widget.lang=='tk'?'Agramy (kg)':'Вес (кг)',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8)))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: _cargoRateCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(color: MC.text, fontSize: 12), onChanged: (_) => _calcPrice(),
                  decoration: InputDecoration(labelText: widget.lang=='tk'?'Kargo ¥/kg':'Карго ¥/кг',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8)))),
            ]),
            const SizedBox(height: 6),
            TextField(controller: _defectCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(color: MC.text, fontSize: 12), onChanged: (_) => _calcPrice(),
                decoration: InputDecoration(
                  labelText: widget.lang=='tk' ? '% brak (islege bagly)' : '% брака/риска',
                  hintText: '3',
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                )),
          ]),
        ),
        if (_sellPrice > 0) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: MC.gold.withOpacity(0.08),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: MC.border),
            ),
            child: Column(children: [
              _priceRow('¥ Юань', '¥${double.tryParse(_cnyCtrl.text)?.toStringAsFixed(2) ?? '0'}'),
              _priceRow('\$ Доллар', '\$${_usd.toStringAsFixed(3)}'),
              if ((double.tryParse(_weightCtrl.text) ?? 0) > 0)
                _priceRow('+ Карго', '+${(((double.tryParse(_weightCtrl.text)??0)*(double.tryParse(_cargoRateCtrl.text)??0))*widget.rateTmt/widget.rateCny).toStringAsFixed(2)} TMT'),
              if ((double.tryParse(_defectCtrl.text) ?? 0) > 0)
                _priceRow('+ Брак ${_defectCtrl.text}%', '+${(_tmtCost * (double.tryParse(_defectCtrl.text)??0)/100).toStringAsFixed(2)} TMT'),
              _priceRow(widget.lang == 'tk' ? 'Hakyky özüne düş.' : 'Истинная себест.', '${_tmtCost.toStringAsFixed(2)} TMT'),
              _priceRowBig(widget.lang == 'tk' ? 'Satuw bahasy' : 'Цена продажи',
                  _sellPrice.toStringAsFixed(2) + ' TMT'),
            ]),
          ),
        ],
      ]),
    ));
  }

  Widget _priceRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(fontSize: 11, color: MC.muted)),
      Text(value, style: const TextStyle(fontSize: 12, color: MC.text, fontWeight: FontWeight.w500)),
    ]),
  );

  Widget _priceRowBig(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(fontSize: 12, color: MC.goldLight, fontWeight: FontWeight.w500)),
      Text(value, style: const TextStyle(fontSize: 16, color: MC.goldLight, fontWeight: FontWeight.w600)),
    ]),
  );
}
