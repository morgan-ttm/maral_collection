import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../main.dart';
import '../db/database_helper.dart';

class CrmScreen extends StatefulWidget {
  final String lang;
  const CrmScreen({super.key, required this.lang});
  @override State<CrmScreen> createState() => _CrmScreenState();
}

class _CrmScreenState extends State<CrmScreen> {
  List<Map<String, dynamic>> _clients = [];
  String _search = '';
  bool _loading = true;
  String _l(String ru, String tk) => widget.lang == 'tk' ? tk : ru;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final data = _search.isEmpty
        ? await DatabaseHelper.instance.getAllClients()
        : await DatabaseHelper.instance.searchClients(_search);
    setState(() { _clients = data; _loading = false; });
  }

  // ===== URL LAUNCHERS via Clipboard =====
  Future<void> _call(String? phone) async {
    if (phone == null || phone.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: phone));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('📞 Номер скопирован: $phone'),
      backgroundColor: MC.green.withOpacity(0.8),
      action: SnackBarAction(label: 'OK', textColor: Colors.white, onPressed: () {}),
    ));
  }

  Future<void> _whatsapp(String? phone) async {
    if (phone == null || phone.isEmpty) return;
    final cleaned = phone.replaceAll(RegExp(r'[^\d]'), '');
    final link = 'wa.me/$cleaned';
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('💬 WhatsApp ссылка скопирована: $link\nВставьте в браузер'),
      backgroundColor: const Color(0xFF25D366).withOpacity(0.9),
    ));
  }

  Future<void> _instagram(String? username) async {
    if (username == null || username.isEmpty) return;
    final clean = username.replaceAll('@', '').trim();
    final link = 'instagram.com/$clean';
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('📷 Instagram скопирован: @$clean'),
      backgroundColor: const Color(0xFFE1306C).withOpacity(0.9),
    ));
  }

  Future<void> _tiktok(String? username) async {
    if (username == null || username.isEmpty) return;
    final clean = username.replaceAll('@', '').trim();
    await Clipboard.setData(ClipboardData(text: 'tiktok.com/@$clean'));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('🎵 TikTok скопирован: @$clean'),
      backgroundColor: const Color(0xFF69C9D0).withOpacity(0.9),
    ));
  }

  Future<void> _imo(String? phone) async {
    if (phone == null || phone.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: phone));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('🔵 IMO: номер скопирован — откройте IMO'),
      backgroundColor: Color(0xFF0084FF),
    ));
  }

  // ===== ADD/EDIT CLIENT =====
  void _showAddEdit([Map<String, dynamic>? client]) {
    final nameCtrl = TextEditingController(text: client?['name'] ?? '');
    final phoneCtrl = TextEditingController(text: client?['phone'] ?? '');
    final igCtrl = TextEditingController(text: client?['instagram'] ?? '');
    final ttCtrl = TextEditingController(text: client?['tiktok'] ?? '');
    final imoCtrl = TextEditingController(text: client?['imo'] ?? '');
    final noteCtrl = TextEditingController(text: client?['note'] ?? '');
    bool saving = false;

    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: MC.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(left: 16, right: 16, top: 20, bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(client == null ? _l('Новый клиент', 'Täze müşderi') : _l('Редактировать', 'Üýtget'),
                style: const TextStyle(fontSize: 15, color: MC.goldLight, fontWeight: FontWeight.w500)),
            const SizedBox(height: 12),
            _field(nameCtrl, _l('Имя *', 'Ady *'), Icons.person_outline),
            const SizedBox(height: 8),
            _field(phoneCtrl, _l('Телефон', 'Telefon'), Icons.phone_outlined, hint: '+99361...', type: TextInputType.phone),
            const SizedBox(height: 8),
            _field(igCtrl, 'Instagram', Icons.camera_alt_outlined, hint: '@username'),
            const SizedBox(height: 8),
            _field(ttCtrl, 'TikTok', Icons.music_note_outlined, hint: '@username'),
            const SizedBox(height: 8),
            _field(imoCtrl, 'IMO', Icons.chat_bubble_outline, hint: '+99361...', type: TextInputType.phone),
            const SizedBox(height: 8),
            _field(noteCtrl, _l('Заметка', 'Bellik'), Icons.note_outlined),
            const SizedBox(height: 14),
            SizedBox(width: double.infinity, child: ElevatedButton(
              onPressed: saving ? null : () async {
                if (nameCtrl.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(_l('Введите имя клиента', 'Müşderiniň adyny giriziň')),
                    backgroundColor: MC.red));
                  return;
                }
                setModalState(() => saving = true);
                final data = {
                  'name': nameCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'instagram': igCtrl.text.trim(),
                  'tiktok': ttCtrl.text.trim(),
                  'imo': imoCtrl.text.trim(),
                  'note': noteCtrl.text.trim(),
                  'created_at': DateTime.now().toIso8601String(),
                };
                if (client == null) {
                  await DatabaseHelper.instance.insertClient(data);
                } else {
                  await DatabaseHelper.instance.updateClient(client['id'] as int, data);
                }
                setModalState(() => saving = false);
                if (mounted) { Navigator.pop(ctx); _load(); }
              },
              child: saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(_l('Сохранить', 'Sakla')),
            )),
          ])),
        ),
      ),
    );
  }

  Widget _field(TextEditingController ctrl, String label, IconData icon, {String? hint, TextInputType? type}) =>
    TextField(controller: ctrl, keyboardType: type, style: const TextStyle(color: MC.goldPale),
      decoration: InputDecoration(labelText: label, hintText: hint,
          prefixIcon: Icon(icon, size: 18, color: MC.muted)));

  // ===== CLIENT DETAIL =====
  void _showClientDetail(Map<String, dynamic> client) async {
    final stats = await DatabaseHelper.instance.getClientStats(client['id'] as int);
    final sales = await DatabaseHelper.instance.getClientSales(client['id'] as int);
    if (!mounted) return;
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: MC.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.75, maxChildSize: 0.95, minChildSize: 0.5, expand: false,
        builder: (ctx, scroll) => SingleChildScrollView(
          controller: scroll, padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 48, height: 48,
                decoration: BoxDecoration(color: MC.gold.withOpacity(0.2), borderRadius: BorderRadius.circular(24)),
                child: Center(child: Text((client['name'] as String)[0].toUpperCase(),
                    style: const TextStyle(fontSize: 22, color: MC.gold, fontWeight: FontWeight.w600)))),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(client['name'], style: const TextStyle(fontSize: 16, color: MC.text, fontWeight: FontWeight.w500)),
                if ((client['phone'] as String?)?.isNotEmpty == true)
                  Text(client['phone'], style: const TextStyle(fontSize: 12, color: MC.muted)),
              ])),
              IconButton(icon: const Icon(Icons.edit, color: MC.gold),
                  onPressed: () { Navigator.pop(ctx); _showAddEdit(client); }),
            ]),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if ((client['phone'] as String?)?.isNotEmpty == true) ...[
                _chip('📞 Позвонить', MC.green, () { Navigator.pop(ctx); _call(client['phone']); }),
                _chip('💬 WhatsApp', const Color(0xFF25D366), () { Navigator.pop(ctx); _whatsapp(client['phone']); }),
              ],
              if ((client['imo'] as String?)?.isNotEmpty == true)
                _chip('🔵 IMO', const Color(0xFF0084FF), () { Navigator.pop(ctx); _imo(client['imo']); }),
              if ((client['instagram'] as String?)?.isNotEmpty == true)
                _chip('📷 Instagram', const Color(0xFFE1306C), () { Navigator.pop(ctx); _instagram(client['instagram']); }),
              if ((client['tiktok'] as String?)?.isNotEmpty == true)
                _chip('🎵 TikTok', const Color(0xFF69C9D0), () { Navigator.pop(ctx); _tiktok(client['tiktok']); }),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _stat(_l('Покупок','Satyn alyş'), '${stats['orders'] ?? 0}')),
              const SizedBox(width: 8),
              Expanded(child: _stat('LTV', '${(stats['ltv'] as num?)?.toStringAsFixed(0) ?? '0'} TMT')),
            ]),
            if ((client['note'] as String?)?.isNotEmpty == true) ...[
              const SizedBox(height: 10),
              Text(client['note'], style: const TextStyle(fontSize: 12, color: MC.muted)),
            ],
            const SizedBox(height: 16),
            Text(_l('ИСТОРИЯ','TARYH'), style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
            const SizedBox(height: 8),
            if (sales.isEmpty) Text(_l('Покупок нет','Satyn alyş yok'), style: const TextStyle(color: MC.muted, fontSize: 12))
            else ...sales.map((s) => Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: MC.surface2, borderRadius: BorderRadius.circular(9)),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(s['date']?.toString().substring(0, 10) ?? '', style: const TextStyle(fontSize: 11, color: MC.muted)),
                Text('${(s['total'] as num).toStringAsFixed(2)} TMT', style: const TextStyle(fontSize: 13, color: MC.gold, fontWeight: FontWeight.w500)),
              ]),
            )),
          ]),
        ),
      ),
    );
  }

  Widget _chip(String label, Color color, VoidCallback onTap) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(20), border: Border.all(color: color.withOpacity(0.5))),
      child: Text(label, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w500)),
    ),
  );

  Widget _stat(String label, String value) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: MC.gold.withOpacity(0.08), borderRadius: BorderRadius.circular(10), border: Border.all(color: MC.border)),
    child: Column(children: [
      Text(label, style: const TextStyle(fontSize: 10, color: MC.muted)),
      const SizedBox(height: 4),
      Text(value, style: const TextStyle(fontSize: 16, color: MC.goldLight, fontWeight: FontWeight.w600)),
    ]),
  );

  void _confirmDelete(int id) {
    showDialog(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: MC.surface,
      title: Text(_l('Удалить?','Poz?'), style: const TextStyle(color: MC.red)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_l('Нет','Ýok'))),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: MC.red),
          onPressed: () async { await DatabaseHelper.instance.deleteClient(id); Navigator.pop(ctx); _load(); },
          child: Text(_l('Удалить','Poz')),
        ),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MC.bg,
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddEdit(),
        backgroundColor: MC.gold,
        child: const Icon(Icons.person_add, color: Colors.white),
      ),
      body: Column(children: [
        Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(color: MC.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: MC.border)),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            Column(children: [
              Text('${_clients.length}', style: const TextStyle(fontSize: 24, color: MC.goldLight, fontWeight: FontWeight.w600)),
              Text(_l('Клиентов','Müşderi'), style: const TextStyle(fontSize: 10, color: MC.muted)),
            ]),
            Container(width: 1, height: 30, color: MC.border),
            Column(children: [
              const Text('👥', style: TextStyle(fontSize: 22)),
              Text(_l('База клиентов','Müşderi bazasy'), style: const TextStyle(fontSize: 10, color: MC.muted)),
            ]),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            onChanged: (v) { _search = v; _load(); },
            style: const TextStyle(color: MC.goldPale),
            decoration: InputDecoration(
              hintText: _l('Поиск...','Gözle...'),
              prefixIcon: const Icon(Icons.search, color: MC.muted),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator(color: MC.gold))
          : _clients.isEmpty
            ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Text('👥', style: TextStyle(fontSize: 48)),
                const SizedBox(height: 12),
                Text(_l('Нажмите + чтобы добавить клиента','+ basyň'), style: const TextStyle(color: MC.muted), textAlign: TextAlign.center),
              ]))
            : ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: _clients.length,
                itemBuilder: (ctx, i) {
                  final c = _clients[i];
                  final phone = c['phone'] as String? ?? '';
                  return Card(
                    color: MC.surface, margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: MC.border, width: 0.8)),
                    child: ListTile(
                      onTap: () => _showClientDetail(c),
                      leading: Container(width: 42, height: 42,
                        decoration: BoxDecoration(color: MC.gold.withOpacity(0.15), borderRadius: BorderRadius.circular(21)),
                        child: Center(child: Text(
                          (c['name'] as String).isNotEmpty ? (c['name'] as String)[0].toUpperCase() : '?',
                          style: const TextStyle(fontSize: 18, color: MC.gold, fontWeight: FontWeight.w600))),
                      ),
                      title: Text(c['name'], style: const TextStyle(fontSize: 14, color: MC.text, fontWeight: FontWeight.w500)),
                      subtitle: phone.isNotEmpty ? Text(phone, style: const TextStyle(fontSize: 11, color: MC.muted)) : null,
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (phone.isNotEmpty) ...[
                          GestureDetector(
                            onTap: () => _call(phone),
                            child: Container(
                              width: 36, height: 36, margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(color: MC.green.withOpacity(0.15), shape: BoxShape.circle, border: Border.all(color: MC.green.withOpacity(0.4))),
                              child: const Icon(Icons.phone, size: 16, color: MC.green),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => _whatsapp(phone),
                            child: Container(
                              width: 36, height: 36,
                              decoration: BoxDecoration(color: const Color(0xFF25D366).withOpacity(0.15), shape: BoxShape.circle, border: Border.all(color: const Color(0xFF25D366).withOpacity(0.4))),
                              child: const Icon(Icons.chat, size: 16, color: Color(0xFF25D366)),
                            ),
                          ),
                        ],
                        IconButton(icon: const Icon(Icons.delete_outline, size: 18, color: MC.red), onPressed: () => _confirmDelete(c['id'] as int)),
                      ]),
                    ),
                  );
                },
              )),
      ]),
    );
  }
}
