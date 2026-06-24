import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../main.dart';
import '../db/database_helper.dart';

class SocialScreen extends StatefulWidget {
  final String lang;
  const SocialScreen({super.key, required this.lang});
  @override State<SocialScreen> createState() => _SocialScreenState();
}

class _SocialScreenState extends State<SocialScreen> {
  List<Map<String, dynamic>> _products = [];
  Map<String, dynamic>? _selectedProduct;
  String _platform = 'instagram';
  String _postLang = 'ru';
  String _generatedPost = '';
  bool _loading = false;
  String _apiKey = '';

  String _l(String ru, String tk) => widget.lang == 'tk' ? tk : ru;

  @override void initState() { super.initState(); _loadProducts(); _loadKey(); }

  Future<void> _loadKey() async {
    final key = await DatabaseHelper.instance.getSetting('gemini_key') ?? '';
    setState(() => _apiKey = key);
  }

  Future<void> _loadProducts() async {
    final data = await DatabaseHelper.instance.getAllProducts();
    setState(() => _products = data.where((p) => (p['status'] as String? ?? 'in_stock') == 'in_stock').toList());
  }

  Future<void> _generatePost() async {
    if (_selectedProduct == null) return;
    setState(() { _loading = true; _generatedPost = ''; });

    final p = _selectedProduct!;
    final name = p['name'] as String? ?? '';
    final price = (p['sell_price'] as num?)?.toStringAsFixed(0) ?? '0';
    final cost = (p['tmt_cost'] as num?)?.toStringAsFixed(0) ?? '0';
    final note = p['note'] as String? ?? '';
    final colors = (p['color'] as String? ?? '').split(',').where((c) => c.isNotEmpty).join(', ');
    final markup = price.isNotEmpty && cost.isNotEmpty
        ? (((double.tryParse(price) ?? 0) - (double.tryParse(cost) ?? 0)) / (double.tryParse(cost) ?? 1) * 100).toStringAsFixed(0)
        : '0';

    // Get sales stats for this product
    final allSales = await DatabaseHelper.instance.getSales();
    int soldQty = 0;
    for (final s in allSales) {
      final items = await DatabaseHelper.instance.getSaleItems(s['id'] as int);
      for (final item in items) {
        if (item['product_name'] == name) soldQty += (item['qty'] as int? ?? 0);
      }
    }

    final platformName = _platform == 'instagram' ? 'Instagram' : _platform == 'tiktok' ? 'TikTok' : 'Instagram Stories';
    final langName = _postLang == 'ru' ? 'русском' : _postLang == 'tk' ? 'туркменском' : 'русском И туркменском';

    if (_apiKey.isNotEmpty) {
      // Use Gemini AI for deep analysis
      try {
        final prompt = '''Ты SMM-специалист магазина одежды "Maral Collection" в Туркменистане.
Создай продающий пост для $platformName на $langName языке.

ДАННЫЕ ТОВАРА:
- Название: $name
- Цена продажи: $price TMT
- Себестоимость: $cost TMT (наценка $markup%)
- Описание: ${note.isNotEmpty ? note : 'нет'}
- Доступные цвета: ${colors.isNotEmpty ? colors : 'не указано'}
- Продано всего: $soldQty шт

ТРЕБОВАНИЯ:
1. ${_platform == 'tiktok' ? 'Короткий энергичный текст для TikTok (макс 150 слов)' : _platform == 'stories' ? 'Очень короткий для Stories (2-3 строки + хэштеги)' : 'Полный пост для Instagram с описанием и хэштегами'}
2. Используй релевантные эмодзи
3. Добавь хэштеги: #MaralCollection #Туркменистан #Ашхабад и другие по теме
4. Создай ощущение срочности и эксклюзивности
5. ${soldQty > 0 ? 'Упомяни что товар популярен (продано $soldQty шт)' : 'Акцентируй на новинке'}
6. Призыв к действию: написать в директ или WhatsApp
${_postLang == 'both' ? '7. Напиши ДВА варианта: сначала на русском, потом на туркменском' : ''}

Выдай ТОЛЬКО текст поста, без объяснений.''';

        final response = await http.post(
          Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent'),
          headers: {'Content-Type': 'application/json', 'X-goog-api-key': _apiKey},
          body: jsonEncode({
            'contents': [{'role': 'user', 'parts': [{'text': prompt}]}],
            'generationConfig': {'temperature': 0.9, 'maxOutputTokens': 800},
          }),
        ).timeout(const Duration(seconds: 30));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final text = data['candidates']?[0]?['content']?['parts']?[0]?['text'] as String? ?? '';
          setState(() { _generatedPost = text; _loading = false; });
          return;
        }
      } catch (e) {
        debugPrint('AI post error: $e');
      }
    }

