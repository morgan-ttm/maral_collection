// report_screen.dart
import 'package:flutter/material.dart';
import '../main.dart';
import '../db/database_helper.dart';

class ReportScreen extends StatefulWidget {
  final String lang;
  const ReportScreen({super.key, required this.lang});
  @override State<ReportScreen> createState() => _ReportScreenState();
}
class _ReportScreenState extends State<ReportScreen> {
  String _period = 'today';
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _sales = [];
  bool _loading = true;
  bool _autoBkp = false;
  final _convCtrl = TextEditingController();
  double _convUsd = 0, _convTmt = 0;

  String t(String ru, String tk) => widget.lang == 'tk' ? tk : ru;

  @override void initState() { super.initState(); _load(); _loadBkpSetting(); }

  Future<void> _loadBkpSetting() async {
    final v = await DatabaseHelper.instance.getSetting('auto_backup') ?? 'false';
    setState(() => _autoBkp = v == 'true');
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    _stats = await DatabaseHelper.instance.getReportStats(_period);
    _sales = await DatabaseHelper.instance.getSales(period: _period);
    setState(() => _loading = false);
  }

  void _quickConvert(String val) {
    final r = DatabaseHelper.instance;
    // We need rates - get from settings
    DatabaseHelper.instance.getRate('rate_cny').then((cny) {
      DatabaseHelper.instance.getRate('rate_tmt').then((tmt) {
        final ca = double.tryParse(val) ?? 0;
        setState(() {
          _convUsd = ca > 0 ? ca / cny : 0;
          _convTmt = _convUsd * tmt;
        });
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return _loading
      ? const Center(child: CircularProgressIndicator(color: MC.gold))
      : SingleChildScrollView(padding: const EdgeInsets.all(12), child: Column(children: [
      // Period selector
      Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: MC.border, width: 0.8)), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('ПЕРИОД', 'DÖWÜR'), style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
        const SizedBox(height: 8),
        Row(children: [
          for (final p in [('today', t('Сегодня','Şu gün')), ('week', t('Неделя','Hepde')), ('month', t('Месяц','Aý')), ('all', t('Всё','Ählisi'))])
            Expanded(child: GestureDetector(
              onTap: () { setState(() => _period = p.$1); _load(); },
              child: Container(
                margin: const EdgeInsets.only(right: 4),
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: _period == p.$1 ? MC.gold.withOpacity(0.2) : MC.surface2,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _period == p.$1 ? MC.gold : MC.border),
                ),
                child: Text(p.$2, textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: _period == p.$1 ? MC.goldLight : MC.muted, fontWeight: FontWeight.w500)),
              ),
            )),
        ]),
      ]))),
      const SizedBox(height: 8),
      // Stats grid
      GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.8,
        children: [
          _statCard(t('Выручка сегодня','Şu günki'), (_stats['today_revenue'] ?? 0).toStringAsFixed(2), 'TMT', MC.goldLight),
          _statCard(t('Продано','Satylan'), (_stats['sales_count'] ?? 0).toString(), t('шт','sany'), MC.goldLight),
          _statCard(t('Общая выручка','Umumy'), (_stats['revenue'] ?? 0).toStringAsFixed(2), 'TMT', MC.goldLight),
          _statCard(t('Чистая прибыль','Arassa'), (_stats['net_profit'] ?? 0).toStringAsFixed(2), 'TMT',
              (_stats['net_profit'] ?? 0) >= 0 ? MC.green : MC.red),
          _statCard(t('Себестоимость','Özüne düş.'), (_stats['cost'] ?? 0).toStringAsFixed(2), 'TMT', MC.muted),
          _statCard(t('Расходы вычтены','Çykdajylar'), (_stats['expenses'] ?? 0).toStringAsFixed(2), 'TMT', MC.orange),
        ],
      ),
      const SizedBox(height: 8),
      // Converter
      Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: MC.border, width: 0.8)), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('КОНВЕРТЕР ¥→TMT', 'KONWERTOR ¥→TMT'), style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
        const SizedBox(height: 8),
        TextField(controller: _convCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(color: MC.goldPale), onChanged: _quickConvert,
            decoration: InputDecoration(hintText: t('Сумма в юанях...','Ýuan möçberi...'), suffixText: '¥')),
        if (_convTmt > 0) ...[
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(t('\$ Доллар','\$ Dollar'), style: const TextStyle(fontSize: 12, color: MC.muted)),
            Text('\$${_convUsd.toStringAsFixed(3)}', style: const TextStyle(fontSize: 13, color: MC.text, fontWeight: FontWeight.w500)),
          ]),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(t('Манат (TMT)','Manat (TMT)'), style: const TextStyle(fontSize: 12, color: MC.muted)),
            Text('${_convTmt.toStringAsFixed(2)} TMT', style: const TextStyle(fontSize: 15, color: MC.goldLight, fontWeight: FontWeight.w600)),
          ]),
        ],
      ]))),
      const SizedBox(height: 8),
      // Sales history with details
      Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: MC.border, width: 0.8)), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('ИСТОЧНИКИ ДОХОДА','GIRDEJI ÇEŞMELERI'), style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
              const SizedBox(height: 8),
              ..._sales.fold<Map<String,double>>({}, (map, s) {
                final key = s['is_instalment'] == 1 ? t('Рассрочка','Möhletli') : t('Продажа наличными','Nagt satuw');
                map[key] = (map[key] ?? 0) + (s['total'] as num).toDouble();
                return map;
              }).entries.map((e) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Row(children: [
                    Container(width: 10, height: 10, margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(color: e.key.contains('Рассрочка')||e.key.contains('Möhletli') ? MC.orange : MC.green, shape: BoxShape.circle)),
                    Text(e.key, style: const TextStyle(fontSize: 12, color: MC.goldPale)),
                  ]),
                  Text('${e.value.toStringAsFixed(2)} TMT', style: const TextStyle(fontSize: 12, color: MC.gold, fontWeight: FontWeight.w500)),
                ]),
              )),
              const Divider(color: MC.border),
              const SizedBox(height: 4),
              Text(t('ИСТОРИЯ ПРОДАЖ','SATUW TARYHY'), style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
        const SizedBox(height: 8),
        if (_sales.isEmpty) Text(t('Нет данных','Maglumat ýok'), style: const TextStyle(color: MC.muted, fontSize: 12))
        else ..._sales.take(15).map((s) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Container(width: 3, height: 36, decoration: BoxDecoration(color: s['is_instalment']==1 ? MC.orange : MC.green, borderRadius: BorderRadius.circular(2)), margin: const EdgeInsets.only(right: 10)),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s['date']?.toString().substring(0,10) ?? '', style: const TextStyle(fontSize: 11, color: MC.muted)),
              Text('${s['is_instalment']==1 ? (t("Рассрочка","Möhletli") + ": " + (s['inst_client'] ?? '')) : t("Продажа","Satuw")}',
                  style: const TextStyle(fontSize: 12, color: MC.goldPale)),
            ])),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${(s['total'] as num).toStringAsFixed(2)} TMT', style: const TextStyle(fontSize: 13, color: MC.gold, fontWeight: FontWeight.w500)),
              if ((s['discount'] as num? ?? 0) > 0)
                Text(t('скидка: ','arzanl.: ') + '${(s['discount'] as num).toStringAsFixed(2)}', style: const TextStyle(fontSize: 10, color: MC.muted)),
            ]),
          ]),
        )),
      ]))),
      const SizedBox(height: 8),
      // Auto backup card
      Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: MC.border, width: 0.8)), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('АВТОБЭКАП НА GOOGLE ДИСК','AWTO-ÄTIÝAÇ'), style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('Автоматический бэкап','Awtomatik ätiýaç'), style: const TextStyle(fontSize: 13, color: MC.text, fontWeight: FontWeight.w500)),
            Text(t('Сохраняет данные при каждом открытии отчёта','Her hasabat açylanda maglumat saklanýar'),
                style: const TextStyle(fontSize: 11, color: MC.muted)),
          ])),
          Switch(
            value: _autoBkp,
            onChanged: (v) async {
              setState(() => _autoBkp = v);
              await DatabaseHelper.instance.setSetting('auto_backup', v.toString());
              if (v) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(t('Автобэкап включён (Google Диск будет добавлен в следующей версии)','Awto-ätiýaç işjeňleşdirildi')),
                backgroundColor: MC.green.withOpacity(0.8),
              ));
            },
            activeColor: MC.gold,
          ),
        ]),
        const SizedBox(height: 8),
        Text(
          t('Google Disk - sleduyuschee obnovlenie. Poka ispolzuyte ruchnoy bekap iz Koshelka.',
            'Google Disk integrasyasy indiki tazelen. Hazir el bilen atiýac alyn.'),
          style: const TextStyle(fontSize: 11, color: MC.muted, fontStyle: FontStyle.italic),
        ),
      ]))),
    ]));
  }

  Widget _statCard(String label, String value, String unit, Color color) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: MC.surface, borderRadius: BorderRadius.circular(11), border: Border.all(color: MC.border)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(label, style: const TextStyle(fontSize: 10, color: MC.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
      const SizedBox(height: 3),
      Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: color)),
      Text(unit, style: const TextStyle(fontSize: 10, color: MC.muted)),
    ]),
  );
}

