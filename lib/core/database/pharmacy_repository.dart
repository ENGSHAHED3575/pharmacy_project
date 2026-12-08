import 'dart:async';
import 'database_helper.dart';
import '../services/firebase_sync_service.dart';

class AuthUser {
  final int userId;
  final String email;
  final String fullName;
  final String role;

  AuthUser({
    required this.userId,
    required this.email,
    required this.fullName,
    required this.role,
  });
}

class PharmacyRepository {
  static final PharmacyRepository instance = PharmacyRepository._init();
  PharmacyRepository._init();

  // 1. التحقق من بيانات تسجيل الدخول وربط/فتح الوردية باسم المستخدم
  Future loginUser(String input, String password, String expectedRole, {double initialFloat = 1000.0}) async {
    final db = await DatabaseHelper.instance.database;
    final cleanInput = input.trim().toLowerCase();

    final emailToCheck = cleanInput.contains('@') ? cleanInput : '$cleanInput@pharmacy.com';

    final res = await db.query(
      'app_user',
      where: 'email = ? AND password_hash = ? AND role = ? AND is_active = 1',
      whereArgs: [emailToCheck, password.trim(), expectedRole],
    );

    if (res.isNotEmpty) {
      final row = res.first;
      final int uid = row['user_id'] as int;

      await db.insert('audit_log', {
        'user_id': uid,
        'action_type': 'LOGIN',
        'target_table': 'app_user',
        'target_id': uid.toString(),
        'details_json': '{"role":"$expectedRole"}',
      });

      // ربط الوردية المفتوحة الحالية باسم المستخدم، أو فتح وردية جديدة باسمه إذا كانت مغلقة
      final openShifts = await db.query('shift', where: "status = 'OPEN'");
      if (openShifts.isNotEmpty) {
        await db.update(
          'shift',
          {'user_id': uid},
          where: 'shift_id = ?',
          whereArgs: [openShifts.first['shift_id']],
        );
      } else {
        await db.insert('shift', {
          'user_id': uid,
          'initial_float': (initialFloat * 100).round(),
        });
      }

      await syncAllToFirebase();

      return AuthUser(
        userId: uid,
        email: row['email'].toString(),
        fullName: row['full_name'].toString(),
        role: row['role'].toString(),
      );
    }
    return null;
  }