    // Fallback: template-based post
    setState(() {
      _generatedPost = _buildTemplate(name, price, note, colors, soldQty);
      _loading = false;
    });
  }

  String _buildTemplate(String name, String price, String note, String colors, int sold) {
    final emoji = _getEmoji(name);
    if (_postLang == 'tk') {
      return '''$emoji $name $emoji

✨ Maral Collection-da täzelik!
${note.isNotEmpty ? '\n📝 $note\n' : ''}
💰 Bahasy: $price TMT
${colors.isNotEmpty ? '🎨 Reňkleri: $colors\n' : ''}${sold > 0 ? '🔥 $sold sany satyldy — meşhur haryt!\n' : ''}
📦 Bar — howlugýan bolsaňyz!
📲 Sargyt: DM ýa-da WhatsApp

#MaralCollection #Aşgabat #TürkmenistanModa #${name.replaceAll(' ', '')}TM''';
    } else if (_postLang == 'both') {
      return '''$emoji $name — $price TMT $emoji

✨ Новинка в Maral Collection!
${note.isNotEmpty ? '📝 $note\n' : ''}${colors.isNotEmpty ? '🎨 Цвета: $colors\n' : ''}${sold > 0 ? '🔥 Продано уже $sold шт!\n' : ''}📲 Заказ: директ или WhatsApp

#MaralCollection #Ашхабад

---

$emoji $name — $price TMT $emoji

✨ Maral Collection-da täzelik!
📲 Sargyt: DM ýa-da WhatsApp

#MaralCollection #Aşgabat''';
    }
    return '''$emoji $name $emoji

✨ Новинка в Maral Collection!
${note.isNotEmpty ? '\n📝 $note\n' : ''}
💰 Цена: $price TMT
${colors.isNotEmpty ? '🎨 Цвета: $colors\n' : ''}${sold > 0 ? '🔥 Уже продали $sold шт — хит продаж!\n' : ''}
📦 В наличии — успей заказать!
📲 Для заказа: директ или WhatsApp
🚚 Доставка по всему Туркменистану

#MaralCollection #Ашхабад #МодаТМ #${name.replaceAll(' ', '')} #НовинкаМоды''';
  }

  String _getEmoji(String name) {
    final l = name.toLowerCase();
    if (l.contains('пижам') || l.contains('pižam')) return '🛌';
    if (l.contains('платье') || l.contains('köýnek')) return '👗';
    if (l.contains('куртк')) return '🧥';
    if (l.contains('джинс')) return '👖';
    if (l.contains('майк') || l.contains('футбол')) return '👕';
    if (l.contains('чай') || l.contains('çaý')) return '🍵';
    if (l.contains('сумк') || l.contains('çanta')) return '👜';
    return '✨';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MC.bg,
      body: SingleChildScrollView(padding: const EdgeInsets.all(12), child: Column(children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: MC.surface, borderRadius: BorderRadius.circular(13), border: Border.all(color: MC.border)),
          child: Row(children: [
            const Text('📱', style: TextStyle(fontSize: 20)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_l('ГЕНЕРАТОР ПОСТОВ', 'POST DÖREDIJI'),
                  style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
              Text(
                _apiKey.isNotEmpty
                    ? _l('✅ ИИ подключён — глубокий анализ товара', '✅ AI birikdirilen — çuňňur haryt derňewi')
                    : _l('⚠️ Без ИИ — базовый шаблон. Добавьте ключ Gemini в разделе ИИ', '⚠️ AI ýok — esas şablon'),
                style: TextStyle(fontSize: 11, color: _apiKey.isNotEmpty ? MC.green : MC.orange),
              ),
            ])),
          ]),
        ),
        const SizedBox(height: 10),
        Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: MC.border, width: 0.8)),
          child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_l('ТОВАР', 'HARYT'), style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
            const SizedBox(height: 8),
            DropdownButtonFormField<Map<String, dynamic>>(
              value: _selectedProduct,
              dropdownColor: MC.surface2,
              style: const TextStyle(color: MC.goldPale),
              hint: Text(_l('Выберите товар...', 'Haryt saýlaň...'), style: const TextStyle(color: MC.muted, fontSize: 13)),
              decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
              items: _products.map((p) => DropdownMenuItem(
                value: p,
                child: Text('${p['name']} — ${(p['sell_price'] as num?)?.toStringAsFixed(0)} TMT',
                    style: const TextStyle(fontSize: 13)),
              )).toList(),
              onChanged: (v) => setState(() { _selectedProduct = v; _generatedPost = ''; }),
            ),
          ])),
        ),
        const SizedBox(height: 8),
        Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: MC.border, width: 0.8)),
          child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
            Row(children: [
              for (final p in [('instagram','📸 Instagram'), ('tiktok','🎵 TikTok'), ('stories','📷 Stories')])
                Expanded(child: Padding(padding: const EdgeInsets.only(right: 4),
                  child: GestureDetector(
                    onTap: () => setState(() => _platform = p.$1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _platform == p.$1 ? MC.gold.withOpacity(0.2) : MC.surface2,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _platform == p.$1 ? MC.gold : MC.border),
                      ),
                      child: Text(p.$2, textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 10, color: _platform == p.$1 ? MC.goldLight : MC.muted)),
                    ),
                  ))),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              for (final l in [('ru','🇷🇺 Рус'), ('tk','🇹🇲 TK'), ('both','🌐 Оба')])
                Expanded(child: Padding(padding: const EdgeInsets.only(right: 4),
                  child: GestureDetector(
                    onTap: () => setState(() => _postLang = l.$1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _postLang == l.$1 ? MC.gold.withOpacity(0.2) : MC.surface2,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _postLang == l.$1 ? MC.gold : MC.border),
                      ),
                      child: Text(l.$2, textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 10, color: _postLang == l.$1 ? MC.goldLight : MC.muted)),
                    ),
                  ))),
            ]),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: ElevatedButton.icon(
              onPressed: _selectedProduct != null && !_loading ? _generatePost : null,
              icon: _loading
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.auto_awesome, size: 18),
              label: Text(_loading
                  ? _l('ИИ пишет пост...', 'AI post ýazýar...')
                  : _l('Сгенерировать через ИИ', 'AI arkaly dör et')),
              style: ElevatedButton.styleFrom(
                backgroundColor: MC.gold, foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            )),
          ])),
        ),
        if (_generatedPost.isNotEmpty) ...[
          const SizedBox(height: 8),
          Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: BorderSide(color: MC.gold.withOpacity(0.4))),
            child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(_l('ГОТОВЫЙ ПОСТ', 'TAÝYN POST'),
                    style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
                GestureDetector(
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: _generatedPost));
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(_l('✓ Пост скопирован!', '✓ Post göçürildi!')),
                      backgroundColor: MC.green.withOpacity(0.8), duration: const Duration(seconds: 2),
                    ));
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: MC.gold.withOpacity(0.15), borderRadius: BorderRadius.circular(8), border: Border.all(color: MC.gold.withOpacity(0.4))),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.copy, size: 14, color: MC.gold),
                      const SizedBox(width: 4),
                      Text(_l('Копировать', 'Göçür'), style: const TextStyle(fontSize: 11, color: MC.gold)),
                    ]),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              SelectableText(_generatedPost, style: const TextStyle(fontSize: 13, color: MC.text, height: 1.7)),
            ])),
          ),
        ],
        const SizedBox(height: 20),
      ])),
    );
  }
}
