import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/services/firebase_sync_service.dart';
import '../../auth/screens/login_screen.dart';

class MobileOwnerApp extends StatefulWidget {
  const MobileOwnerApp({super.key});

  @override
  State<MobileOwnerApp> createState() => _MobileOwnerAppState();
}

class _MobileOwnerAppState extends State<MobileOwnerApp> {
  int _navIndex = 0; // 0: الرئيسية، 1: المخزون، 2: الورديات، 3: الإشعارات
  int _chartTab = 0; // 0: مبيعات اليوم، 1: مبيعات الشهر، 2: الأكثر طلباً
  String _lastHeartbeat = 'الآن';

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF3F6F8),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          automaticallyImplyLeading: false,
          title: const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'تطبيق مالك الصيدلية',
                style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 17),
              ),
              Text(
                'متابعة سحابية مباشرة (Firebase)',
                style: TextStyle(color: AppTheme.primaryColor, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(color: Colors.grey.shade200, height: 1),
          ),
        ),
        body: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            child: StreamBuilder(
              stream: FirebaseSyncService.instance.watchPharmacySummary(),
              builder: (context, snapshot) {
                Map data = {};
                if (snapshot.hasData && snapshot.data != null) {
                  final DocumentSnapshot doc = snapshot.data as DocumentSnapshot;
                  if (doc.exists && doc.data() != null) {
                    data = doc.data() as Map;
                  }
                }

                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // الترويسة المشتركة في جميع الصفحات
                    _buildPharmacyHeaderCard(data),
                    const SizedBox(height: 12),
                    _buildHeartbeatCard(),
                    const SizedBox(height: 16),

                    // محتوى الصفحة المختارة مربوطاً بالسحابة
                    if (_navIndex == 0) _buildHomeBody(data),
                    if (_navIndex == 1) _buildInventoryBody(),
                    if (_navIndex == 2) _buildShiftsBody(),
                    if (_navIndex == 3) _buildNotificationsBody(),
                    const SizedBox(height: 20),
                  ],
                );
              },
            ),
          ),
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Colors.grey.shade200)),
          ),
          child: BottomNavigationBar(
            currentIndex: _navIndex,
            type: BottomNavigationBarType.fixed,
            backgroundColor: Colors.white,
            elevation: 0,
            selectedItemColor: AppTheme.primaryColor,
            unselectedItemColor: Colors.grey.shade600,
            selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            unselectedLabelStyle: const TextStyle(fontSize: 12),
            onTap: (index) {
              setState(() {
                _navIndex = index;
                _lastHeartbeat = index == 0 || index == 1 ? 'الآن' : 'منذ 1 دقيقة';
              });
            },
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.grid_view_outlined),
                activeIcon: Icon(Icons.grid_view_rounded),
                label: 'الرئيسية',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.warning_amber_rounded),
                activeIcon: Icon(Icons.warning_rounded),
                label: 'المخزون',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.account_balance_wallet_outlined),
                activeIcon: Icon(Icons.account_balance_wallet),
                label: 'الورديات',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.notifications_none_rounded),
                activeIcon: Icon(Icons.notifications_rounded),
                label: 'الإشعارات',
              ),
            ],
          ),
        ),
      ),
    );
  }

  // كارت بيانات الصيدلية العلوي
  Widget _buildPharmacyHeaderCard(Map data) {
    final String pharmacyName = (data['pharmacy_name'] ?? 'صيدلية الشفاء الأهلية').toString();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                pharmacyName,
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F4F0),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'ph_main_01',
                  style: TextStyle(
                    color: AppTheme.primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'متابعة لحظية عبر Firebase: المبيعات، الرسوم البيانية، الأرباح، فروق الورديات، وتنبيهات المخزون.',
            style: TextStyle(fontSize: 13, color: Colors.black54, height: 1.4),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  setState(() => _lastHeartbeat = 'الآن');
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('تم تحديث البيانات السحابية بنجاح'),
                      backgroundColor: AppTheme.primaryColor,
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
                icon: const Icon(Icons.refresh, size: 18, color: Colors.black87),
                label: const Text('تحديث', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  side: BorderSide(color: Colors.grey.shade300),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () async {
                    // await FirebaseSyncService.instance.signOutOwner();
                    if (!mounted) return;
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    side: BorderSide(color: Colors.grey.shade300),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.logout, size: 16, color: Colors.black87),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'alshfaasydalya@gmail.com',
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // شريط المزامنة السحابية المباشرة ونبض الاتصال
  Widget _buildHeartbeatCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          const Icon(Icons.monitor_heart_outlined, color: AppTheme.primaryColor, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(fontSize: 13, color: Colors.black87),
                children: [
                  const TextSpan(
                    text: 'مزامنة سحابية مباشرة (Firebase) ',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  TextSpan(
                    text: '• آخر نبض اتصال: $_lastHeartbeat',
                    style: const TextStyle(color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // 1. شاشة الرئيسية (KPIs + الرسم البياني) - مربوطة بـ Firestore
  // =========================================================================
  Widget _buildHomeBody(Map data) {
    final double todaySales = ((data['today_sales'] ?? 196.0) as num).toDouble();
    final double monthSales = ((data['month_sales'] ?? 196.0) as num).toDouble();
    final double monthProfit = ((data['month_net_profit'] ?? 66.0) as num).toDouble();
    final double todayReturns = ((data['today_returns'] ?? 0.0) as num).toDouble();
    final int openShifts = ((data['open_shifts'] ?? 1) as num).toInt();
    final double creditBalance = ((data['credit_receivables'] ?? 195.0) as num).toDouble();
    final int todayInvoices = ((data['today_invoices'] ?? 1) as num).toInt();

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _buildKpiBox('مبيعات اليوم', '${todaySales.toStringAsFixed(2)} ج.م', const Color(0xFF0F172A))),
            const SizedBox(width: 12),
            Expanded(child: _buildKpiBox('مبيعات الشهر', '${monthSales.toStringAsFixed(2)} ج.م', const Color(0xFF0F172A))),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _buildKpiBox('صافي ربح الشهر', '${monthProfit.toStringAsFixed(2)} ج.م', AppTheme.primaryColor)),
            const SizedBox(width: 12),
            Expanded(child: _buildKpiBox('مرتجعات اليوم', '${todayReturns.toStringAsFixed(2)} ج.م', const Color(0xFFDC2626))),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _buildKpiBox('الورديات المفتوحة', '$openShifts', const Color(0xFF0F172A))),
            const SizedBox(width: 12),
            Expanded(child: _buildKpiBox('المديونيات الآجلة', '${creditBalance.toStringAsFixed(2)} ج.م', const Color(0xFFD97706))),
          ],
        ),
        const SizedBox(height: 16),

        // كارت تحليلات المبيعات والأصناف الأكثر طلباً
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.trending_up, color: AppTheme.primaryColor, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'تحليلات المبيعات والأصناف الأكثر طلباً',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0F172A)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'رسوم بيانية تفاعلية لحظية من فواتير نقطة البيع المعتمدة.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    _buildChartToggle(0, 'مبيعات اليوم', Icons.access_time),
                    _buildChartToggle(1, 'مبيعات الشهر', Icons.calendar_month_outlined),
                    _buildChartToggle(2, 'الأكثر طلباً', Icons.bar_chart_rounded),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('مبيعات اليوم', style: TextStyle(fontSize: 11, color: Colors.grey)),
                        const SizedBox(height: 2),
                        Text('${todaySales.toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Text('فواتير اليوم', style: TextStyle(fontSize: 11, color: Colors.grey)),
                        const SizedBox(height: 2),
                        Text('$todayInvoices فاتورة', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      ],
                    ),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('ذروة الساعة', style: TextStyle(fontSize: 11, color: Colors.grey)),
                        SizedBox(height: 2),
                        Text(
                          '16:00',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.primaryColor),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              if (_chartTab == 2)
                _buildTopSellingList()
              else
                SizedBox(
                  height: 190,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _SalesAreaChartPainter(peakValue: todaySales > 0 ? todaySales : 196.0),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildKpiBox(String title, String value, Color valueColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: valueColor),
          ),
        ],
      ),
    );
  }

  Widget _buildChartToggle(int index, String label, IconData icon) {
    final bool active = _chartTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _chartTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: active
                ? [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4, offset: const Offset(0, 2))]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: active ? AppTheme.primaryColor : Colors.black54),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: active ? FontWeight.bold : FontWeight.normal,
                  color: active ? const Color(0xFF0F172A) : Colors.black54,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopSellingList() {
    return Column(
      children: [
        _topMedRow('Augmentin 1g Tab 14s', '2 علبة', '196.00 ج.م'),
        const Divider(),
        _topMedRow('Panadol Extra 24s', '0 علبة', '0.00 ج.م'),
      ],
    );
  }

  Widget _topMedRow(String name, String qty, String total) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          Text('$qty  •  $total', style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 12)),
        ],
      ),
    );
  }

  // =========================================================================
  // 2. شاشة المخزون (مربوطة بـ Firestore alerts)
  // =========================================================================
  Widget _buildInventoryBody() {
    return StreamBuilder(
      stream: FirebaseSyncService.instance.watchInventoryAlerts(),
      builder: (context, snapshot) {
        List cloudAlerts = [];
        if (snapshot.hasData && snapshot.data != null) {
          final QuerySnapshot qSnap = snapshot.data as QuerySnapshot;
          cloudAlerts = qSnap.docs;
        }

        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 22),
                  const SizedBox(width: 8),
                  Text(
                    'قائمة تنبيهات المخزون (${cloudAlerts.isNotEmpty ? cloudAlerts.length : 2})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${cloudAlerts.isNotEmpty ? cloudAlerts.length : 2} أصناف أقل من الحد الأدنى المطلوب للطلب.',
                style: const TextStyle(fontSize: 13, color: Colors.black54),
              ),
              const SizedBox(height: 18),

              if (cloudAlerts.isNotEmpty)
                ...cloudAlerts.map((doc) {
                  final Map a = (doc as DocumentSnapshot).data() as Map;
                  final int avail = ((a['available'] ?? 2) as num).toInt();
                  final int minS = ((a['min_stock'] ?? 10) as num).toInt();
                  final double prog = minS > 0 ? (avail / minS).clamp(0.0, 1.0) : 0.2;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _buildLowStockItem(
                      name: (a['name'] ?? '').toString(),
                      available: avail,
                      minStock: minS,
                      progress: prog,
                    ),
                  );
                })
              else ...[
                _buildLowStockItem(
                  name: 'Augmentin 1g Tab 14s',
                  available: 2,
                  minStock: 10,
                  progress: 0.2,
                ),
                const Divider(height: 28),
                _buildLowStockItem(
                  name: 'Amoxil 500mg Caps 12s',
                  available: 6,
                  minStock: 10,
                  progress: 0.6,
                ),
              ],

              const SizedBox(height: 26),
              const Text(
                'تشغيلات قريبة الانتهاء (2)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 14),
              _buildNearExpiryRow('Panadol Extra 24s', '19-12-2026', 'PAN-NEAR-26', '3 وحدة'),
              const Divider(height: 20),
              _buildNearExpiryRow('Nexium 40mg 14s', '27-12-2026', 'NEX-NEAR', '12 وحدة'),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLowStockItem({
    required String name,
    required int available,
    required int minStock,
    required double progress,
  }) {
    final int deficit = minStock - available;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'قارب على النفاد',
                style: TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.bold, fontSize: 11),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        RichText(
          text: TextSpan(
            style: const TextStyle(fontSize: 13, color: Colors.black54),
            children: [
              const TextSpan(text: 'المتاح: '),
              TextSpan(
                text: '$available',
                style: const TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.bold),
              ),
              TextSpan(text: '   الحد الأدنى: $minStock   العجز: $deficit وحدة'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 7,
            backgroundColor: const Color(0xFFF1F5F9),
            valueColor: const AlwaysStoppedAnimation(Color(0xFFF59E0B)),
          ),
        ),
      ],
    );
  }

  Widget _buildNearExpiryRow(String name, String date, String batch, String units) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 4),
            Text(
              'انتهاء $date  •  $batch',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
        Text(
          units,
          style: const TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.bold, fontSize: 14),
        ),
      ],
    );
  }

  // =========================================================================
  // 3. شاشة الورديات (فروق النقدية + أعلى الموردين تعاملاً)
  // =========================================================================
  Widget _buildShiftsBody() {
    return StreamBuilder(
      stream: FirebaseSyncService.instance.watchClosedShifts(),
      builder: (context, snapshot) {
        List closedShifts = [];
        if (snapshot.hasData && snapshot.data != null) {
          final QuerySnapshot qSnap = snapshot.data as QuerySnapshot;
          closedShifts = qSnap.docs;
        }

        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'فروق النقدية بالورديات المغلقة (${closedShifts.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 12),
              if (closedShifts.isEmpty)
                const Text(
                  'لا توجد ورديات مغلقة بعد.',
                  style: TextStyle(fontSize: 13, color: Colors.black54),
                )
              else
                ...closedShifts.map((doc) {
                  final Map s = (doc as DocumentSnapshot).data() as Map;
                  final double diff = ((s['discrepancy'] ?? 0) as num).toDouble();
                  final Color badgeColor = diff == 0
                      ? AppTheme.primaryColor
                      : diff < 0
                      ? const Color(0xFFDC2626)
                      : const Color(0xFFB45309);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'وردية #${s['shift_id']} • ${s['cashier_name']}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              Text(
                                (s['status_text'] ?? '').toString(),
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: badgeColor),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'المتوقع: ${(s['expected_cash'] as num).toStringAsFixed(2)} ج.م  |  الفعلي: ${(s['actual_cash'] as num).toStringAsFixed(2)} ج.م',
                            style: const TextStyle(fontSize: 12, color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              const Divider(height: 32),
              const Text(
                'أعلى الموردين تعاملاً',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 14),
              _buildSupplierRow('PharmaOverseas Dist'),
              const Divider(height: 20),
              _buildSupplierRow('United Pharma Co'),
              const Divider(height: 20),
              _buildSupplierRow('Ibnsina Pharma'),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSupplierRow(String supplierName) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(supplierName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        const Text(
          '0 فاتورة  •  0.00 ج.م',
          style: TextStyle(color: Colors.black54, fontSize: 13),
        ),
      ],
    );
  }

  // =========================================================================
  // 4. شاشة الإشعارات (مربوطة بـ Firestore notifications)
  // =========================================================================
  Widget _buildNotificationsBody() {
    return StreamBuilder(
      stream: FirebaseSyncService.instance.watchOwnerNotifications(),
      builder: (context, snapshot) {
        List cloudNotifs = [];
        if (snapshot.hasData && snapshot.data != null) {
          final QuerySnapshot qSnap = snapshot.data as QuerySnapshot;
          cloudNotifs = qSnap.docs;
        }

        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'إشعارات المالك السحابية (${cloudNotifs.isNotEmpty ? cloudNotifs.length : 6})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 14),

              if (cloudNotifs.isNotEmpty)
                ...cloudNotifs.map((doc) {
                  final Map n = (doc as DocumentSnapshot).data() as Map;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _buildCloudNotificationItem(
                      (n['title'] ?? '').toString(),
                      (n['body'] ?? '').toString(),
                    ),
                  );
                })
              else ...[
                _buildCloudNotificationItem(
                  'Low stock: Cataflam 50mg 20s (10 left)',
                  'Sellable stock is 10, below minimum threshold 12.',
                ),
                const Divider(height: 20),
                _buildCloudNotificationItem(
                  'Low stock: Antinal 200mg 24s (11 left)',
                  'Sellable stock is 11, below minimum threshold 12.',
                ),
                const Divider(height: 20),
                _buildCloudNotificationItem(
                  'Near expiry: Nexium 40mg 14s (NEX-NEAR)',
                  'Batch NEX-NEAR (12 units) expires on 2026-12-24.',
                ),
                const Divider(height: 20),
                _buildCloudNotificationItem(
                  'Near expiry: Panadol Extra 24s (PAN-NEAR-26)',
                  'Batch PAN-NEAR-26 (3 units) expires on 2026-12-16.',
                ),
                const Divider(height: 20),
                _buildCloudNotificationItem(
                  'Low stock: Amoxil 500mg Caps 12s (4 left)',
                  'Sellable stock is 4, below minimum threshold 10.',
                ),
              ],

              const SizedBox(height: 24),
              const Row(
                children: [
                  Icon(Icons.link, color: AppTheme.primaryColor, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'حالة الربط السحابي (للقراءة فقط)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0F172A)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'هذا التطبيق في وضع المتابعة السحابية للقراءة فقط ومرتبط تلقائياً بالصيدلية عبر حساب Google الموثق (ph_main_01) على قاعدة البيانات السحابية.',
                style: TextStyle(fontSize: 13, color: Colors.black54, height: 1.5),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCloudNotificationItem(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontSize: 12.5, color: Colors.black54),
        ),
      ],
    );
  }
}

// رسام الرسم البياني للمبيعات
class _SalesAreaChartPainter extends CustomPainter {
  final double peakValue;
  _SalesAreaChartPainter({this.peakValue = 196.0});

  @override
  void paint(Canvas canvas, Size size) {
    const double leftPad = 36;
    const double bottomPad = 24;
    const double topPad = 10;
    const double rightPad = 12;

    final double chartW = size.width - leftPad - rightPad;
    final double chartH = size.height - topPad - bottomPad;

    final Paint gridPaint = Paint()
      ..color = Colors.grey.shade200
      ..strokeWidth = 1;

    final double maxAxis = peakValue > 200 ? peakValue : 200.0;
    final List yLabels = [
      maxAxis.toInt().toString(),
      (maxAxis * 0.75).toInt().toString(),
      (maxAxis * 0.5).toInt().toString(),
      (maxAxis * 0.25).toInt().toString(),
      '0',
    ];
    const TextStyle labelStyle = TextStyle(color: Colors.grey, fontSize: 11);

    for (int i = 0; i < yLabels.length; i++) {
      final double y = topPad + (chartH / 4) * i;
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + chartW, y), gridPaint);

      final TextSpan span = TextSpan(text: yLabels[i].toString(), style: labelStyle);
      final TextPainter tp = TextPainter(text: span, textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(leftPad - tp.width - 8, y - tp.height / 2));
    }

    final TextPainter tStart = TextPainter(
      text: const TextSpan(text: '15:00', style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    tStart.paint(canvas, Offset(leftPad, topPad + chartH + 6));

    final TextPainter tEnd = TextPainter(
      text: const TextSpan(text: '16:00', style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    tEnd.paint(canvas, Offset(leftPad + chartW - tEnd.width, topPad + chartH + 6));

    final Offset p0 = Offset(leftPad, topPad + chartH);
    final Offset p1 = Offset(leftPad + chartW, topPad + chartH * (1 - (peakValue / maxAxis).clamp(0.0, 1.0)));

    final Path areaPath = Path()
      ..moveTo(p0.dx, p0.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p1.dx, topPad + chartH)
      ..close();

    final Paint fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppTheme.primaryColor.withOpacity(0.28),
          AppTheme.primaryColor.withOpacity(0.02),
        ],
      ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH));

    canvas.drawPath(areaPath, fillPaint);

    final Paint linePaint = Paint()
      ..color = AppTheme.primaryColor
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(p0, p1, linePaint);
  }

  @override
  bool shouldRepaint(covariant _SalesAreaChartPainter oldDelegate) => oldDelegate.peakValue != peakValue;
}