// expenses_screen.dart
class ExpensesScreen extends StatefulWidget {
  final String lang;
  const ExpensesScreen({super.key, required this.lang});
  @override State<ExpensesScreen> createState() => _ExpensesScreenState();
}
class _ExpensesScreenState extends State<ExpensesScreen> {
  List<Map<String, dynamic>> _expenses = [];
  final _catCtrl = ValueNotifier('Аренда');
  final _descCtrl = TextEditingController();
  final _amtCtrl = TextEditingController();
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async { final d = await DatabaseHelper.instance.getExpenses(); setState(() => _expenses = d); }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final todayStr = now.toString().substring(0,10);
    final todayTotal = _expenses.where((e) => e['date']?.toString().startsWith(todayStr)==true).fold(0.0,(s,e)=>s+(e['amount']as num).toDouble());
    final monthAgo = DateTime.now().subtract(const Duration(days: 30)).toString().substring(0,10);
    final monthTotal = _expenses.where((e) { final d = e['date']?.toString().substring(0,10) ?? ''; return d.compareTo(monthAgo) >= 0; }).fold(0.0,(s,e)=>s+(e['amount']as num).toDouble());

    return SingleChildScrollView(padding: const EdgeInsets.all(12), child: Column(children: [
      Row(children: [
        Expanded(child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: MC.surface, borderRadius: BorderRadius.circular(11), border: Border.all(color: MC.border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Сегодня', style: TextStyle(fontSize: 10, color: MC.muted)), Text(todayTotal.toStringAsFixed(0), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w500, color: MC.red)), const Text('TMT', style: TextStyle(fontSize: 10, color: MC.muted))]))),
        const SizedBox(width: 8),
        Expanded(child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: MC.surface, borderRadius: BorderRadius.circular(11), border: Border.all(color: MC.border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('За месяц', style: TextStyle(fontSize: 10, color: MC.muted)), Text(monthTotal.toStringAsFixed(0), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w500, color: MC.red)), const Text('TMT', style: TextStyle(fontSize: 10, color: MC.muted))]))),
      ]),
      const SizedBox(height: 10),
      Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: BorderSide(color: MC.border)), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('ДОБАВИТЬ РАСХОД', style: TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
        const SizedBox(height: 10),
        ValueListenableBuilder<String>(valueListenable: _catCtrl, builder: (_, cat, __) => DropdownButtonFormField<String>(
          value: cat, dropdownColor: MC.surface2, style: const TextStyle(color: MC.goldPale),
          decoration: InputDecoration(labelText: widget.lang=='tk'?'Kategoriýa':'Категория'),
          items: ['Аренда','Доставка','Упаковка','Зарплата сотрудника','Другое'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
          onChanged: (v) => _catCtrl.value = v!,
        )),
        const SizedBox(height: 8),
        TextField(controller: _descCtrl, style: const TextStyle(color: MC.goldPale), decoration: InputDecoration(labelText: widget.lang=='tk'?'Beýany':'Описание')),
        const SizedBox(height: 8),
        TextField(controller: _amtCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), style: const TextStyle(color: MC.goldPale), decoration: InputDecoration(labelText: widget.lang=='tk'?'Mukdary (TMT)':'Сумма (TMT)')),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () async {
          final amt = double.tryParse(_amtCtrl.text) ?? 0;
          if (amt <= 0) return;
          final now2 = DateTime.now().toIso8601String();
          await DatabaseHelper.instance.insertExpense({'category': _catCtrl.value, 'description': _descCtrl.text, 'amount': amt, 'date': now2, 'created_at': now2});
          final bal = await DatabaseHelper.instance.getWalletBalance();
          await DatabaseHelper.instance.updateWalletBalance(bal - amt);
          await DatabaseHelper.instance.insertWalletHistory({'type': 'expense', 'category': _catCtrl.value, 'description': '${_catCtrl.value}${_descCtrl.text.isNotEmpty?' — ${_descCtrl.text}':''}', 'amount': amt, 'date': now2, 'created_at': now2});
          _descCtrl.clear(); _amtCtrl.clear();
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✓ Расход добавлен'), backgroundColor: Colors.green));
          _load();
        }, child: const Text('Добавить расход'))),
      ]))),
      const SizedBox(height: 8),
      Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: BorderSide(color: MC.border)), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('ИСТОРИЯ РАСХОДОВ', style: TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
        const SizedBox(height: 8),
        ..._expenses.take(15).map((e) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${e['category']}${(e['description']as String?)?.isNotEmpty==true?' — ${e['description']}':''}', style: const TextStyle(fontSize: 12, color: MC.goldPale)),
            Text(e['date']?.toString().substring(0,10)??'', style: const TextStyle(fontSize: 10, color: MC.muted)),
          ])),
          Text('−${(e['amount']as num).toStringAsFixed(2)} TMT', style: const TextStyle(fontSize: 12, color: MC.red, fontWeight: FontWeight.w500)),
        ]))),
        if (_expenses.isEmpty) Text(widget.lang=='tk'?'Chykdajy yok':'Расходов нет', style: const TextStyle(color: MC.muted, fontSize: 12)),
      ]))),
    ]));
  }
}

