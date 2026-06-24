import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;
  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('maral.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);
    return await openDatabase(path, version: 5, onCreate: _createDB, onUpgrade: _upgradeDB);
  }

  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Add new columns to existing products table
      try { await db.execute('ALTER TABLE products ADD COLUMN status TEXT DEFAULT "in_stock"'); } catch(e) {}
      try { await db.execute('ALTER TABLE products ADD COLUMN photo2 TEXT'); } catch(e) {}
      try { await db.execute('ALTER TABLE products ADD COLUMN photo3 TEXT'); } catch(e) {}
      try { await db.execute('ALTER TABLE products ADD COLUMN cargo_cost REAL DEFAULT 0'); } catch(e) {}
      try { await db.execute('ALTER TABLE products ADD COLUMN weight REAL DEFAULT 0'); } catch(e) {}
      try { await db.execute('ALTER TABLE products ADD COLUMN color TEXT DEFAULT ""'); } catch(e) {}
      try { await db.execute('ALTER TABLE products ADD COLUMN cargo_date TEXT'); } catch(e) {}
      try { await db.execute('ALTER TABLE products ADD COLUMN arrival_date TEXT'); } catch(e) {}
      // Create new tables
      await db.execute('''CREATE TABLE IF NOT EXISTS product_colors (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER,
        color TEXT,
        qty_xs INTEGER DEFAULT 0, qty_s INTEGER DEFAULT 0, qty_m INTEGER DEFAULT 0,
        qty_l INTEGER DEFAULT 0, qty_xl INTEGER DEFAULT 0, qty_xxl INTEGER DEFAULT 0,
        qty_3xl INTEGER DEFAULT 0, qty_4xl INTEGER DEFAULT 0, qty_5xl INTEGER DEFAULT 0,
        qty_simple INTEGER DEFAULT 0,
        FOREIGN KEY (product_id) REFERENCES products(id)
      )''');
      try { await db.execute('ALTER TABLE clients ADD COLUMN tiktok TEXT'); } catch(e) {}
      try { await db.execute('ALTER TABLE clients ADD COLUMN imo TEXT'); } catch(e) {}
    }
    if (oldVersion < 5) {
      // Force-create tables that may be missing
      try { await db.execute('''CREATE TABLE IF NOT EXISTS returns (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id INTEGER, product_id INTEGER,
        product_name TEXT, size TEXT, color TEXT,
        qty INTEGER DEFAULT 1, price REAL, reason TEXT,
        returned_to_stock INTEGER DEFAULT 1, created_at TEXT
      )'''); } catch(e) {}
      try { await db.execute('''CREATE TABLE IF NOT EXISTS notifications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT, title TEXT, body TEXT,
        is_read INTEGER DEFAULT 0, ref_id INTEGER, created_at TEXT
      )'''); } catch(e) {}
    }
    if (oldVersion < 4) {
      // Add columns that might be missing on older installs
      try { await db.execute('ALTER TABLE products ADD COLUMN cargo_date TEXT'); } catch(e) {}
      try { await db.execute('ALTER TABLE products ADD COLUMN arrival_date TEXT'); } catch(e) {}
      try { await db.execute('ALTER TABLE products ADD COLUMN photo2 TEXT'); } catch(e) {}
      try { await db.execute('ALTER TABLE products ADD COLUMN photo3 TEXT'); } catch(e) {}
      try { await db.execute('ALTER TABLE products ADD COLUMN min_stock INTEGER DEFAULT 2'); } catch(e) {}
      try { await db.execute('ALTER TABLE products ADD COLUMN qty_ordered INTEGER DEFAULT 0'); } catch(e) {}
      try { await db.execute('ALTER TABLE products ADD COLUMN tiktok TEXT'); } catch(e) {}
      try { await db.execute('ALTER TABLE products ADD COLUMN imo TEXT'); } catch(e) {}
      try { await db.execute('''CREATE TABLE IF NOT EXISTS returns (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id INTEGER, product_id INTEGER,
        product_name TEXT, size TEXT, color TEXT,
        qty INTEGER DEFAULT 1, price REAL, reason TEXT,
        returned_to_stock INTEGER DEFAULT 1,
        created_at TEXT
      )'''); } catch(e) {}
      try { await db.execute('''CREATE TABLE IF NOT EXISTS notifications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT, title TEXT, body TEXT,
        is_read INTEGER DEFAULT 0, ref_id INTEGER,
        created_at TEXT
      )'''); } catch(e) {}
      try { await db.execute('''CREATE TABLE IF NOT EXISTS cargo_orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT, status TEXT DEFAULT 'draft',
        note TEXT, total_cny REAL DEFAULT 0,
        created_at TEXT
      )'''); } catch(e) {}
      try { await db.execute('''CREATE TABLE IF NOT EXISTS cargo_order_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_id INTEGER, product_name TEXT,
        color TEXT, size TEXT, qty INTEGER DEFAULT 1,
        price_cny REAL DEFAULT 0, weight REAL DEFAULT 0,
        note TEXT
      )'''); } catch(e) {}
      try { await db.execute('''CREATE TABLE IF NOT EXISTS product_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER, action TEXT,
        old_value TEXT, new_value TEXT,
        created_at TEXT
      )'''); } catch(e) {}
      // Add qty_received column to product_colors for partial cargo
      try { await db.execute('ALTER TABLE products ADD COLUMN qty_ordered INTEGER DEFAULT 0'); } catch(e) {}
      try { await db.execute('ALTER TABLE instalments ADD COLUMN payment_day INTEGER DEFAULT 1'); } catch(e) {}
    }
    if (oldVersion < 3) {
      try { await db.execute('ALTER TABLE products ADD COLUMN cargo_date TEXT'); } catch(e) {}
      try { await db.execute('ALTER TABLE products ADD COLUMN arrival_date TEXT'); } catch(e) {}
      try { await db.execute('ALTER TABLE clients ADD COLUMN tiktok TEXT'); } catch(e) {}
      try { await db.execute('ALTER TABLE clients ADD COLUMN imo TEXT'); } catch(e) {}
      await db.execute('''CREATE TABLE IF NOT EXISTS clients (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        instagram TEXT,
        note TEXT,
        created_at TEXT,
        cargo_date TEXT,
        arrival_date TEXT
      )''');
      await db.execute('''CREATE TABLE IF NOT EXISTS client_sales (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_id INTEGER,
        sale_id INTEGER,
        FOREIGN KEY (client_id) REFERENCES clients(id),
        FOREIGN KEY (sale_id) REFERENCES sales(id)
      )''');
    }
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        category TEXT,
        note TEXT,
        photo TEXT, photo2 TEXT, photo3 TEXT,
        cny_price REAL, usd_price REAL, tmt_cost REAL,
        sell_price REAL, markup_pct REAL, markup_tmt REAL,
        cargo_cost REAL DEFAULT 0, weight REAL DEFAULT 0,
        min_stock INTEGER DEFAULT 2,
        no_size INTEGER DEFAULT 0,
        status TEXT DEFAULT 'in_stock',
        color TEXT DEFAULT '',
        qty_xs INTEGER DEFAULT 0, qty_s INTEGER DEFAULT 0,
        qty_m INTEGER DEFAULT 0, qty_l INTEGER DEFAULT 0,
        qty_xl INTEGER DEFAULT 0, qty_xxl INTEGER DEFAULT 0,
        qty_3xl INTEGER DEFAULT 0, qty_4xl INTEGER DEFAULT 0,
        qty_5xl INTEGER DEFAULT 0, qty_simple INTEGER DEFAULT 0,
        created_at TEXT
      )''');

    await db.execute('''CREATE TABLE product_colors (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER,
        color TEXT,
        qty_xs INTEGER DEFAULT 0, qty_s INTEGER DEFAULT 0,
        qty_m INTEGER DEFAULT 0, qty_l INTEGER DEFAULT 0,
        qty_xl INTEGER DEFAULT 0, qty_xxl INTEGER DEFAULT 0,
        qty_3xl INTEGER DEFAULT 0, qty_4xl INTEGER DEFAULT 0,
        qty_5xl INTEGER DEFAULT 0, qty_simple INTEGER DEFAULT 0,
        FOREIGN KEY (product_id) REFERENCES products(id)
      )''');

    await db.execute('''CREATE TABLE clients (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        instagram TEXT,
        tiktok TEXT,
        imo TEXT,
        note TEXT,
        created_at TEXT
      )''');

    await db.execute('''CREATE TABLE client_sales (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_id INTEGER,
        sale_id INTEGER
      )''');

    await db.execute('''CREATE TABLE sales (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT, total REAL, subtotal REAL,
        discount REAL, discount_type TEXT, cost REAL,
        is_instalment INTEGER DEFAULT 0,
        inst_client TEXT, client_id INTEGER,
        created_at TEXT
      )''');

    await db.execute('''CREATE TABLE sale_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id INTEGER, product_id INTEGER,
        product_name TEXT, size TEXT, color TEXT,
        price REAL, cost REAL, qty INTEGER,
        FOREIGN KEY (sale_id) REFERENCES sales(id)
      )''');

    await db.execute('''CREATE TABLE instalments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_name TEXT, client_phone TEXT, note TEXT,
        total REAL, down_payment REAL, remaining REAL,
        due_date TEXT, paid INTEGER DEFAULT 0,
        sale_id INTEGER, created_at TEXT
      )''');

    await db.execute('''CREATE TABLE instalment_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        instalment_id INTEGER, product_name TEXT,
        size TEXT, qty INTEGER, price REAL
      )''');

    await db.execute('''CREATE TABLE wallet_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT, category TEXT, description TEXT,
        amount REAL, date TEXT, created_at TEXT
      )''');

    await db.execute('''CREATE TABLE expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category TEXT, description TEXT,
        amount REAL, date TEXT, created_at TEXT
      )''');

    await db.execute('''CREATE TABLE settings (
        key TEXT PRIMARY KEY, value TEXT
      )''');

    await db.insert('settings', {'key': 'rate_cny', 'value': '6.7'});
    await db.insert('settings', {'key': 'rate_tmt', 'value': '19.7'});
    await db.insert('settings', {'key': 'wallet_balance', 'value': '0'});
    await db.insert('settings', {'key': 'lang', 'value': 'ru'});
    await db.insert('settings', {'key': 'cargo_rate', 'value': '0'});
  }

  // ==================== SETTINGS ====================
  Future<String?> getSetting(String key) async {
    final db = await database;
    final res = await db.query('settings', where: 'key = ?', whereArgs: [key]);
    return res.isNotEmpty ? res.first['value'] as String : null;
  }
  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert('settings', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);
  }
  Future<double> getRate(String key) async {
    final val = await getSetting(key);
    return double.tryParse(val ?? '') ?? (key == 'rate_cny' ? 6.7 : 19.7);
  }
  Future<double> getWalletBalance() async {
    final val = await getSetting('wallet_balance');
    return double.tryParse(val ?? '') ?? 0.0;
  }
  Future<void> updateWalletBalance(double newBalance) async {
    await setSetting('wallet_balance', newBalance.toString());
  }

  // ==================== PRODUCTS ====================
  Future<int> insertProduct(Map<String, dynamic> product) async {
    final db = await database;
    return await db.insert('products', product);
  }
  Future<List<Map<String, dynamic>>> getAllProducts() async {
    final db = await database;
    return await db.query('products', orderBy: 'created_at DESC');
  }
  Future<List<Map<String, dynamic>>> searchProducts(String query) async {
    final db = await database;
    return await db.query('products', where: 'name LIKE ?', whereArgs: ['%$query%']);
  }
  Future<int> updateProduct(int id, Map<String, dynamic> data) async {
    final db = await database;
    return await db.update('products', data, where: 'id = ?', whereArgs: [id]);
  }
  Future<int> deleteProduct(int id) async {
    final db = await database;
    await db.delete('product_colors', where: 'product_id = ?', whereArgs: [id]);
    return await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }
  Future<void> updateProductColorStock(int productId, String color, String size, int delta) async {
    final db = await database;
    final colMap = {
      'XS': 'qty_xs', 'S': 'qty_s', 'M': 'qty_m', 'L': 'qty_l',
      'XL': 'qty_xl', 'XXL': 'qty_xxl', '3XL': 'qty_3xl',
      '4XL': 'qty_4xl', '5XL': 'qty_5xl', '—': 'qty_simple',
    };
    final col = colMap[size] ?? 'qty_simple';
    await db.rawUpdate(
      'UPDATE product_colors SET $col = MAX(0, $col + ?) WHERE product_id = ? AND color = ?',
      [delta, productId, color],
    );
  }

  Future<void> updateProductStock(int productId, String size, int delta) async {
    final db = await database;
    final colMap = {
      'XS': 'qty_xs', 'S': 'qty_s', 'M': 'qty_m', 'L': 'qty_l',
      'XL': 'qty_xl', 'XXL': 'qty_xxl', '3XL': 'qty_3xl',
      '4XL': 'qty_4xl', '5XL': 'qty_5xl', '—': 'qty_simple',
    };
    final colName = colMap[size] ?? 'qty_simple';
    await db.rawUpdate(
      'UPDATE products SET $colName = MAX(0, $colName + ?) WHERE id = ?',
      [delta, productId],
    );
    // Also keep qty_simple in sync as total
    if (colName != 'qty_simple') {
      await db.rawUpdate(
        'UPDATE products SET qty_simple = MAX(0, qty_simple + ?) WHERE id = ?',
        [delta, productId],
      );
    }
  }

  // ==================== PRODUCT COLORS ====================
  Future<void> setProductColors(int productId, List<Map<String, dynamic>> colors) async {
    final db = await database;
    await db.delete('product_colors', where: 'product_id = ?', whereArgs: [productId]);
    for (final c in colors) {
      await db.insert('product_colors', {...c, 'product_id': productId});
    }
  }
  Future<List<Map<String, dynamic>>> getProductColors(int productId) async {
    final db = await database;
    return await db.query('product_colors', where: 'product_id = ?', whereArgs: [productId]);
  }
  Future<void> updateColorStock(int productId, String color, String size, int delta) async {
    final db = await database;
    final colMap = {
      'XS': 'qty_xs', 'S': 'qty_s', 'M': 'qty_m', 'L': 'qty_l',
      'XL': 'qty_xl', 'XXL': 'qty_xxl', '3XL': 'qty_3xl',
      '4XL': 'qty_4xl', '5XL': 'qty_5xl', '—': 'qty_simple',
    };
    final colName = colMap[size] ?? 'qty_simple';
    await db.rawUpdate(
      'UPDATE product_colors SET $colName = MAX(0, $colName + ?) WHERE product_id = ? AND color = ?',
      [delta, productId, color],
    );
  }

  // ==================== CLIENTS ====================
  Future<int> insertClient(Map<String, dynamic> client) async {
    final db = await database;
    return await db.insert('clients', client);
  }
  Future<List<Map<String, dynamic>>> getAllClients() async {
    final db = await database;
    return await db.query('clients', orderBy: 'name ASC');
  }
  Future<List<Map<String, dynamic>>> searchClients(String query) async {
    final db = await database;
    return await db.query('clients',
        where: 'name LIKE ? OR phone LIKE ? OR instagram LIKE ?',
        whereArgs: ['%$query%', '%$query%', '%$query%']);
  }
  Future<int> updateClient(int id, Map<String, dynamic> data) async {
    final db = await database;
    return await db.update('clients', data, where: 'id = ?', whereArgs: [id]);
  }
  Future<int> deleteClient(int id) async {
    final db = await database;
    return await db.delete('clients', where: 'id = ?', whereArgs: [id]);
  }
  Future<Map<String, dynamic>> getClientStats(int clientId) async {
    final db = await database;
    final res = await db.rawQuery('''
      SELECT COUNT(*) as orders, SUM(s.total) as ltv
      FROM client_sales cs JOIN sales s ON cs.sale_id = s.id
      WHERE cs.client_id = ?
    ''', [clientId]);
    return res.first;
  }
  Future<List<Map<String, dynamic>>> getClientSales(int clientId) async {
    final db = await database;
    return await db.rawQuery('''
      SELECT s.* FROM client_sales cs
      JOIN sales s ON cs.sale_id = s.id
      WHERE cs.client_id = ?
      ORDER BY s.created_at DESC
    ''', [clientId]);
  }
  Future<void> linkClientToSale(int clientId, int saleId) async {
    final db = await database;
    await db.insert('client_sales', {'client_id': clientId, 'sale_id': saleId});
  }

  // ==================== SALES ====================
  Future<int> insertSale(Map<String, dynamic> sale, List<Map<String, dynamic>> items) async {
    final db = await database;
    final saleId = await db.insert('sales', sale);
    for (final item in items) {
      await db.insert('sale_items', {...item, 'sale_id': saleId});
    }
    return saleId;
  }
  Future<List<Map<String, dynamic>>> getSales({String? period}) async {
    final db = await database;
    String? where;
    if (period == 'today') {
      final today = DateTime.now().toString().substring(0, 10);
      where = "date LIKE '$today%'";
    } else if (period == 'week') {
      final week = DateTime.now().subtract(const Duration(days: 7)).toString().substring(0, 10);
      where = "date >= '$week'";
    } else if (period == 'month') {
      final month = DateTime.now().subtract(const Duration(days: 30)).toString().substring(0, 10);
      where = "date >= '$month'";
    }
    return await db.query('sales', where: where, orderBy: 'created_at DESC');
  }
  Future<List<Map<String, dynamic>>> getSaleItems(int saleId) async {
    final db = await database;
    return await db.query('sale_items', where: 'sale_id = ?', whereArgs: [saleId]);
  }

  // ==================== INSTALMENTS ====================
  Future<int> insertInstalment(Map<String, dynamic> inst, List<Map<String, dynamic>> items) async {
    final db = await database;
    final id = await db.insert('instalments', inst);
    for (final item in items) {
      await db.insert('instalment_items', {...item, 'instalment_id': id});
    }
    return id;
  }
  Future<List<Map<String, dynamic>>> getInstalments({bool? activeOnly}) async {
    final db = await database;
    return await db.query('instalments',
        where: activeOnly == true ? 'paid = 0' : null,
        orderBy: 'created_at DESC');
  }
  Future<void> payInstalment(int id, double amount, double currentBalance) async {
    final db = await database;
    final inst = (await db.query('instalments', where: 'id = ?', whereArgs: [id])).first;
    final remaining = (inst['remaining'] as num).toDouble() - amount;
    await db.update('instalments', {
      'remaining': remaining < 0 ? 0 : remaining,
      'paid': remaining <= 0 ? 1 : 0,
    }, where: 'id = ?', whereArgs: [id]);
    await updateWalletBalance(currentBalance + amount);
    await insertWalletHistory({
      'type': 'income', 'category': 'Рассрочка',
      'description': 'Оплата рассрочки: ${inst['client_name']}',
      'amount': amount, 'date': DateTime.now().toIso8601String(),
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  // ==================== WALLET ====================
  Future<void> insertWalletHistory(Map<String, dynamic> entry) async {
    final db = await database;
    await db.insert('wallet_history', entry);
  }
  Future<List<Map<String, dynamic>>> getWalletHistory({String? type}) async {
    final db = await database;
    return await db.query('wallet_history',
        where: type != null ? 'type = ?' : null,
        whereArgs: type != null ? [type] : null,
        orderBy: 'created_at DESC', limit: 50);
  }

  // ==================== EXPENSES ====================
  Future<int> insertExpense(Map<String, dynamic> expense) async {
    final db = await database;
    return await db.insert('expenses', expense);
  }
  Future<List<Map<String, dynamic>>> getExpenses() async {
    final db = await database;
    return await db.query('expenses', orderBy: 'created_at DESC');
  }

  // ==================== REPORTS ====================
  Future<Map<String, dynamic>> getReportStats(String period) async {
    final db = await database;
    String dateFilter = '';
    if (period == 'today') {
      final today = DateTime.now().toString().substring(0, 10);
      dateFilter = "AND date LIKE '$today%'";
    } else if (period == 'week') {
      final week = DateTime.now().subtract(const Duration(days: 7)).toString().substring(0, 10);
      dateFilter = "AND date >= '$week'";
    } else if (period == 'month') {
      final month = DateTime.now().subtract(const Duration(days: 30)).toString().substring(0, 10);
      dateFilter = "AND date >= '$month'";
    }
    final revenue = await db.rawQuery(
        'SELECT SUM(total) as total, SUM(cost) as cost, COUNT(*) as count FROM sales WHERE 1=1 $dateFilter');
    final expenses = await db.rawQuery('SELECT SUM(amount) as total FROM expenses WHERE 1=1 $dateFilter');
    // Returns reduce revenue (use created_at for returns)
    String retFilter = dateFilter.replaceAll('date ', 'created_at ').replaceAll("date LIKE", "created_at LIKE");
    double retTotal = 0;
    try {
      final returns = await db.rawQuery('SELECT SUM(price * qty) as total FROM returns WHERE 1=1 $retFilter');
      retTotal = (returns.first['total'] as num?)?.toDouble() ?? 0;
    } catch (e) { retTotal = 0; }
    final todayRevenue = await db.rawQuery(
        "SELECT SUM(total) as total FROM sales WHERE date LIKE '${DateTime.now().toString().substring(0, 10)}%'");
    final rev = (revenue.first['total'] as num?)?.toDouble() ?? 0;
    final cost = (revenue.first['cost'] as num?)?.toDouble() ?? 0;
    final exp = (expenses.first['total'] as num?)?.toDouble() ?? 0;
    final todayRev = (todayRevenue.first['total'] as num?)?.toDouble() ?? 0;
    final netRevenue = rev - retTotal;  // revenue minus refunds
    final grossProfit = netRevenue - cost;
    final netProfit = grossProfit - exp;
    final roi = cost > 0 ? (grossProfit / cost * 100) : 0.0;
    return {
      'revenue': rev, 'cost': cost, 'expenses': exp,
      'returns': retTotal,
      'gross_profit': grossProfit,
      'net_profit': netProfit,
      'roi': roi,
      'today_revenue': todayRev,
      'sales_count': revenue.first['count'],
    };
  }

  // ==================== ABC ANALYSIS ====================
  Future<List<Map<String, dynamic>>> getAbcAnalysis() async {
    final db = await database;
    return await db.rawQuery('''
      SELECT si.product_name, 
             SUM(si.qty) as total_qty,
             SUM(si.price * si.qty) as total_revenue,
             MAX(s.date) as last_sale
      FROM sale_items si
      JOIN sales s ON si.sale_id = s.id
      GROUP BY si.product_name
      ORDER BY total_revenue DESC
    ''');
  }

  // ==================== BACKUP ====================
Future<Map<String, dynamic>> exportAllData() async {
    final db = await database;
    return {
      'products': await db.query('products'),
      'product_colors': await db.query('product_colors'),
      'clients': await db.query('clients'),
      'client_sales': await db.query('client_sales'),
      'sales': await db.query('sales'),
      'sale_items': await db.query('sale_items'),
      'instalments': await db.query('instalments'),
      'instalment_items': await db.query('instalment_items'),
      'wallet_history': await db.query('wallet_history'),
      'expenses': await db.query('expenses'),
      'settings': await db.query('settings'),
      // Добавляем новые таблицы, которые мы забыли раньше:
      'returns': await db.query('returns'),
      'notifications': await db.query('notifications'),
      'cargo_orders': await db.query('cargo_orders'),
      'cargo_order_items': await db.query('cargo_order_items'),
      'product_history': await db.query('product_history'),
      'exported_at': DateTime.now().toIso8601String(),
      'version': 5, // Поднимаем версию структуры до актуальной
    };
  }

  // ===== RETURNS =====
  Future<int> insertReturn(Map<String, dynamic> r) async {
    final d = await database;
    final id = await d.insert('returns', {...r, 'created_at': DateTime.now().toIso8601String()});
    if ((r['returned_to_stock'] as int? ?? 1) == 1 && r['product_id'] != null) {
      await updateProductStock(r['product_id'] as int, r['size'] as String? ?? '—', r['qty'] as int? ?? 1);
      if ((r['color'] as String? ?? '').isNotEmpty) {
        await updateProductColorStock(r['product_id'] as int, r['color'] as String, r['size'] as String? ?? '—', r['qty'] as int? ?? 1);
      }
    }
    // Deduct refund from wallet (read current, subtract)
    final curBal = await getWalletBalance();
    final refund = (r['price'] as num).toDouble() * (r['qty'] as int? ?? 1);
    await updateWalletBalance(curBal - refund);
    await insertWalletHistory({
      'type': 'expense', 'category': 'Возврат',
      'description': 'Возврат: ${r['product_name'] ?? ''}',
      'amount': refund,
      'date': DateTime.now().toIso8601String(),
      'created_at': DateTime.now().toIso8601String(),
    });
    return id;
  }
  Future<List<Map<String, dynamic>>> getReturns({String? period}) async {
    final d = await database;
    String where = '1=1';
    if (period == 'today') where = "date(created_at) = date('now')";
    else if (period == 'week') where = "created_at >= date('now','-7 days')";
    else if (period == 'month') where = "created_at >= date('now','-30 days')";
    return d.query('returns', where: where, orderBy: 'created_at DESC');
  }

  // ===== NOTIFICATIONS =====
  Future<void> addNotification(String type, String title, String body, {int? refId}) async {
    final d = await database;
    await d.insert('notifications', {
      'type': type, 'title': title, 'body': body,
      'is_read': 0, 'ref_id': refId,
      'created_at': DateTime.now().toIso8601String(),
    });
  }
  Future<List<Map<String, dynamic>>> getNotifications({bool unreadOnly = false}) async {
    final d = await database;
    return d.query('notifications',
      where: unreadOnly ? 'is_read = 0' : null,
      orderBy: 'created_at DESC', limit: 50);
  }
  Future<int> getUnreadCount() async {
    final d = await database;
    final r = await d.rawQuery('SELECT COUNT(*) as c FROM notifications WHERE is_read=0');
    return (r.first['c'] as int? ?? 0);
  }
  Future<void> markAllRead() async {
    final d = await database;
    await d.update('notifications', {'is_read': 1});
  }

  // ===== CARGO ORDERS =====
  Future<int> insertCargoOrder(String name, String note) async {
    final d = await database;
    return d.insert('cargo_orders', {
      'name': name, 'note': note, 'status': 'draft',
      'total_cny': 0, 'created_at': DateTime.now().toIso8601String(),
    });
  }
  Future<List<Map<String, dynamic>>> getCargoOrders() async {
    final d = await database;
    return d.query('cargo_orders', orderBy: 'created_at DESC');
  }
  Future<List<Map<String, dynamic>>> getCargoOrderItems(int orderId) async {
    final d = await database;
    return d.query('cargo_order_items', where: 'order_id = ?', whereArgs: [orderId]);
  }
  Future<void> addCargoItem(int orderId, Map<String, dynamic> item) async {
    final d = await database;
    await d.insert('cargo_order_items', {...item, 'order_id': orderId});
    // Recalc total
    final items = await getCargoOrderItems(orderId);
    final total = items.fold(0.0, (s, i) => s + ((i['price_cny'] as num?)?.toDouble() ?? 0) * ((i['qty'] as int?) ?? 1));
    await d.update('cargo_orders', {'total_cny': total}, where: 'id = ?', whereArgs: [orderId]);
  }
  Future<void> deleteCargoItem(int itemId, int orderId) async {
    final d = await database;
    await d.delete('cargo_order_items', where: 'id = ?', whereArgs: [itemId]);
    final items = await getCargoOrderItems(orderId);
    final total = items.fold(0.0, (s, i) => s + ((i['price_cny'] as num?)?.toDouble() ?? 0) * ((i['qty'] as int?) ?? 1));
    await d.update('cargo_orders', {'total_cny': total}, where: 'id = ?', whereArgs: [orderId]);
  }
  // ===== НАСТРОЙКИ БИЗНЕСА =====
  Future<double> getDefaultMarkup() async {
    try {
      final d = await database;
      // Пытаемся найти настройку наценки в базе
      final res = await d.query('settings', where: "key = ?", whereArgs: ['default_markup']);
      if (res.isNotEmpty && res.first['value'] != null) {
        final double? markup = double.tryParse(res.first['value'].toString());
        if (markup != null) return markup;
      }
    } catch (e) {
      // Если таблицы settings нет или ключа нет — просто игнорируем
      debugPrint('Ошибка чтения наценки, используем стандартную: $e');
    }
    // По умолчанию оставляем наценку 30% (коэффициент 1.3)
    return 1.3; 
  }
// ===== НАСТРОЙКИ БИЗНЕСА (ЧТЕНИЕ) =====
  Future<double> getDefaultMarkup() async {
    try {
      final d = await database;
      final res = await d.query('settings', where: "key = ?", whereArgs: ['default_markup']);
      if (res.isNotEmpty && res.first['value'] != null) {
        final double? markup = double.tryParse(res.first['value'].toString());
        if (markup != null) return markup;
      }
    } catch (e) {
      debugPrint('Ошибка чтения наценки: $e');
    }
    return 1.3; // Если настройки нет, остаётся 30% (коэффициент 1.3)
  }

  // ===== НАСТРОЙКИ БИЗНЕСА (СОХРАНЕНИЕ) =====
  Future<void> saveDefaultMarkup(double value) async {
    final d = await database;
    await d.insert(
      'settings',
      {'key': 'default_markup', 'value': value.toString()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ===== ПРИЕМКА КАРГО С ДИНАМИЧЕСКОЙ НАЦЕНКОЙ =====
  Future<void> receiveCargoItem(int orderId, Map<String, dynamic> item, int actualReceived, double rateCny, double rateTmt) async {
    final d = await database;
    final String size = item['size'] as String? ?? '—';
    final bool noSize = size == '—' || size.isEmpty;
    
    // Получаем процент наценки из базы данных
    final double markupMultiplier = await getDefaultMarkup();

    await d.transaction((txn) async {
      await txn.rawUpdate(
        "UPDATE cargo_order_items SET received_qty = COALESCE(received_qty, 0) + ? WHERE id = ?",
        [actualReceived, item['id']]
      );

      final double cnyCost = (item['price_cny'] as num? ?? 0).toDouble();
      final double weight = (item['weight'] as num? ?? 0).toDouble();
      final double cargoRate = (item['cargo_rate'] as num? ?? 0).toDouble();
      final double defectPct = (item['defect_pct'] as num? ?? 0).toDouble();
      final double deliveryUnit = (item['delivery_per_unit'] as num? ?? 0).toDouble();

      final double tmtBase = cnyCost * rateTmt / rateCny;
      final double cargoTmt = weight * cargoRate * rateTmt / rateCny;
      final double defectTmt = tmtBase * defectPct / 100;
      final double totalTmtCost = tmtBase + cargoTmt + defectTmt + deliveryUnit;

      final existing = await txn.query('products', 
        where: "name = ? AND cargo_cost = ?", 
        whereArgs: [item['name'], cnyCost]
      );

      final sizeCol = noSize ? 'qty_simple' : {
        'XS':'qty_xs','S':'qty_s','M':'qty_l','L':'qty_l',
        'XL':'qty_xl','XXL':'qty_xxl','3XL':'qty_3xl',
        '4XL':'qty_4xl','5XL':'qty_5xl',
      }[size] ?? 'qty_simple';

      if (existing.isEmpty) {
        await txn.insert('products', {
          'name': item['name'],
          'note': 'Из Карго (${item['cargo_code'] ?? ""})',
          'price_cny': cnyCost,
          'price_tmt': totalTmtCost,
          'sell_price': totalTmtCost * markupMultiplier, // Умножаем на сохраненный коеффициент
          'qty_simple': noSize ? actualReceived : 0,
          'status': 'in_stock',
          'weight': weight,
          'cargo_cost': cnyCost,
          'created_at': DateTime.now().toIso8601String(),
        });

        if (!noSize) {
          await txn.insert('product_colors', {
            'product_id': prodId,
            'color': item['color'] ?? '—',
            sizeCol: actualReceived,
          });
        }
      } else {
        final int prodId = existing.first['id'] as int;
        if (noSize) {
          await txn.rawUpdate(
            "UPDATE products SET qty_simple = qty_simple + ? WHERE id = ?",
            [actualReceived, prodId]
          );
        } else {
          final colorExist = await txn.query('product_colors',
              where: "product_id = ? AND color = ?", whereArgs: [prodId, item['color'] ?? '—']);
          if (colorExist.isEmpty) {
            await txn.insert('product_colors', {
              'product_id': prodId,
              'color': item['color'] ?? '—',
              sizeCol: actualReceived,
            });
          } else {
            await txn.rawUpdate(
              "UPDATE product_colors SET $sizeCol = COALESCE($sizeCol,0) + ? WHERE product_id = ? AND color = ?",
              [actualReceived, prodId, item['color'] ?? '—']
            );
          }
        }
      }
    });
  }
  }
  // ===== PRODUCT HISTORY =====
  Future<void> addHistory(int productId, String action, String oldVal, String newVal) async {
    final d = await database;
    await d.insert('product_history', {
      'product_id': productId, 'action': action,
      'old_value': oldVal, 'new_value': newVal,
      'created_at': DateTime.now().toIso8601String(),
    });
  }
  Future<List<Map<String, dynamic>>> getProductHistory(int productId) async {
    final d = await database;
    return d.query('product_history', where: 'product_id = ?', whereArgs: [productId],
        orderBy: 'created_at DESC', limit: 30);
  }

  // ===== SMART NOTIFICATIONS (call on app start) =====
  Future<void> checkAndCreateNotifications() async {
    final d = await database;
    final now = DateTime.now();

    // 1. Low stock alerts
    final products = await d.rawQuery(
      "SELECT id, name, qty_simple FROM products WHERE status='in_stock' AND qty_simple <= COALESCE(min_stock, 2) AND qty_simple > 0");
    for (final p in products) {
      final existing = await d.query('notifications',
        where: "ref_id=? AND type='low_stock' AND date(created_at)=date('now')", whereArgs: [p['id']]);
      if (existing.isEmpty) {
        await addNotification('low_stock', '⚠️ Мало остатков', '${p['name']}: ${p['qty_simple']} шт', refId: p['id'] as int);
      }
    }

    // 2. Overdue instalments
    final overdue = await d.rawQuery(
      "SELECT id, client_name, remaining FROM instalments WHERE paid=0 AND due_date < date('now')");
    for (final inst in overdue) {
      final existing = await d.query('notifications',
        where: "ref_id=? AND type='overdue' AND date(created_at)=date('now')", whereArgs: [inst['id']]);
      if (existing.isEmpty) {
        await addNotification('overdue', '📅 Просроченная рассрочка',
          '${inst['client_name']}: ${(inst['remaining'] as num).toStringAsFixed(0)} TMT', refId: inst['id'] as int);
      }
    }

    // 3. Due tomorrow instalments
    final tomorrow = await d.rawQuery(
      "SELECT id, client_name, remaining FROM instalments WHERE paid=0 AND due_date = date('now','+1 day')");
    for (final inst in tomorrow) {
      final existing = await d.query('notifications',
        where: "ref_id=? AND type='due_soon' AND date(created_at)=date('now')", whereArgs: [inst['id']]);
      if (existing.isEmpty) {
        await addNotification('due_soon', '🔔 Рассрочка завтра',
          '${inst['client_name']}: ${(inst['remaining'] as num).toStringAsFixed(0)} TMT', refId: inst['id'] as int);
      }
    }
  }

  // ===== TODAY PLANNER =====
  Future<Map<String, dynamic>> getTodayPlan() async {
    final d = await database;
    final lowStock = await d.rawQuery(
      "SELECT name, qty_simple FROM products WHERE status='in_stock' AND qty_simple <= COALESCE(min_stock,2) AND qty_simple > 0 LIMIT 5");
    final dueToday = await d.rawQuery(
      "SELECT client_name, remaining FROM instalments WHERE paid=0 AND due_date = date('now')");
    final dueSoon = await d.rawQuery(
      "SELECT client_name, remaining, due_date FROM instalments WHERE paid=0 AND due_date BETWEEN date('now') AND date('now','+3 days')");
    final todaySales = await d.rawQuery(
      "SELECT COUNT(*) as cnt, SUM(total) as total FROM sales WHERE date(created_at)=date('now')");
    final inTransit = await d.rawQuery(
      "SELECT name FROM products WHERE status='in_transit' LIMIT 5");
    return {
      'low_stock': lowStock,
      'due_today': dueToday,
      'due_soon': dueSoon,
      'today_sales': todaySales.first,
      'in_transit': inTransit,
      'unread': await getUnreadCount(),
    };
  }

}