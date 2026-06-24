import 'package:sqflite/sqflite.dart';
// wallet_screen.dart
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'dart:convert';
import '../main.dart';
import '../db/database_helper.dart';

class WalletScreen extends StatefulWidget {
  final double rateCny, rateTmt;
  final String lang;
  const WalletScreen({super.key, required this.rateCny, required this.rateTmt, required this.lang});
  @override State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  double _balance = 0;
  List<Map<String, dynamic>> _history = [];
  String _filter = 'all';
  bool _loading = true;
  bool _gdriveLoading = false;
  bool _autoBkpDrive = false;

  @override void initState() {
    super.initState();
    _load();
    DatabaseHelper.instance.getSetting('auto_backup_drive').then((v) {
      if (mounted) setState(() => _autoBkpDrive = v == 'true');
    });
  }

  Future<void> _load() async {
    _balance = await DatabaseHelper.instance.getWalletBalance();
    final hist = _filter == 'all' ? await DatabaseHelper.instance.getWalletHistory()
        : await DatabaseHelper.instance.getWalletHistory(type: _filter);
    setState(() { _history = hist; _loading = false; });
  }

  void _showAddIncome() {
    final amtCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String cat = 'Зарплата';
    final cats = ['Зарплата', 'Личные деньги', 'Инвестиции', 'Другое'];
    showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: MC.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) => Padding(
        padding: EdgeInsets.only(left: 16, right: 16, top: 16, bottom: MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('💵 Добавить доход', style: TextStyle(fontSize: 15, color: MC.goldLight, fontWeight: FontWeight.w500)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: cats.map((c) => GestureDetector(
            onTap: () => setS(() => cat = c),
            child: Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: cat == c ? MC.gold.withOpacity(0.2) : MC.surface2, borderRadius: BorderRadius.circular(9), border: Border.all(color: cat == c ? MC.gold : MC.border)),
              child: Text(c, style: TextStyle(fontSize: 12, color: cat == c ? MC.goldLight : MC.muted))),
          )).toList()),
          const SizedBox(height: 8),
          TextField(controller: descCtrl, style: const TextStyle(color: MC.goldPale), decoration: const InputDecoration(labelText: 'Описание')),
          const SizedBox(height: 8),
          TextField(controller: amtCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), style: const TextStyle(color: MC.goldPale), decoration: const InputDecoration(labelText: 'Сумма (TMT)')),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: ElevatedButton(
            onPressed: () async {
              final amt = double.tryParse(amtCtrl.text) ?? 0;
              if (amt <= 0) return;
              final now = DateTime.now().toIso8601String();
              await DatabaseHelper.instance.updateWalletBalance(_balance + amt);
              await DatabaseHelper.instance.insertWalletHistory({'type': 'income', 'category': cat, 'description': '$cat${descCtrl.text.isNotEmpty ? ' — ${descCtrl.text}' : ''}', 'amount': amt, 'date': now, 'created_at': now});
              Navigator.pop(ctx); _load();
            },
            child: const Text('Добавить доход'),
          )),
        ]),
      )),
    );
  }

  void _showBuy() {
    final cnyCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final rateCnyCtrl = TextEditingController();
    final rateTmtCtrl = TextEditingController();
    showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: MC.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        double tmt = 0;
        void calcTmt() {
          final cny = double.tryParse(cnyCtrl.text) ?? 0;
          final rc = double.tryParse(rateCnyCtrl.text) ?? widget.rateCny;
          final rt = double.tryParse(rateTmtCtrl.text) ?? widget.rateTmt;
          setS(() => tmt = (cny / rc) * rt);
        }
        return Padding(
          padding: EdgeInsets.only(left: 16, right: 16, top: 16, bottom: MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('🛒 Закупка товара', style: TextStyle(fontSize: 15, color: MC.goldLight, fontWeight: FontWeight.w500)),
            const SizedBox(height: 12),
            TextField(controller: cnyCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), style: const TextStyle(color: MC.goldPale), onChanged: (_) => calcTmt(), decoration: const InputDecoration(labelText: 'Сумма в юанях (¥)')),
            const SizedBox(height: 8),
            Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: MC.gold.withOpacity(0.06), borderRadius: BorderRadius.circular(9), border: Border.all(color: MC.border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('КУРС ПОСРЕДНИКА (необязательно)', style: TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: TextField(controller: rateCnyCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), style: const TextStyle(color: MC.text, fontSize: 12), onChanged: (_) => calcTmt(), decoration: const InputDecoration(labelText: '\$1 = ? ¥', contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: rateTmtCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), style: const TextStyle(color: MC.text, fontSize: 12), onChanged: (_) => calcTmt(), decoration: const InputDecoration(labelText: '\$1 = ? TMT', contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)))),
              ]),
            ])),
            if (tmt > 0) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: MC.gold.withOpacity(0.08), borderRadius: BorderRadius.circular(9)), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Спишется TMT:', style: TextStyle(fontSize: 13, color: MC.muted)),
              Text('${tmt.toStringAsFixed(2)} TMT', style: const TextStyle(fontSize: 15, color: MC.goldLight, fontWeight: FontWeight.w600)),
            ]))),
            TextField(controller: noteCtrl, style: const TextStyle(color: MC.goldPale), decoration: const InputDecoration(labelText: 'Комментарий')),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: ElevatedButton(
              onPressed: () async {
                final cny = double.tryParse(cnyCtrl.text) ?? 0;
                if (cny <= 0 || tmt <= 0) return;
                if (tmt > _balance) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Недостаточно средств!'), backgroundColor: MC.red)); return; }
                final now = DateTime.now().toIso8601String();
                await DatabaseHelper.instance.updateWalletBalance(_balance - tmt);
                await DatabaseHelper.instance.insertWalletHistory({'type': 'expense', 'category': 'Закупка', 'description': 'Закупка ¥$cny${noteCtrl.text.isNotEmpty ? ' — ${noteCtrl.text}' : ''}', 'amount': tmt, 'date': now, 'created_at': now});
                Navigator.pop(ctx); _load();
              },
              child: const Text('Списать с кошелька'),
            )),
          ]),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _loading ? const Center(child: CircularProgressIndicator(color: MC.gold))
        : SingleChildScrollView(padding: const EdgeInsets.all(12), child: Column(children: [
      Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: MC.gold.withOpacity(0.08), borderRadius: BorderRadius.circular(13), border: Border.all(color: MC.border)),
        child: Column(children: [
          const Text('Баланс кошелька', style: TextStyle(fontSize: 11, color: MC.muted)),
          const SizedBox(height: 6),
          Text('${_balance.toStringAsFixed(2)} TMT', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w500, color: MC.goldLight)),
          Text('≈ \$${(_balance / widget.rateTmt).toStringAsFixed(2)} · ≈ ¥${(_balance / widget.rateTmt * widget.rateCny).toStringAsFixed(2)}', style: const TextStyle(fontSize: 12, color: MC.muted)),
        ]),
      ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: ElevatedButton.icon(onPressed: _showAddIncome, icon: const Icon(Icons.add), label: const Text('Доход'), style: ElevatedButton.styleFrom(backgroundColor: MC.green.withOpacity(0.3), foregroundColor: MC.green))),
        const SizedBox(width: 8),
        Expanded(child: ElevatedButton.icon(onPressed: _showBuy, icon: const Icon(Icons.shopping_cart_outlined), label: const Text('Закупка'), style: ElevatedButton.styleFrom(backgroundColor: MC.surface2, foregroundColor: MC.goldLight))),
      ]),
      const SizedBox(height: 10),
      Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: BorderSide(color: MC.border)), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('ИСТОРИЯ', style: TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
        const SizedBox(height: 8),
        Row(children: [
          for (final f in [('all','Всё'), ('income','Доходы'), ('expense','Расходы')])
            Padding(padding: const EdgeInsets.only(right: 6), child: GestureDetector(
              onTap: () { _filter = f.$1; _load(); },
              child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(color: _filter == f.$1 ? MC.gold.withOpacity(0.2) : MC.surface2, borderRadius: BorderRadius.circular(20), border: Border.all(color: _filter == f.$1 ? MC.gold : MC.border)),
                child: Text(f.$2, style: TextStyle(fontSize: 11, color: _filter == f.$1 ? MC.goldLight : MC.muted))),
            )),
        ]),
        const SizedBox(height: 8),
        ..._history.map((h) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(h['description'] ?? '', style: const TextStyle(fontSize: 12, color: MC.goldPale)),
            Text('${h['date']?.toString().substring(0, 10) ?? ''} · ${h['category'] ?? ''}', style: const TextStyle(fontSize: 10, color: MC.muted)),
          ])),
          Text('${h['type'] == 'income' ? '+' : '−'}${(h['amount'] as num).toStringAsFixed(2)} TMT',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: h['type'] == 'income' ? MC.green : MC.red)),
        ]))),
        if (_history.isEmpty) const Center(child: Text('История пуста', style: TextStyle(color: MC.muted, fontSize: 12))),
      ]))),
      const SizedBox(height: 8),
      _buildBackupCard(),
    ]));
  }

  Widget _buildBackupCard() {
    return Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: BorderSide(color: MC.border)), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('БЭКАП ДАННЫХ', style: TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
      const SizedBox(height: 10),
      SizedBox(width: double.infinity, child: ElevatedButton.icon(
        onPressed: _exportCSV,
        icon: const Icon(Icons.download),
        label: const Text('Скачать CSV таблицу'),
        style: ElevatedButton.styleFrom(backgroundColor: MC.green.withOpacity(0.3), foregroundColor: MC.green),
      )),
      const SizedBox(height: 6),
      SizedBox(width: double.infinity, child: ElevatedButton.icon(
        onPressed: _exportJSON,
        icon: const Icon(Icons.save),
        label: Text(widget.lang == 'tk' ? 'Doly yedek (.json)' : 'Полный бэкап (.json)'),
        style: ElevatedButton.styleFrom(backgroundColor: MC.surface2, foregroundColor: MC.goldLight),
      )),
      const SizedBox(height: 6),
      const Divider(color: MC.border),
      const SizedBox(height: 6),
      // Google Drive via Share
      Card(color: MC.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: MC.border, width: 0.8)),
        child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('☁️', style: TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            Text(widget.lang=='tk'?'GOOGLE DISK':'GOOGLE ДИСК',
                style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
          ]),
          const SizedBox(height: 6),
          Text(
            widget.lang=='tk'
              ? 'Yedegi paýlaşyň we Google Disk-i saýlaň'
              : 'Нажмите "Поделиться бэкапом" → выберите Google Диск в меню',
            style: const TextStyle(fontSize: 11, color: MC.muted)),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: ElevatedButton.icon(
            onPressed: _gdriveLoading ? null : _shareToGDrive,
            icon: _gdriveLoading
                ? const SizedBox(width:14,height:14,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white))
                : const Icon(Icons.cloud_upload_outlined, size: 16),
            label: Text(widget.lang=='tk'?'Google Disk-e iberiň':'Поделиться бэкапом → Google Диск'),
            style: ElevatedButton.styleFrom(backgroundColor: MC.gold, foregroundColor: Colors.white),
          )),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Expanded(child: Text(
              widget.lang=='tk'?'Awto-bölüşmek açylanda':'Автоотправка при открытии',
              style: const TextStyle(fontSize: 11, color: MC.muted))),
            Switch(
              value: _autoBkpDrive,
              onChanged: (v) async {
                setState(() => _autoBkpDrive = v);
                await DatabaseHelper.instance.setSetting('auto_backup_drive', v.toString());
              },
              activeColor: MC.gold,
            ),
          ]),
        ]))),
      const SizedBox(height: 8),
      SizedBox(width: double.infinity, child: ElevatedButton.icon(
        onPressed: _restoreBackup,
        icon: const Icon(Icons.restore),
        label: Text(widget.lang == 'tk' ? 'Yedekden dikelt (JSON)' : 'Восстановить из файла (.json)'),
        style: ElevatedButton.styleFrom(backgroundColor: MC.red.withOpacity(0.2), foregroundColor: MC.red),
      )),
      const SizedBox(height: 6),
      Text(
        widget.lang == 'tk'
          ? 'Yedekden dikeltmek mevjut maglumatlary chapraz eder!'
          : 'ВНИМАНИЕ: восстановление перезапишет все текущие данные!',
        style: const TextStyle(fontSize: 11, color: MC.red),
      ),
    ])));
  }


  Future<void> _restoreBackup() async {
    // Show dialog to paste path or use Downloads folder
    final pathCtrl = TextEditingController();
    final confirmed = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: MC.surface,
        title: Text(widget.lang == 'tk' ? 'Yedekden dikelt' : 'Восстановить из бэкапа',
            style: const TextStyle(color: MC.goldLight)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            widget.lang == 'tk'
              ? 'JSON faýlynyň ýolyny giriziň:'
              : 'Введите путь к JSON файлу бэкапа:',
            style: const TextStyle(color: MC.muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: pathCtrl,
            style: const TextStyle(color: MC.text, fontSize: 12),
            decoration: const InputDecoration(
              hintText: '/storage/emulated/0/Download/maral_backup_2026-05-01.json',
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.lang == 'tk'
              ? 'Duýduryş: Bu hereket häzirki ähli maglumatlary çalyşar!'
              : 'ВНИМАНИЕ: заменит все текущие данные!',
            style: const TextStyle(color: MC.red, fontSize: 11),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(widget.lang == 'tk' ? 'Bes et' : 'Отмена',
                style: const TextStyle(color: MC.muted)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, pathCtrl.text.trim()),
            style: ElevatedButton.styleFrom(backgroundColor: MC.red),
            child: Text(widget.lang == 'tk' ? 'Dikelt' : 'Восстановить'),
          ),
        ],
      ),
    );

    if (confirmed == null || confirmed.isEmpty) return;

    try {
      final file = File(confirmed);
      if (!await file.exists()) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(widget.lang == 'tk' ? 'Fayl tapylmady!' : 'Файл не найден!'),
          backgroundColor: MC.red,
        ));
        return;
      }

      final jsonStr = await file.readAsString();
      final data = jsonDecode(jsonStr) as Map<String, dynamic>;

      if (!data.containsKey('products') || !data.containsKey('sales')) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(widget.lang == 'tk' ? 'Nadogry fayl formaty' : 'Неверный формат файла'),
          backgroundColor: MC.red,
        ));
        return;
      }

      final db = await DatabaseHelper.instance.database;
      await db.transaction((txn) async {
        for (final table in ['products','sales','sale_items','instalments',
            'instalment_items','wallet_history','expenses','settings']) {
          await txn.delete(table);
        }
        for (final row in (data['products'] as List? ?? [])) {
          await txn.insert('products', Map<String, dynamic>.from(row as Map));
        }
        for (final row in (data['sales'] as List? ?? [])) {
          await txn.insert('sales', Map<String, dynamic>.from(row as Map));
        }
        for (final row in (data['sale_items'] as List? ?? [])) {
          await txn.insert('sale_items', Map<String, dynamic>.from(row as Map));
        }
        for (final row in (data['instalments'] as List? ?? [])) {
          await txn.insert('instalments', Map<String, dynamic>.from(row as Map));
        }
        for (final row in (data['instalment_items'] as List? ?? [])) {
          await txn.insert('instalment_items', Map<String, dynamic>.from(row as Map));
        }
        for (final row in (data['wallet_history'] as List? ?? [])) {
          await txn.insert('wallet_history', Map<String, dynamic>.from(row as Map));
        }
        for (final row in (data['expenses'] as List? ?? [])) {
          await txn.insert('expenses', Map<String, dynamic>.from(row as Map));
        }
        for (final row in (data['settings'] as List? ?? [])) {
          await txn.insert('settings', Map<String, dynamic>.from(row as Map),
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });

      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(widget.lang == 'tk' ? 'Maglumatlar dikeldildi!' : 'Данные успешно восстановлены!'),
        backgroundColor: MC.green.withOpacity(0.8),
      ));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Ошибка: $e'),
        backgroundColor: MC.red,
      ));
    }
  }



  Future<void> _shareToGDrive() async {
    setState(() => _gdriveLoading = true);
    try {
      final data = await DatabaseHelper.instance.exportAllData();
      final jsonStr = jsonEncode(data);
      final dir = await getTemporaryDirectory();
      final now = DateTime.now();
      final fileName = 'maral_backup_${now.year}-${now.month.toString().padLeft(2,'0')}-${now.day.toString().padLeft(2,'0')}.json';
      final file = File('${dir.path}/$fileName');
      await file.writeAsString(jsonStr);
      await Share.shareXFiles([XFile(file.path)],
          text: widget.lang=='tk'
              ? 'Maral Collection ätiýaç nusgasy — $fileName'
              : 'Maral Collection бэкап — $fileName');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Ошибка: $e'), backgroundColor: MC.red));
    } finally {
      if (mounted) setState(() => _gdriveLoading = false);
    }
  }

  Future<void> _exportCSV() async {
    try {
      final db = DatabaseHelper.instance;
      final products = await db.getAllProducts();
      final sales = await db.getSales();
      final insts = await db.getInstalments();
      final expenses = await db.getExpenses();
      final hist = await db.getWalletHistory();

      StringBuffer csv = StringBuffer();
      csv.write('\uFEFF'); // BOM

      csv.writeln('ТОВАРЫ');
      csv.writeln('Название,Категория,Кол-во,XS,S,M,L,XL,XXL,3XL,4XL,5XL,Цена ¥,Себест.TMT,Цена TMT,Наценка%,Заметка');
      for (final p in products) {
        final nm = p['name']?.toString() ?? '';
        final ct = p['category']?.toString() ?? '';
        final nt = p['note']?.toString() ?? '';
        final ns = p['no_size'] == 1;
        final qt = ns ? (p['qty_simple'] as int? ?? 0) :
          ((p['qty_xs'] as int? ?? 0)+(p['qty_s'] as int? ?? 0)+(p['qty_m'] as int? ?? 0)+
           (p['qty_l'] as int? ?? 0)+(p['qty_xl'] as int? ?? 0)+(p['qty_xxl'] as int? ?? 0)+
           (p['qty_3xl'] as int? ?? 0)+(p['qty_4xl'] as int? ?? 0)+(p['qty_5xl'] as int? ?? 0));
        csv.writeln('"$nm","$ct",$qt,${p['qty_xs']??0},${p['qty_s']??0},${p['qty_m']??0},${p['qty_l']??0},${p['qty_xl']??0},${p['qty_xxl']??0},${p['qty_3xl']??0},${p['qty_4xl']??0},${p['qty_5xl']??0},${p['cny_price']??0},${(p['tmt_cost'] as num? ?? 0).toStringAsFixed(2)},${(p['sell_price'] as num? ?? 0).toStringAsFixed(2)},${p['markup_pct']??0},"$nt"');
      }

      csv.writeln('');
      csv.writeln('ПРОДАЖИ');
      csv.writeln('Дата,Итого,Скидка,Рассрочка');
      for (final s in sales) {
        csv.writeln('"${s['date']?.toString().substring(0,10)??''}",${(s['total']as num).toStringAsFixed(2)},${(s['discount']as num).toStringAsFixed(2)},${s['is_instalment']==1?(s['inst_client']??'Да'):'—'}');
      }

      csv.writeln('');
      csv.writeln('РАССРОЧКИ');
      csv.writeln('Клиент,Сумма,Взнос,Остаток,Срок,Статус');
      for (final i in insts) {
        csv.writeln('"${i['client_name']}",${(i['total']as num).toStringAsFixed(2)},${(i['down_payment']as num).toStringAsFixed(2)},${(i['remaining']as num).toStringAsFixed(2)},"${i['due_date']??''}",${i['paid']==1?'Выплачено':'Активна'}');
      }

      csv.writeln('');
      csv.writeln('РАСХОДЫ');
      csv.writeln('Дата,Категория,Описание,Сумма TMT');
      for (final e in expenses) {
        csv.writeln('"${e['date']?.toString().substring(0,10)??''}","${e['category']}","${e['description']??''}",${(e['amount']as num).toStringAsFixed(2)}');
      }

      csv.writeln('');
      csv.writeln('КОШЕЛЁК');
      csv.writeln('Баланс,${_balance.toStringAsFixed(2)},TMT');
      csv.writeln('Дата,Тип,Категория,Описание,Сумма');
      for (final h in hist) {
        csv.writeln('"${h['date']?.toString().substring(0,10)??''}","${h['type']=='income'?'Приход':'Расход'}","${h['category']??''}","${h['description']??''}",${(h['amount']as num).toStringAsFixed(2)}');
      }

      final dir = await getTemporaryDirectory();
      final date = DateTime.now().toString().substring(0,10);
      final file = File('${dir.path}/maral_$date.csv');
      await file.writeAsString(csv.toString(), encoding: utf8);
      await Share.shareXFiles([XFile(file.path)], text: 'Maral Collection — данные $date');
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ошибка: $e'), backgroundColor: MC.red));
    }
  }

  Future<void> _exportJSON() async {
    try {
      final data = await DatabaseHelper.instance.exportAllData();
      final json = jsonEncode(data);
      final dir = await getTemporaryDirectory();
      final date = DateTime.now().toString().substring(0,10);
      final file = File('${dir.path}/maral_backup_$date.json');
      await file.writeAsString(json);
      await Share.shareXFiles([XFile(file.path)], text: 'Maral Collection — полный бэкап $date');
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ошибка: $e'), backgroundColor: MC.red));
    }
  }
}