// guide_screen.dart
class GuideScreen extends StatelessWidget {
  final String lang;
  const GuideScreen({super.key, required this.lang});
  String _t(String ru, String tk) => lang == 'tk' ? tk : ru;

  @override
  Widget build(BuildContext context) {
    final items = [
      (_t('📦 Склад','📦 Ammar'), _t('Все товары с фото, ценами и остатками по размерам (XS → 5XL). Жёлтый — мало, красный — нет.','Ähli harytlar surat, baha we ölçeg galyndylary bilen. Sary — az, gyzyl — ýok.')),
      ('✦ Добавить товар', 'Фото → название → размеры → цена в юанях. Приложение само пересчитывает в манаты. Для бижутерии включите "Товар без размеров".'),
      ('💳 Касса', 'Найдите товар → выберите размер → добавится в корзину. В чеке видны остатки. Кнопка "Рассрочка" для покупки в рассрочку.'),
      ('⏳ Рассрочка', 'Все активные рассрочки. Кнопка "Частичная оплата" или "Выплачено" закрывает долг и пополняет кошелёк.'),
      ('💰 Кошелёк', '"Доход" — для зарплаты и личных денег. "Закупка" — списывает манаты по курсу когда переводите в юани. Можно указать курс посредника.'),
      ('💸 Расходы', 'Аренда, доставка, упаковка. Автоматически списываются с кошелька и учитываются в чистой прибыли.'),
      ('📊 Отчёт', 'Выручка, прибыль, продажи. Фильтр по периоду. Чистая прибыль = выручка − себестоимость − расходы.'),
      ('💾 Бэкап', 'В разделе Кошелёк → кнопки CSV и JSON. CSV открывается в Excel. JSON — полный бэкап. Делайте раз в неделю!'),
      ('💱 Курсы валют', 'Нажмите на цифру курса в шапке — введите актуальный. Все расчёты пересчитаются.'),
    ];
    return SingleChildScrollView(padding: const EdgeInsets.all(12), child: Column(children: [
      Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: BorderSide(color: MC.border)), child: Padding(padding: const EdgeInsets.all(12), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: items.map((item) => Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item.$1, style: const TextStyle(fontSize: 13, color: MC.goldLight, fontWeight: FontWeight.w500)),
          const SizedBox(height: 3),
          Text(item.$2, style: const TextStyle(fontSize: 12, color: MC.muted, height: 1.5)),
          const Divider(color: MC.border, height: 20),
        ]))).toList(),
      ))),
    ]));
  }
}