  // جلب بيانات الوردية المفتوحة الحالية مع اسم الصيدلي ومبيعاتها النقدية
  Future getActiveShiftDetails() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.rawQuery('''
      SELECT s.*, u.full_name AS cashier_name, u.role AS cashier_role,
        COALESCE((
          SELECT SUM(si.total)
          FROM sale_invoice si
          WHERE si.shift_id = s.shift_id AND si.status = 'COMPLETED' AND si.payment_method = 'CASH'
        ), 0) AS live_cash_sales,
        COALESCE((
          SELECT COUNT(*)
          FROM sale_invoice si
          WHERE si.shift_id = s.shift_id AND si.status = 'COMPLETED'
        ), 0) AS invoices_count
      FROM shift s
      JOIN app_user u ON s.user_id = u.user_id
      WHERE s.status = 'OPEN'
      LIMIT 1
    ''');
    if (rows.isEmpty) return null;
    return Map<String, dynamic>.from(rows.first);
  }

  // جلب سجل الورديات السابقة
  Future getAllShiftsHistory() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.rawQuery('''
      SELECT s.*, u.full_name AS cashier_name
      FROM shift s
      JOIN app_user u ON s.user_id = u.user_id
      ORDER BY s.shift_id DESC
    ''');
    return rows.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  // إغلاق الوردية الحالية وإرسال تقرير العجز/الزيادة للمدير على Firebase
  Future closeActiveShift({
    required double actualCashEgp,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final active = await getActiveShiftDetails();
    if (active == null) {
      throw Exception('لا توجد وردية مفتوحة لإغلاقها.');
    }

    final int shiftId = active['shift_id'] as int;
    final int userId = active['user_id'] as int;
    final String cashierName = active['cashier_name'].toString();
    final int initialFloatMinor = (active['initial_float'] as num).toInt();
    final int cashSalesMinor = (active['live_cash_sales'] as num).toInt();
    final int expectedCashMinor = initialFloatMinor + cashSalesMinor;
    final int actualCashMinor = (actualCashEgp * 100).round();
    final int discrepancyMinor = actualCashMinor - expectedCashMinor;

    await db.transaction((txn) async {
      await txn.update(
        'shift',
        {
          'status': 'CLOSED',
          'closed_at': DateTime.now().toIso8601String(),
          'cash_sales': cashSalesMinor,
          'expected_cash': expectedCashMinor,
          'actual_cash': actualCashMinor,
          'discrepancy': discrepancyMinor,
        },
        where: 'shift_id = ?',
        whereArgs: [shiftId],
      );

      await txn.insert('audit_log', {
        'user_id': userId,
        'action_type': 'CLOSE_SHIFT',
        'target_table': 'shift',
        'target_id': shiftId.toString(),
        'details_json': '{"expectedMinor":$expectedCashMinor,"actualMinor":$actualCashMinor,"discrepancyMinor":$discrepancyMinor}',
      });
    });

    final double initialFloat = initialFloatMinor / 100.0;
    final double cashSales = cashSalesMinor / 100.0;
    final double expectedCash = expectedCashMinor / 100.0;
    final double actualCash = actualCashMinor / 100.0;
    final double discrepancy = discrepancyMinor / 100.0;

    try {
      await FirebaseSyncService.instance.pushShiftClosureReport(
        shiftId: shiftId,
        cashierName: cashierName,
        initialFloat: initialFloat,
        cashSales: cashSales,
        expectedCash: expectedCash,
        actualCash: actualCash,
        discrepancy: discrepancy,
      );
      await syncAllToFirebase();
    } catch (_) {}

    return {
      'shift_id': shiftId,
      'cashier_name': cashierName,
      'expected_cash': expectedCash,
      'actual_cash': actualCash,
      'discrepancy': discrepancy,
    };
  }

  // التحقق من صلاحية المشتريات للمستخدم
  Future canUserManagePurchases(int userId, String role) async {
    if (role == 'OWNER') return true;
    final db = await DatabaseHelper.instance.database;
    final res = await db.query(
      'user_permission',
      where: "user_id = ? AND permission = 'MANAGE_PURCHASES'",
      whereArgs: [userId],
    );
    return res.isNotEmpty;
  }

  // 2. جلب دليل الأدوية المتاح للبيع من View (v_stock_by_medicine)
  Future getSellableMedicines() async {
    final db = await DatabaseHelper.instance.database;
    return await db.rawQuery('SELECT * FROM v_stock_by_medicine ORDER BY name ASC');
  }

  // 3. تنفيذ عملية البيع بنظام FEFO (الأقرب انتهاءً يخرج أولاً) مع القيود المحاسبية
  Future executeFefoSale({
    required List items,
    required String paymentMethod,
    int? customerId,
    int manualDiscountMinor = 0,
    int? approverId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final String invoiceNo = await db.transaction((txn) async {
      final openShifts = await txn.query('shift', where: "status = 'OPEN'");
      if (openShifts.isEmpty) {
        throw Exception('لا توجد وردية مفتوحة حالياً.');
      }
      final int shiftId = openShifts.first['shift_id'] as int;

      final invoiceId = await txn.insert('sale_invoice', {
        'shift_id': shiftId,
        'customer_id': customerId,
        'payment_method': paymentMethod,
        'status': 'PENDING',
      });

      int subtotal = 0;

      for (final item in items) {
        final int medId = item['medicine_id'] as int;
        int neededQty = item['qty'] as int;
        final int unitPrice = item['unit_price'] as int;
        final int lineTotal = neededQty * unitPrice;
        subtotal += lineTotal;

        final saleLineId = await txn.insert('sale_line', {
          'invoice_id': invoiceId,
          'medicine_id': medId,
          'qty': neededQty,
          'unit_price': unitPrice,
          'line_total': lineTotal,
        });

        final batches = await txn.rawQuery('''
          SELECT batch_id, qty_on_hand, unit_cost
          FROM batch
          WHERE medicine_id = ? AND qty_on_hand > 0 AND expiry_date >= date('now', 'localtime')
          ORDER BY expiry_date ASC
        ''', [medId]);

        for (final b in batches) {
          if (neededQty <= 0) break;
          final int batchId = b['batch_id'] as int;
          final int available = b['qty_on_hand'] as int;
          final int cost = b['unit_cost'] as int;

          final int takeQty = neededQty < available ? neededQty : available;

          final slbId = await txn.insert('sale_line_batch', {
            'sale_line_id': saleLineId,
            'batch_id': batchId,
            'qty': takeQty,
            'unit_cost': cost,
          });

          await txn.insert('stock_movement', {
            'batch_id': batchId,
            'type': 'SALE',
            'qty_delta': -takeQty,
            'sale_line_batch_id': slbId,
          });

          neededQty -= takeQty;
        }

        if (neededQty > 0) {
          throw Exception('الكمية المتاحة في التشغيلات الصالحة غير كافية.');
        }
      }

      await txn.rawUpdate("UPDATE doc_counter SET last_value = last_value + 1 WHERE name = 'SALE_INVOICE'");
      final counterRow = await txn.query('doc_counter', where: "name = 'SALE_INVOICE'");
      final int seq = counterRow.first['last_value'] as int;
      final String generatedNo = 'INV-${DateTime.now().year}-${seq.toString().padLeft(4, '0')}';

      final int finalTotal = subtotal - manualDiscountMinor;

      await txn.update(
        'sale_invoice',
        {
          'status': 'COMPLETED',
          'invoice_no': generatedNo,
          'subtotal': subtotal,
          'manual_discount': manualDiscountMinor,
          'discount_approved_by': approverId,
          'total': finalTotal,
          'completed_at': DateTime.now().toIso8601String(),
        },
        where: 'invoice_id = ?',
        whereArgs: [invoiceId],
      );

      return generatedNo;
    });

    await syncAllToFirebase();
    return invoiceNo;
  }

  // 4. جلب سجل التدقيق (Audit Log)
  Future getAuditLogs() async {
    final db = await DatabaseHelper.instance.database;
    return await db.rawQuery('''
      SELECT a.*, u.full_name
      FROM audit_log a
      LEFT JOIN app_user u ON a.user_id = u.user_id
      ORDER BY a.log_id DESC
    ''');
  }

  // 5. جلب التشغيلات (تراعي صلاحية المالك vs الصيدلي)
  Future getBatches({required bool isOwner}) async {
    final db = await DatabaseHelper.instance.database;
    if (isOwner) {
      return await db.rawQuery('''
        SELECT b.batch_id, m.name AS medicine_name, b.batch_no, b.expiry_date, b.qty_on_hand, b.unit_cost
        FROM batch b
        JOIN medicine m ON b.medicine_id = m.medicine_id
        WHERE b.qty_on_hand > 0
        ORDER BY b.expiry_date ASC
      ''');
    } else {
      return await db.rawQuery('''
        SELECT b.batch_id, m.name AS medicine_name, b.batch_no, b.expiry_date, b.qty_on_hand
        FROM v_ph_batch b
        JOIN v_ph_medicine m ON b.medicine_id = m.medicine_id
        WHERE b.qty_on_hand > 0
        ORDER BY b.expiry_date ASC
      ''');
    }
  }

  // 6. إضافة دواء جديد للدليل
  Future addNewMedicine({
    required String name,
    required String barcode,
    required int sellingPriceMinor,
    required int minStock,
  }) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert('medicine', {
      'name': name.trim(),
      'barcode': barcode.trim(),
      'selling_price': sellingPriceMinor,
      'min_stock': minStock,
    });
  }

  // 7. تسجيل واعتماد فاتورة مشتريات مورد وإضافة التشغيلة للمخزون
  Future createAndConfirmPurchase({
    required String supplierName,
    required String supplierInvoiceNo,
    required int medicineId,
    required String invoiceDate,
    required String batchNo,
    required String expiryDate,
    required int qty,
    required int unitPriceMinor,
    required int netUnitCostMinor,
    required int userId,
  }) async {
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      final supRows = await txn.query('supplier', where: 'name = ?', whereArgs: [supplierName]);
      final int supId = supRows.first['supplier_id'] as int;
      final int netTotal = qty * netUnitCostMinor;

      final purchaseId = await txn.insert('purchase_invoice', {
        'supplier_id': supId,
        'supplier_invoice_no': supplierInvoiceNo.trim(),
        'invoice_date': invoiceDate,
        'status': 'DRAFT',
        'created_by': userId,
      });

      final lineId = await txn.insert('purchase_line', {
        'purchase_id': purchaseId,
        'medicine_id': medicineId,
        'batch_no': batchNo.trim(),
        'expiry_date': expiryDate.trim(),
        'qty': qty,
        'purchase_price': unitPriceMinor,
        'net_cost': netTotal,
        'net_unit_cost': netUnitCostMinor,
      });

      final batchId = await txn.insert('batch', {
        'medicine_id': medicineId,
        'batch_no': batchNo.trim(),
        'expiry_date': expiryDate.trim(),
        'unit_cost': netUnitCostMinor,
        'source': 'PURCHASE',
        'purchase_line_id': lineId,
      });

      await txn.insert('stock_movement', {
        'batch_id': batchId,
        'type': 'PURCHASE',
        'qty_delta': qty,
        'purchase_line_id': lineId,
        'created_by': userId,
      });

      await txn.update(
        'purchase_invoice',
        {
          'status': 'CONFIRMED',
          'total': netTotal,
          'confirmed_by': userId,
          'confirmed_at': DateTime.now().toIso8601String(),
        },
        where: 'purchase_id = ?',
        whereArgs: [purchaseId],
      );
    });

    await syncAllToFirebase();
  }

  // 8. إعدام تشغيلة منتهية الصلاحية (WRITE_OFF)
  Future writeOffExpiredBatch(int batchId, int qty, int userId) async {
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      final woId = await txn.insert('write_off', {
        'batch_id': batchId,
        'qty': qty,
        'type': 'EXPIRED',
        'reason': 'إعدام تشغيلة منتهية الصلاحية',
        'created_by': userId,
      });

      await txn.insert('stock_movement', {
        'batch_id': batchId,
        'type': 'WRITE_OFF',
        'qty_delta': -qty,
        'write_off_id': woId,
        'created_by': userId,
      });
    });

    await syncAllToFirebase();
  }

  // 9. جلب قائمة النواقص من View (v_low_stock)
  Future getLowStockMedicines() async {
    final db = await DatabaseHelper.instance.database;
    return await db.rawQuery('SELECT * FROM v_low_stock ORDER BY sellable_qty ASC');
  }

  // 10. جلب الموظفين وصلاحياتهم
  Future getStaffAccounts() async {
    final db = await DatabaseHelper.instance.database;
    return await db.rawQuery('''
      SELECT u.*,
        EXISTS(SELECT 1 FROM user_permission p WHERE p.user_id = u.user_id AND p.permission = 'MANAGE_PURCHASES') AS has_purchases
      FROM app_user u
      ORDER BY u.user_id ASC
    ''');
  }

  // 11. إنشاء حساب صيدلي جديد
  Future createPharmacist({
    required String fullName,
    required String username,
    required String password,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final cleanUser = username.trim().toLowerCase();
    final email = cleanUser.contains('@') ? cleanUser : '$cleanUser@pharmacy.com';
    await db.insert('app_user', {
      'email': email,
      'password_hash': password.trim(),
      'full_name': fullName.trim(),
      'role': 'PHARMACIST',
    });
  }

  // 12. منح أو سحب صلاحية المشتريات للصيدلي
  Future togglePurchasePermission(int userId, bool grant, int ownerId) async {
    final db = await DatabaseHelper.instance.database;
    if (grant) {
      await db.insert('user_permission', {
        'user_id': userId,
        'permission': 'MANAGE_PURCHASES',
        'granted_by': ownerId,
      });
    } else {
      await db.delete(
        'user_permission',
        where: "user_id = ? AND permission = 'MANAGE_PURCHASES'",
        whereArgs: [userId],
      );
    }
  }

  // 13. تحديث إعداد من إعدادات السياسات
  Future updateSetting(String key, String value, int ownerId) async {
    final db = await DatabaseHelper.instance.database;
    await db.update(
      'setting',
      {'value': value.trim(), 'updated_by': ownerId},
      where: 'setting_key = ?',
      whereArgs: [key],
    );
  }

  // 14. مزامنة ملخص الصيدلية من SQLite إلى Firebase تلقائياً
  Future syncAllToFirebase() async {
    try {
      final db = await DatabaseHelper.instance.database;

      final todayRes = await db.rawQuery('''
        SELECT COALESCE(SUM(total), 0) AS tot
        FROM sale_invoice
        WHERE status = 'COMPLETED' AND date(completed_at) = date('now', 'localtime')
      ''');
      final double todaySales = ((todayRes.first['tot'] as num).toInt()) / 100.0;

      final monthRes = await db.rawQuery('''
        SELECT COALESCE(SUM(total), 0) AS tot
        FROM sale_invoice
        WHERE status = 'COMPLETED' AND strftime('%Y-%m', completed_at) = strftime('%Y-%m', 'now', 'localtime')
      ''');
      final double monthSales = ((monthRes.first['tot'] as num).toInt()) / 100.0;

      final profitRes = await db.rawQuery('''
        SELECT COALESCE(SUM(slb.qty * (sl.unit_price - slb.unit_cost)), 0) AS profit
        FROM sale_line_batch slb
        JOIN sale_line sl ON slb.sale_line_id = sl.sale_line_id
        JOIN sale_invoice si ON sl.invoice_id = si.invoice_id
        WHERE si.status = 'COMPLETED' AND strftime('%Y-%m', si.completed_at) = strftime('%Y-%m', 'now', 'localtime')
      ''');
      final double monthProfit = ((profitRes.first['profit'] as num).toInt()) / 100.0;

      final retRes = await db.rawQuery('''
        SELECT COALESCE(SUM(refund_total), 0) AS tot
        FROM sale_return
        WHERE date(created_at) = date('now', 'localtime')
      ''');
      final double todayReturns = ((retRes.first['tot'] as num).toInt()) / 100.0;

      final shiftRes = await db.rawQuery("SELECT COUNT(*) AS cnt FROM shift WHERE status = 'OPEN'");
      final int openShifts = (shiftRes.first['cnt'] as num).toInt();

      final creditRes = await db.rawQuery('SELECT COALESCE(SUM(balance), 0) AS bal FROM customer');
      final double creditReceivables = ((creditRes.first['bal'] as num).toInt()) / 100.0;

      await FirebaseSyncService.instance.pushDashboardSnapshot(
        todaySales: todaySales,
        monthSales: monthSales,
        monthNetProfit: monthProfit,
        todayReturns: todayReturns,
        openShiftsCount: openShifts,
        creditReceivables: creditReceivables,
      );
    } catch (_) {}
  }
}