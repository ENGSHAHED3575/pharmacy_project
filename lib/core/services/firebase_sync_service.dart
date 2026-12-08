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

  // 4. دفع (رفع) ملخص البيانات من الديسكتوب إلى السحابة ليراها تطبيق الموبايل فوراً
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
}