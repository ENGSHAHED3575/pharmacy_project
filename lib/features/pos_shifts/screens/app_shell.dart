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
  Map? _activeShift;

  bool get isOwner => widget.userRole == 'OWNER';

  @override
  void initState() {
    super.initState();
    _refreshActiveShift();
  }

  Future _refreshActiveShift() async {
    final shift = await PharmacyRepository.instance.getActiveShiftDetails();
    if (mounted) {
      setState(() => _activeShift = shift);
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<String> tabTitles = [
      'نقطة البيع والكاشير',
      'الورديات والمرتجعات',
      'المخزون والمشتريات',
      if (isOwner) 'إدارة المالك والتدقيق',
    ];

    final List<IconData> tabIcons = [
      Icons.point_of_sale_rounded,
      Icons.account_balance_wallet_rounded,
      Icons.inventory_2_rounded,
      if (isOwner) Icons.admin_panel_settings_rounded,
    ];

    final int shiftNo = (_activeShift?['shift_id'] as num?)?.toInt() ?? 1;
    final String cashierName = (_activeShift?['cashier_name'] ?? widget.fullName).toString();
    final double floatEgp = (((_activeShift?['initial_float'] as num?)?.toInt() ?? 100000) / 100.0);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: Column(
          children: [
            // الشريط العلوي العصري مع اللوجو
            Container(
              margin: const EdgeInsets.fromLTRB(24, 16, 24, 10),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: AppTheme.cardDecoration,
              child: Row(
                children: [
                  const PharmacyLogoBadge(size: 48),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'صيدلية الشفاء الأهلية',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 17,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: isOwner ? AppTheme.primaryLight : const Color(0xFFE0F2FE),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isOwner ? Icons.verified_user_rounded : Icons.medical_services_rounded,
                                    size: 13,
                                    color: isOwner ? AppTheme.primaryColor : AppTheme.secondaryColor,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${widget.fullName} • ${isOwner ? 'المدير العام' : 'صيدلي'}',
                                    style: TextStyle(
                                      color: isOwner ? AppTheme.primaryColor : AppTheme.secondaryColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFF10B981),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _activeShift == null
                                  ? 'لا توجد وردية مفتوحة حالياً'
                                  : 'الوردية النشطة #$shiftNo  •  المسؤول: $cashierName  •  العهدة: ${floatEgp.toStringAsFixed(2)} ج.م',
                              style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      _statusChip(Icons.cloud_done_rounded, 'متصل بالسحابة', const Color(0xFFECFDF5), const Color(0xFF059669)),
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
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [AppTheme.primaryColor, AppTheme.primaryDark],
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.sync_rounded, size: 16, color: Colors.white),
                                SizedBox(width: 6),
                                Text('مزامنة الآن', style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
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
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.errorColor,
                          side: const BorderSide(color: Color(0xFFFECACA)),
                          backgroundColor: const Color(0xFFFEF2F2),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                        icon: const Icon(Icons.logout_rounded, size: 16),
                        label: const Text('خروج', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // شريط التبويبات العصري (Pill Navigation Bar)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0).withOpacity(0.75),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: List.generate(tabTitles.length, (i) {
                    final active = _tabIndex == i;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _tabIndex = i);
                          _refreshActiveShift();
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                          decoration: BoxDecoration(
                            color: active ? Colors.white : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: active
                                ? [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.06),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ]
                                : null,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                tabIcons[i],
                                size: 18,
                                color: active ? AppTheme.primaryColor : AppTheme.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                tabTitles[i],
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: active ? FontWeight.bold : FontWeight.w600,
                                  color: active ? AppTheme.textPrimary : AppTheme.textSecondary,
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
            ),

            // محتوى التبويب النشط
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                child: _buildBody(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(IconData icon, String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(text, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.bold)),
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