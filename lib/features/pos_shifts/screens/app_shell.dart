import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/database/pharmacy_repository.dart';
import '../../auth/screens/login_screen.dart';
import 'pos_tab.dart';
import '../../returns_reconcile/screens/shifts_returns_tab.dart';
import '../../inventory_purchases/screens/inventory_purchases_tab.dart';
import '../../admin_mobile/screens/owner_admin_tab.dart';

class AppShell extends StatefulWidget {
  final int userId;
  final String userRole; // 'OWNER' أو 'PHARMACIST'
  final String fullName;

  const AppShell({
    super.key,
    this.userId = 1,
    required this.userRole,
    required this.fullName,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tabIndex = 0;
  Map<String, dynamic>? _activeShift;

  bool get isOwner => widget.userRole == 'OWNER';

  @override
  void initState() {
    super.initState();
    _refreshActiveShift();
  }

  Future<void> _refreshActiveShift() async {
    final shift = await PharmacyRepository.instance.getActiveShiftDetails();
    if (mounted) {
      setState(() => _activeShift = shift);
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<String> tabTitles = [
      'نقطة البيع والكاشير',
      'الورديات والمرتجعات والعملاء',
      'المخزون والمشتريات',
      if (isOwner) 'إدارة المالك والتدقيق',
    ];

    final List<IconData> tabIcons = [
      Icons.shopping_cart_outlined,
      Icons.access_time,
      Icons.inventory_2_outlined,
      if (isOwner) Icons.admin_panel_settings_outlined,
    ];

    final int shiftNo = (_activeShift?['shift_id'] as num?)?.toInt() ?? 1;
    final String cashierName = (_activeShift?['cashier_name'] ?? widget.fullName).toString();
    final double floatEgp = (((_activeShift?['initial_float'] as num?)?.toInt() ?? 100000) / 100.0);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF3F6F8),
        body: Column(
          children: [
            // الشريط العلوي (Header)
            Container(
              margin: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text('صيدلية الشفاء الأهلية',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const Text('  /  ', style: TextStyle(color: Colors.grey)),
                            Text(widget.fullName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: isOwner ? const Color(0xFFE6F4F0) : const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isOwner ? 'المالك (صلاحيات كاملة)' : 'صيدلي / كاشير',
                                style: TextStyle(
                                  color: isOwner ? AppTheme.primaryColor : const Color(0xFF1D4ED8),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isOwner
                              ? 'الوردية: #$shiftNo مفتوحة • المسؤول: $cashierName (عهدة ${floatEgp.toStringAsFixed(2)} ج.م)  •  مزامنة تلقائية نشطة'
                              : 'الوردية: #$shiftNo مفتوحة • الكاشير الحالي: $cashierName (عهدة ${floatEgp.toStringAsFixed(2)} ج.م)',
                          style: const TextStyle(fontSize: 12, color: Colors.black87),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      _badge(Icons.wifi, 'متصل بالإنترنت', Colors.grey.shade100, Colors.black87),
                      if (isOwner) ...[
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () async {
                            await PharmacyRepository.instance.syncAllToFirebase();
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('تمت المزامنة السحابية مع تطبيق المالك بنجاح.'),
                                backgroundColor: AppTheme.primaryColor,
                              ),
                            );
                          },
                          child: _badge(Icons.cloud_sync, 'مزامنة الآن', AppTheme.primaryColor, Colors.white),
                        ),
                      ],
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(builder: (_) => const LoginScreen()),
                          );
                        },
                        icon: const Icon(Icons.logout, size: 16),
                        label: const Text('تسجيل الخروج'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // شريط التبويبات
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
              child: Row(
                children: List.generate(tabTitles.length, (i) {
                  final active = _tabIndex == i;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: InkWell(
                      onTap: () {
                        setState(() => _tabIndex = i);
                        _refreshActiveShift();
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: active ? Colors.white : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: active ? Colors.grey.shade300 : Colors.transparent),
                        ),
                        child: Row(
                          children: [
                            Icon(tabIcons[i], size: 18, color: active ? Colors.black87 : Colors.grey.shade600),
                            const SizedBox(width: 8),
                            Text(
                              tabTitles[i],
                              style: TextStyle(
                                fontWeight: active ? FontWeight.bold : FontWeight.normal,
                                color: active ? Colors.black87 : Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),

            // محتوى التبويب النشط
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                child: _buildBody(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(IconData icon, String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(text, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_tabIndex == 0) return PosTab(isOwner: isOwner);
    if (_tabIndex == 1) {
      return ShiftsReturnsTab(
        currentUserId: widget.userId,
        currentUserName: widget.fullName,
        isOwner: isOwner,
      );
    }
    if (_tabIndex == 2) return InventoryPurchasesTab(isOwner: isOwner);
    return const OwnerAdminTab();
  }
}