import 'package:cloud_firestore/cloud_firestore.dart';

class FirebaseSyncService {
  static final FirebaseSyncService instance = FirebaseSyncService._init();
  FirebaseSyncService._init();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const String pharmacyId = 'ph_main_01';

  // 1. الاستماع اللحظي (Stream) لملخص الصيدلية ومؤشرات الأداء (KPIs)
  Stream watchPharmacySummary() {
    return _firestore
        .collection('pharmacies')
        .doc(pharmacyId)
        .snapshots();
  }

  // 2. الاستماع اللحظي لتنبيهات المخزون والنواقص والصلاحية
  Stream watchInventoryAlerts() {
    return _firestore
        .collection('pharmacies')
        .doc(pharmacyId)
        .collection('alerts')
        .orderBy('created_at', descending: true)
        .snapshots();
  }

  // 3. الاستماع اللحظي للإشعارات السحابية للمالك
  Stream watchOwnerNotifications() {
    return _firestore
        .collection('pharmacies')
        .doc(pharmacyId)
        .collection('notifications')
        .orderBy('created_at', descending: true)
        .limit(20)
        .snapshots();
  }

  // 4. الاستماع اللحظي لتقارير الورديات المغلقة للمالك
  Stream watchClosedShifts() {
    return _firestore
        .collection('pharmacies')
        .doc(pharmacyId)
        .collection('closed_shifts')
        .orderBy('closed_at', descending: true)
        .limit(20)
        .snapshots();
  }

  // 5. دفع (رفع) ملخص البيانات من الديسكتوب إلى السحابة ليراها تطبيق الموبايل فوراً
  Future pushDashboardSnapshot({
    required double todaySales,
    required double monthSales,
    required double monthNetProfit,
    required double todayReturns,
    required int openShiftsCount,
    required double creditReceivables,
  }) async {
    await _firestore.collection('pharmacies').doc(pharmacyId).set({
      'pharmacy_name': 'صيدلية الشفاء الأهلية',
      'today_sales': todaySales,
      'month_sales': monthSales,
      'month_net_profit': monthNetProfit,
      'today_returns': todayReturns,
      'open_shifts': openShiftsCount,
      'credit_receivables': creditReceivables,
      'last_heartbeat': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // 6. إرسال تقرير إغلاق الوردية وإشعار فوري للمدير عند قفل الشفت
  Future pushShiftClosureReport({
    required int shiftId,
    required String cashierName,
    required double initialFloat,
    required double cashSales,
    required double expectedCash,
    required double actualCash,
    required double discrepancy,
  }) async {
    final String statusText = discrepancy == 0
        ? 'مطابق تماماً (0.00 ج.م)'
        : discrepancy < 0
        ? 'عجز نقدي (${discrepancy.abs().toStringAsFixed(2)} ج.م)'
        : 'زيادة نقدية (+${discrepancy.toStringAsFixed(2)} ج.م)';

    await _firestore
        .collection('pharmacies')
        .doc(pharmacyId)
        .collection('closed_shifts')
        .add({
      'shift_id': shiftId,
      'cashier_name': cashierName,
      'initial_float': initialFloat,
      'cash_sales': cashSales,
      'expected_cash': expectedCash,
      'actual_cash': actualCash,
      'discrepancy': discrepancy,
      'status_text': statusText,
      'closed_at': FieldValue.serverTimestamp(),
    });

    await _firestore
        .collection('pharmacies')
        .doc(pharmacyId)
        .collection('notifications')
        .add({
      'type': 'SHIFT_CLOSED',
      'title': 'تقرير إغلاق وردية #$shiftId —$cashierName',
      'body':
      'المتوقع بالدرج: ${expectedCash.toStringAsFixed(2)} ج.م | الفعلي: ${actualCash.toStringAsFixed(2)} ج.م \vert{} النتيجة: $statusText',
      'created_at': FieldValue.serverTimestamp(),
    });
  }
}