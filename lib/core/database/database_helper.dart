import 'dart:io';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('pharmacy_enterprise.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createFullSchema,
    );
  }

  Future _createFullSchema(Database db, int version) async {
    // 1. المستخدمون والصلاحيات
    await db.execute('''
      CREATE TABLE app_user (
        user_id INTEGER PRIMARY KEY AUTOINCREMENT,
        email TEXT NOT NULL UNIQUE COLLATE NOCASE CHECK (instr(email, '@') > 1),
        password_hash TEXT NOT NULL CHECK (length(password_hash) >= 6),
        full_name TEXT NOT NULL CHECK (length(trim(full_name)) > 0),
        role TEXT NOT NULL CHECK (role IN ('OWNER', 'PHARMACIST')),
        pin_hash TEXT CHECK ((role = 'OWNER' AND pin_hash IS NOT NULL) OR (role = 'PHARMACIST' AND pin_hash IS NULL)),
        recovery_key_hash TEXT,
        is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
        created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
      )
    ''');

    // منع وجود أكثر من مالك واحد (OWNER)
    await db.execute('''
      CREATE UNIQUE INDEX idx_single_owner ON app_user(role) WHERE role = 'OWNER'
    ''');

    // منع حذف المستخدمين أو تغيير أدوارهم
    await db.execute('''
      CREATE TRIGGER trg_user_no_del BEFORE DELETE ON app_user
      BEGIN SELECT RAISE(ABORT, 'Cannot delete app_user'); END;
    ''');
    await db.execute('''
      CREATE TRIGGER trg_user_no_role_change BEFORE UPDATE OF role ON app_user
      BEGIN SELECT RAISE(ABORT, 'Cannot change user role'); END;
    ''');

    await db.execute('''
      CREATE TABLE user_permission (
        user_id INTEGER NOT NULL REFERENCES app_user(user_id),
        permission TEXT NOT NULL CHECK (permission IN ('MANAGE_PURCHASES')),
        granted_by INTEGER NOT NULL REFERENCES app_user(user_id),
        granted_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
        PRIMARY KEY (user_id, permission)
      )
    ''');

    await db.execute('''
      CREATE TRIGGER trg_perm_check BEFORE INSERT ON user_permission
      BEGIN
        SELECT RAISE(ABORT, 'Cannot grant permission to OWNER')
        WHERE (SELECT role FROM app_user WHERE user_id = NEW.user_id) = 'OWNER';
        SELECT RAISE(ABORT, 'Only OWNER can grant permissions')
        WHERE (SELECT role FROM app_user WHERE user_id = NEW.granted_by) != 'OWNER';
      END;
    ''');

    await db.execute('''
      CREATE TABLE password_reset_request (
        request_id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL REFERENCES app_user(user_id),
        status TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'RESOLVED')),
        requested_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
        resolved_by INTEGER REFERENCES app_user(user_id),
        resolved_at TEXT
      )
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX idx_one_pending_reset ON password_reset_request(user_id) WHERE status = 'PENDING'
    ''');

    await db.execute('''
      CREATE TRIGGER trg_reset_ins BEFORE INSERT ON password_reset_request
      BEGIN
        SELECT RAISE(ABORT, 'Owner cannot request password reset')
        WHERE (SELECT role FROM app_user WHERE user_id = NEW.user_id) = 'OWNER';
      END;
    ''');

    await db.execute('''
      CREATE TRIGGER trg_reset_notif AFTER INSERT ON password_reset_request
      BEGIN
        INSERT INTO notification(type, title, body)
        VALUES ('PASSWORD_RESET', 'طلب إعادة تعيين كلمة المرور',
          'طلب الصيدلي ' || (SELECT full_name FROM app_user WHERE user_id = NEW.user_id) || ' إعادة تعيين كلمة المرور');
      END;
    ''');

    await db.execute('''
      CREATE TRIGGER trg_reset_upd BEFORE UPDATE ON password_reset_request
      BEGIN
        SELECT RAISE(ABORT, 'Cannot reopen resolved request') WHERE OLD.status = 'RESOLVED';
        SELECT RAISE(ABORT, 'Only OWNER can resolve reset request')
        WHERE NEW.status = 'RESOLVED' AND (SELECT role FROM app_user WHERE user_id = NEW.resolved_by) != 'OWNER';
      END;
    ''');

    // 2. الإعدادات وسجل التدقيق والإشعارات
    await db.execute('''
      CREATE TABLE setting (
        setting_key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        updated_by INTEGER REFERENCES app_user(user_id),
        updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
      )
    ''');

    await db.execute('''
      CREATE TRIGGER trg_setting_upd BEFORE UPDATE ON setting
      BEGIN
        SELECT RAISE(ABORT, 'Only OWNER can edit settings')
        WHERE NEW.updated_by IS NULL OR (SELECT role FROM app_user WHERE user_id = NEW.updated_by) != 'OWNER';
        SELECT RAISE(ABORT, 'Invalid EXPIRY_WINDOW_DAYS')
        WHERE NEW.setting_key = 'EXPIRY_WINDOW_DAYS' AND CAST(NEW.value AS INTEGER) <= 0;
        SELECT RAISE(ABORT, 'Invalid DEFAULT_MIN_STOCK')
        WHERE NEW.setting_key = 'DEFAULT_MIN_STOCK' AND CAST(NEW.value AS INTEGER) < 0;
        SELECT RAISE(ABORT, 'Discount limit exceeds 100%')
        WHERE NEW.setting_key = 'MAX_PHARMACIST_DISCOUNT_BP' AND (CAST(NEW.value AS INTEGER) < 0 OR CAST(NEW.value AS INTEGER) > 10000);
      END;
    ''');

    await db.execute('''
      CREATE TABLE audit_log (
        log_id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER REFERENCES app_user(user_id),
        action_type TEXT NOT NULL,
        target_table TEXT NOT NULL,
        target_id TEXT,
        details_json TEXT NOT NULL DEFAULT '{}',
        created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
      )
    ''');

    await db.execute('''
      CREATE TRIGGER trg_audit_no_upd BEFORE UPDATE ON audit_log
      BEGIN SELECT RAISE(ABORT, 'audit_log is append-only'); END;
    ''');
    await db.execute('''
      CREATE TRIGGER trg_audit_no_del BEFORE DELETE ON audit_log
      BEGIN SELECT RAISE(ABORT, 'audit_log is append-only'); END;
    ''');

    await db.execute('''
      CREATE TABLE notification (
        notification_id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        is_read INTEGER NOT NULL DEFAULT 0 CHECK (is_read IN (0, 1)),
        created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
      )
    ''');

    await db.execute('''
      CREATE TABLE doc_counter (
        name TEXT PRIMARY KEY,
        last_value INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // 3. البيانات الأساسية (الموردين، الأدوية، العملاء)
    await db.execute('''
      CREATE TABLE supplier (
        supplier_id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE CHECK (length(trim(name)) > 0),
        phone TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE medicine (
        medicine_id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL CHECK (length(trim(name)) > 0),
        barcode TEXT UNIQUE,
        selling_price INTEGER NOT NULL CHECK (selling_price > 0),
        min_stock INTEGER NOT NULL DEFAULT 10 CHECK (min_stock >= 0),
        is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
        updated_by INTEGER REFERENCES app_user(user_id)
      )
    ''');

    await db.execute('''
      CREATE TRIGGER trg_med_no_del BEFORE DELETE ON medicine
      BEGIN SELECT RAISE(ABORT, 'Cannot delete medicine'); END;
    ''');

    await db.execute('''
      CREATE TRIGGER trg_med_price_audit AFTER UPDATE OF selling_price ON medicine
      WHEN OLD.selling_price != NEW.selling_price
      BEGIN
        INSERT INTO audit_log(user_id, action_type, target_table, target_id, details_json)
        VALUES (NEW.updated_by, 'PRICE_CHANGE', 'medicine', NEW.medicine_id,
          '{"oldPrice":' || OLD.selling_price || ',"newPrice":' || NEW.selling_price || '}');
      END;
    ''');

    await db.execute('''
      CREATE TABLE customer (
        customer_id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL CHECK (length(trim(name)) > 0),
        phone TEXT CHECK (phone IS NULL OR phone NOT GLOB '*[^0-9]*'),
        discount_rate INTEGER NOT NULL DEFAULT 0 CHECK (discount_rate >= 0 AND discount_rate <= 10000),
        balance INTEGER NOT NULL DEFAULT 0 CHECK (balance >= 0)
      )
    ''');

    // 4. المشتريات والاستيراد والتشغيلات ودفتر المخزون
    await db.execute('''
      CREATE TABLE purchase_invoice (
        purchase_id INTEGER PRIMARY KEY AUTOINCREMENT,
        supplier_id INTEGER NOT NULL REFERENCES supplier(supplier_id),
        supplier_invoice_no TEXT NOT NULL,
        invoice_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT', 'CONFIRMED', 'CANCELLED')),
        total INTEGER NOT NULL DEFAULT 0,
        created_by INTEGER NOT NULL REFERENCES app_user(user_id),
        confirmed_by INTEGER REFERENCES app_user(user_id),
        confirmed_at TEXT,
        cancelled_by INTEGER REFERENCES app_user(user_id),
        cancelled_at TEXT,
        cancel_reason TEXT,
        UNIQUE(supplier_id, supplier_invoice_no)
      )
    ''');

    await db.execute('''
      CREATE TRIGGER trg_purchase_perm BEFORE INSERT ON purchase_invoice
      BEGIN
        SELECT RAISE(ABORT, 'Pharmacist lacks MANAGE_PURCHASES permission')
        WHERE (SELECT role FROM app_user WHERE user_id = NEW.created_by) != 'OWNER'
          AND NOT EXISTS (SELECT 1 FROM user_permission WHERE user_id = NEW.created_by AND permission = 'MANAGE_PURCHASES');
      END;
    ''');

    await db.execute('''
      CREATE TABLE purchase_line (
        line_id INTEGER PRIMARY KEY AUTOINCREMENT,
        purchase_id INTEGER NOT NULL REFERENCES purchase_invoice(purchase_id),
        medicine_id INTEGER NOT NULL REFERENCES medicine(medicine_id),
        batch_no TEXT NOT NULL,
        expiry_date TEXT NOT NULL,
        qty INTEGER NOT NULL CHECK (qty > 0),
        purchase_price INTEGER NOT NULL CHECK (purchase_price >= 0),
        discount_type TEXT NOT NULL DEFAULT 'NONE' CHECK (discount_type IN ('NONE', 'PERCENT', 'AMOUNT')),
        discount_value INTEGER NOT NULL DEFAULT 0 CHECK (discount_value >= 0),
        net_cost INTEGER NOT NULL CHECK (net_cost >= 0 AND net_cost <= qty * purchase_price),
        net_unit_cost INTEGER NOT NULL CHECK (net_unit_cost >= 0)
      )
    ''');

    await db.execute('''
      CREATE TABLE stock_import (
        import_id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL REFERENCES app_user(user_id),
        file_name TEXT NOT NULL,
        rows_count INTEGER NOT NULL CHECK (rows_count > 0),
        status TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT', 'CONFIRMED')),
        confirmed_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TRIGGER trg_import_owner_only BEFORE INSERT ON stock_import
      BEGIN
        SELECT RAISE(ABORT, 'Only OWNER can import stock')
        WHERE (SELECT role FROM app_user WHERE user_id = NEW.user_id) != 'OWNER';
      END;
    ''');

    await db.execute('''
      CREATE TABLE batch (
        batch_id INTEGER PRIMARY KEY AUTOINCREMENT,
        medicine_id INTEGER NOT NULL REFERENCES medicine(medicine_id),
        batch_no TEXT NOT NULL,
        expiry_date TEXT NOT NULL,
        qty_on_hand INTEGER NOT NULL DEFAULT 0 CHECK (qty_on_hand >= 0),
        unit_cost INTEGER NOT NULL CHECK (unit_cost >= 0),
        source TEXT NOT NULL CHECK (source IN ('PURCHASE', 'IMPORT')),
        purchase_line_id INTEGER UNIQUE REFERENCES purchase_line(line_id),
        import_id INTEGER REFERENCES stock_import(import_id)
      )
    ''');

    await db.execute('''
      CREATE TRIGGER trg_batch_ins BEFORE INSERT ON batch
      BEGIN
        SELECT RAISE(ABORT, 'Cannot receive expired batch')
        WHERE NEW.expiry_date < date('now', 'localtime');
      END;
    ''');

    await db.execute('''
      CREATE TABLE stock_movement (
        movement_id INTEGER PRIMARY KEY AUTOINCREMENT,
        batch_id INTEGER NOT NULL REFERENCES batch(batch_id),
        type TEXT NOT NULL CHECK (type IN ('PURCHASE', 'IMPORT', 'SALE', 'RETURN_RESTOCK', 'WRITE_OFF', 'PURCHASE_REVERSAL', 'ADJUSTMENT')),
        qty_delta INTEGER NOT NULL CHECK (qty_delta != 0),
        purchase_line_id INTEGER REFERENCES purchase_line(line_id),
        import_id INTEGER REFERENCES stock_import(import_id),
        sale_line_batch_id INTEGER,
        return_line_id INTEGER,
        write_off_id INTEGER,
        reason TEXT,
        created_by INTEGER REFERENCES app_user(user_id),
        created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
      )
    ''');

    // تحديث رصيد التشغيلة تلقائياً عند كل حركة في الدفتر المحاسبي
    await db.execute('''
      CREATE TRIGGER trg_stock_move_apply AFTER INSERT ON stock_movement
      BEGIN
        UPDATE batch SET qty_on_hand = qty_on_hand + NEW.qty_delta WHERE batch_id = NEW.batch_id;
      END;
    ''');

    await db.execute('''
      CREATE TRIGGER trg_ledger_no_upd BEFORE UPDATE ON stock_movement
      BEGIN SELECT RAISE(ABORT, 'stock_movement ledger is immutable'); END;
    ''');
    await db.execute('''
      CREATE TRIGGER trg_ledger_no_del BEFORE DELETE ON stock_movement
      BEGIN SELECT RAISE(ABORT, 'stock_movement ledger is immutable'); END;
    ''');

    // 5. الورديات والمبيعات والمرتجعات والإهلاك
    await db.execute('''
      CREATE TABLE shift (
        shift_id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL REFERENCES app_user(user_id),
        status TEXT NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN', 'CLOSED')),
        opened_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
        closed_at TEXT,
        initial_float INTEGER NOT NULL CHECK (initial_float >= 0),
        cash_sales INTEGER DEFAULT 0,
        cash_returns INTEGER DEFAULT 0,
        cash_payments INTEGER DEFAULT 0,
        expected_cash INTEGER,
        actual_cash INTEGER,
        discrepancy INTEGER
      )
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX idx_single_open_shift ON shift(status) WHERE status = 'OPEN'
    ''');

    await db.execute('''
      CREATE TABLE sale_invoice (
        invoice_id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_no TEXT UNIQUE,
        shift_id INTEGER NOT NULL REFERENCES shift(shift_id),
        customer_id INTEGER REFERENCES customer(customer_id),
        payment_method TEXT NOT NULL DEFAULT 'CASH' CHECK (payment_method IN ('CASH', 'CARD', 'CREDIT')),
        status TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'COMPLETED', 'CANCELLED')),
        subtotal INTEGER NOT NULL DEFAULT 0,
        customer_discount INTEGER NOT NULL DEFAULT 0,
        manual_discount INTEGER NOT NULL DEFAULT 0,
        discount_approved_by INTEGER REFERENCES app_user(user_id),
        total INTEGER NOT NULL DEFAULT 0,
        completed_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TRIGGER trg_sale_credit_check BEFORE INSERT ON sale_invoice
      BEGIN
        SELECT RAISE(ABORT, 'Credit sale requires a customer')
        WHERE NEW.payment_method = 'CREDIT' AND NEW.customer_id IS NULL;
        SELECT RAISE(ABORT, 'Shift is closed')
        WHERE (SELECT status FROM shift WHERE shift_id = NEW.shift_id) != 'OPEN';
      END;
    ''');

    await db.execute('''
      CREATE TRIGGER trg_sale_complete AFTER UPDATE OF status ON sale_invoice
      WHEN NEW.status = 'COMPLETED' AND OLD.status = 'PENDING'
      BEGIN
        UPDATE customer SET balance = balance + NEW.total
        WHERE customer_id = NEW.customer_id AND NEW.payment_method = 'CREDIT';
        INSERT INTO audit_log(user_id, action_type, target_table, target_id, details_json)
        VALUES ((SELECT user_id FROM shift WHERE shift_id = NEW.shift_id), 'CONFIRM_SALE', 'sale_invoice', NEW.invoice_id,
          '{"invoiceNo":"' || COALESCE(NEW.invoice_no, '') || '","totalMinor":' || NEW.total || ',"paymentMethod":"' || NEW.payment_method || '"}');
      END;
    ''');

    await db.execute('''
      CREATE TABLE sale_line (
        sale_line_id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL REFERENCES sale_invoice(invoice_id),
        medicine_id INTEGER NOT NULL REFERENCES medicine(medicine_id),
        qty INTEGER NOT NULL CHECK (qty > 0),
        unit_price INTEGER NOT NULL CHECK (unit_price > 0),
        line_discount_share INTEGER NOT NULL DEFAULT 0,
        line_total INTEGER NOT NULL,
        UNIQUE(invoice_id, medicine_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE sale_line_batch (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_line_id INTEGER NOT NULL REFERENCES sale_line(sale_line_id),
        batch_id INTEGER NOT NULL REFERENCES batch(batch_id),
        qty INTEGER NOT NULL CHECK (qty > 0),
        unit_cost INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TRIGGER trg_slb_check BEFORE INSERT ON sale_line_batch
      BEGIN
        SELECT RAISE(ABORT, 'Cannot sell expired batch')
        WHERE (SELECT expiry_date FROM batch WHERE batch_id = NEW.batch_id) < date('now', 'localtime');
        SELECT RAISE(ABORT, 'Insufficient batch stock')
        WHERE (SELECT qty_on_hand FROM batch WHERE batch_id = NEW.batch_id) < NEW.qty;
      END;
    ''');

    await db.execute('''
      CREATE TABLE customer_payment (
        payment_id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL REFERENCES customer(customer_id),
        shift_id INTEGER NOT NULL REFERENCES shift(shift_id),
        user_id INTEGER NOT NULL REFERENCES app_user(user_id),
        amount INTEGER NOT NULL CHECK (amount > 0),
        method TEXT NOT NULL CHECK (method IN ('CASH', 'CARD')),
        created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
      )
    ''');

    await db.execute('''
      CREATE TRIGGER trg_cust_pay AFTER INSERT ON customer_payment
      BEGIN
        SELECT RAISE(ABORT, 'Payment exceeds customer balance')
        WHERE (SELECT balance FROM customer WHERE customer_id = NEW.customer_id) < NEW.amount;
        UPDATE customer SET balance = balance - NEW.amount WHERE customer_id = NEW.customer_id;
      END;
    ''');

    await db.execute('''
      CREATE TABLE sale_return (
        return_id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL REFERENCES sale_invoice(invoice_id),
        shift_id INTEGER NOT NULL REFERENCES shift(shift_id),
        user_id INTEGER NOT NULL REFERENCES app_user(user_id),
        request_id TEXT NOT NULL UNIQUE,
        is_late INTEGER NOT NULL DEFAULT 0 CHECK (is_late IN (0, 1)),
        approved_by INTEGER REFERENCES app_user(user_id),
        refund_cash INTEGER NOT NULL DEFAULT 0,
        refund_card INTEGER NOT NULL DEFAULT 0,
        refund_credit INTEGER NOT NULL DEFAULT 0,
        refund_total INTEGER NOT NULL CHECK (refund_total > 0),
        created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
      )
    ''');

    await db.execute('''
      CREATE TABLE return_line (
        return_line_id INTEGER PRIMARY KEY AUTOINCREMENT,
        return_id INTEGER NOT NULL REFERENCES sale_return(return_id),
        sale_line_batch_id INTEGER NOT NULL REFERENCES sale_line_batch(id),
        qty INTEGER NOT NULL CHECK (qty > 0),
        reason TEXT NOT NULL,
        condition TEXT NOT NULL CHECK (condition IN ('BACK_TO_STOCK', 'DAMAGED')),
        refund_amount INTEGER NOT NULL,
        UNIQUE(return_id, sale_line_batch_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE write_off (
        write_off_id INTEGER PRIMARY KEY AUTOINCREMENT,
        batch_id INTEGER NOT NULL REFERENCES batch(batch_id),
        return_line_id INTEGER REFERENCES return_line(return_line_id),
        qty INTEGER NOT NULL CHECK (qty > 0),
        type TEXT NOT NULL CHECK (type IN ('EXPIRED', 'DAMAGED_RETURN', 'DAMAGED_STOCK')),
        reason TEXT NOT NULL,
        created_by INTEGER NOT NULL REFERENCES app_user(user_id),
        created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
      )
    ''');

    // 6. العروض المحمية (Views)
    await db.execute('''
      CREATE VIEW v_stock_by_medicine AS
      SELECT m.medicine_id, m.name, m.barcode, m.selling_price, m.min_stock,
        COALESCE(SUM(CASE WHEN b.expiry_date >= date('now', 'localtime') THEN b.qty_on_hand ELSE 0 END), 0) AS sellable_qty,
        COALESCE(SUM(CASE WHEN b.expiry_date >= date('now', 'localtime')
          AND b.expiry_date <= date('now', 'localtime', '+' || (SELECT value FROM setting WHERE setting_key='EXPIRY_WINDOW_DAYS') || ' days')
          THEN b.qty_on_hand ELSE 0 END), 0) AS near_expiry_qty
      FROM medicine m
      LEFT JOIN batch b ON b.medicine_id = m.medicine_id
      WHERE m.is_active = 1
      GROUP BY m.medicine_id
    ''');

    await db.execute('''
      CREATE VIEW v_low_stock AS
      SELECT * FROM v_stock_by_medicine WHERE sellable_qty < min_stock
    ''');

    // عروض الصيدلي (بدون عمود تكلفة الوحدة unit_cost)
    await db.execute('''
      CREATE VIEW v_ph_batch AS
      SELECT batch_id, medicine_id, batch_no, expiry_date, qty_on_hand, source
      FROM batch
    ''');

    await db.execute('''
      CREATE VIEW v_ph_medicine AS
      SELECT medicine_id, name, barcode, selling_price, min_stock, is_active
      FROM medicine
    ''');

    await _seedInitialData(db);
  }

  Future _seedInitialData(Database db) async {
    // الإعدادات الافتراضية
    final settings = {
      'DEFAULT_MIN_STOCK': '10',
      'EXPIRY_WINDOW_DAYS': '45',
      'MAX_PHARMACIST_DISCOUNT_BP': '500',
      'PHARMACY_NAME': 'صيدلية الشفاء الأهلية',
      'REQUIRE_PIN_FOR_ALL_RETURNS': 'true',
      'RETURN_PERIOD_DAYS': '14',
      'HEARTBEAT_TIMEOUT_MIN': '15',
    };
    for (final entry in settings.entries) {
      await db.insert('setting', {'setting_key': entry.key, 'value': entry.value});
    }

    await db.insert('doc_counter', {'name': 'SALE_INVOICE', 'last_value': 1});

    // المستخدمون (المالك + الصيدلي)
    final ownerId = await db.insert('app_user', {
      'email': 'owner@pharmacy.com',
      'password_hash': '123456',
      'full_name': 'د. أحمد حسن',
      'role': 'OWNER',
      'pin_hash': '1234',
      'recovery_key_hash': 'REC-9988',
    });

    await db.insert('app_user', {
      'email': 'pharmacist@pharmacy.com',
      'password_hash': '123456',
      'full_name': 'د. سارة محمود',
      'role': 'PHARMACIST',
    });

    // الموردون
    await db.insert('supplier', {'name': 'Ibnsina Pharma', 'phone': '16017'});
    await db.insert('supplier', {'name': 'United Pharma Co', 'phone': '19011'});
    await db.insert('supplier', {'name': 'PharmaOverseas Dist', 'phone': '16500'});

    // الأدوية والتشغيلات (الأسعار بالقروش: 4200 = 42.00 ج.م)
    final impId = await db.insert('stock_import', {'user_id': ownerId, 'file_name': 'initial_seed.csv', 'rows_count': 8, 'status': 'CONFIRMED'});

    Future<void> addMed(String name, String barcode, int priceMinor, int minStock, String batchNo, String exp, int qty, int costMinor) async {
      final medId = await db.insert('medicine', {'name': name, 'barcode': barcode, 'selling_price': priceMinor, 'min_stock': minStock});
      final batchId = await db.insert('batch', {'medicine_id': medId, 'batch_no': batchNo, 'expiry_date': exp, 'unit_cost': costMinor, 'source': 'IMPORT', 'import_id': impId});
      await db.insert('stock_movement', {'batch_id': batchId, 'type': 'IMPORT', 'qty_delta': qty, 'import_id': impId, 'created_by': ownerId});
    }

    await addMed('Amoxil 500mg Caps 12s', '622100100106', 4200, 10, 'AMX-LOW', '2027-04-26', 6, 2700);
    await addMed('Antinal 200mg 24s', '622100100108', 3800, 10, 'ANT-27D', '2027-06-25', 22, 2400);
    await addMed('Augmentin 1g Tab 14s', '622100100101', 9800, 10, 'AUG-FEFO-1', '2027-03-27', 2, 6500);
    await addMed('Cataflam 50mg 20s', '622100100105', 5600, 10, 'CAT-27B', '2027-06-05', 25, 3600);
    await addMed('Concor 5mg 30s', '622100100103', 8200, 10, 'CON-27A', '2027-07-25', 18, 5400);
    await addMed('Nexium 40mg 14s', '622100100104', 18500, 10, 'NEX-NEAR', '2026-12-27', 12, 13200);
    await addMed('Panadol Extra 24s', '622100100102', 4500, 10, 'PAN-NEAR-26', '2026-12-19', 3, 2900);
    await addMed('Zyrtec 10mg 20s', '622100100107', 6400, 10, 'ZYR-27C', '2027-09-03', 20, 4100);

    // إضافة تشغيلة ثانية للبنادول لاختبار FEFO
    final panId = (await db.query('medicine', where: 'barcode = ?', whereArgs: ['622100100102'])).first['medicine_id'];
    final panB2 = await db.insert('batch', {'medicine_id': panId, 'batch_no': 'PAN-LONG-27', 'expiry_date': '2027-10-03', 'unit_cost': 3100, 'source': 'IMPORT', 'import_id': impId});
    await db.insert('stock_movement', {'batch_id': panB2, 'type': 'IMPORT', 'qty_delta': 28, 'import_id': impId, 'created_by': ownerId});

    // العملاء (الرصيد بالقروش)
    await db.insert('customer', {'name': 'Hossam El-Din (Credit + 10%)', 'phone': '01098765432', 'discount_rate': 1000, 'balance': 15000});
    await db.insert('customer', {'name': 'Mona Youssef (5% VIP)', 'phone': '01187654321', 'discount_rate': 500, 'balance': 0});
    await db.insert('customer', {'name': 'Tarek Mansour', 'phone': '01276543210', 'discount_rate': 0, 'balance': 4500});

    // فتح وردية أولى افتراضية بعهدة 1000.00 ج.م (100000 قرش)
    await db.insert('shift', {'user_id': ownerId, 'initial_float': 100000});

    await db.insert('audit_log', {
      'user_id': ownerId,
      'action_type': 'BOOTSTRAP_SETUP',
      'target_table': 'app_user',
      'target_id': '1',
      'details_json': '{"pharmacyName":"صيدلية الشفاء الأهلية","pharmacistCreated":true}',
    });
  }
}