import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/database/pharmacy_repository.dart';
import '../../auth/screens/login_screen.dart';

class ShiftsReturnsTab extends StatefulWidget {
  final int currentUserId;
  final String currentUserName;
  final bool isOwner;

  const ShiftsReturnsTab({
    super.key,
    required this.currentUserId,
    required this.currentUserName,
    required this.isOwner,
  });

  @override
  State<ShiftsReturnsTab> createState() => _ShiftsReturnsTabState();
}

class _ShiftsReturnsTabState extends State<ShiftsReturnsTab> {
  Map? _activeShift;
  List _shiftsHistory = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadShiftsData();
  }

  Future _loadShiftsData() async {
    setState(() => _isLoading = true);
    final active = await PharmacyRepository.instance.getActiveShiftDetails();
    final history = await PharmacyRepository.instance.getAllShiftsHistory();
    if (mounted) {
      setState(() {
        _activeShift = active;
        _shiftsHistory = history;
        _isLoading = false;
      });
    }
  }

  Future _showCloseShiftDialog() async {
    if (_activeShift == null) return;

    final double initialFloat = ((_activeShift!['initial_float'] as num).toInt()) / 100.0;
    final double cashSales = ((_activeShift!['live_cash_sales'] as num).toInt()) / 100.0;
    final double expectedCash = initialFloat + cashSales;
    final String cashierName = _activeShift!['cashier_name'].toString();

    final actualCtrl = TextEditingController(text: expectedCash.toStringAsFixed(2));
    bool isSubmitting = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final double actualVal = double.tryParse(actualCtrl.text.trim()) ?? 0.0;
            final double diff = actualVal - expectedCash;

            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                title: const Row(
                  children: [
                    Icon(Icons.point_of_sale, color: AppTheme.primaryColor),
                    SizedBox(width: 8),
                    Text('إغلاق الوردية وجرد النقدية', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ],
                ),
                content: SizedBox(
                  width: 420,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('المسؤول عن الوردية: $cashierName',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          children: [
                            _summaryRow('العهدة الافتتاحية:', '${initialFloat.toStringAsFixed(2)} ج.م'),
                            const SizedBox(height: 6),
                            _summaryRow('المبيعات النقدية بالوردية:', '${cashSales.toStringAsFixed(2)} ج.م'),
                            const Divider(height: 16),
                            _summaryRow('إجمالي النقدية المتوقعة بالدرج:', '${expectedCash.toStringAsFixed(2)} ج.م', isBold: true),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text('النقدية الفعلية المعدودة بالدرج (ج.م):',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: actualCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        textDirection: TextDirection.ltr,
                        onChanged: (_) => setDialogState(() {}),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.payments_outlined),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: diff == 0
                              ? const Color(0xFFE6F4F0)
                              : diff < 0
                              ? const Color(0xFFFEF2F2)
                              : const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          diff == 0
                              ? 'الدرج مطابق تماماً (لا يوجد عجز أو زيادة)'
                              : diff < 0
                              ? 'تنبيه: يوجد عجز نقدي بقيمة ${diff.abs().toStringAsFixed(2)} ج.م'
                              : 'يوجد زيادة نقدية بقيمة +${diff.toStringAsFixed(2)} ج.م',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: diff == 0
                                ? AppTheme.primaryColor
                                : diff < 0
                                ? const Color(0xFFDC2626)
                                : const Color(0xFFB45309),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'سيتم إرسال هذا التقرير فوراً إلى تطبيق المدير، وتسجيل الخروج لفتح الوردية الجديدة.',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                    child: const Text('إلغاء'),
                  ),
                  ElevatedButton.icon(
                    onPressed: isSubmitting
                        ? null
                        : () async {
                      setDialogState(() => isSubmitting = true);
                      try {
                        await PharmacyRepository.instance.closeActiveShift(
                          actualCashEgp: actualVal,
                        );
                        if (!mounted) return;
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('تم إغلاق الوردية وإرسال التقرير للمدير. يرجى تسجيل دخول الكاشير الجديد.'),
                            backgroundColor: AppTheme.primaryColor,
                          ),
                        );
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(isShiftHandover: true),
                          ),
                        );
                      } catch (e) {
                        setDialogState(() => isSubmitting = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('خطأ: $e'), backgroundColor: Colors.red),
                        );
                      }
                    },
                    icon: const Icon(Icons.lock_clock, size: 18),
                    label: Text(isSubmitting ? 'جاري الإرسال...' : 'اعتماد الإغلاق وتسليم الشفت'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    actualCtrl.dispose();
  }

  Widget _summaryRow(String label, String val, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 13, fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
        Text(val, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: isBold ? AppTheme.primaryColor : Colors.black87)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final double initialFloat = _activeShift != null ? ((_activeShift!['initial_float'] as num).toInt()) / 100.0 : 0.0;
    final double cashSales = _activeShift != null ? ((_activeShift!['live_cash_sales'] as num).toInt()) / 100.0 : 0.0;
    final double expectedCash = initialFloat + cashSales;
    final int invoicesCount = _activeShift != null ? (_activeShift!['invoices_count'] as num).toInt() : 0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // القسم الأيمن: بطاقة الوردية الحالية
        Expanded(
          flex: 4,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _activeShift != null ? 'الوردية الحالية #${_activeShift!['shift_id']}' : 'لا توجد وردية مفتوحة',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE6F4F0),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'مفتوحة ونشطة',
                        style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _infoTile(Icons.person_outline, 'الصيدلي المسؤول عن الوردية',
                    _activeShift?['cashier_name']?.toString() ?? widget.currentUserName),
                const SizedBox(height: 12),
                _infoTile(Icons.account_balance_wallet_outlined, 'العهدة الافتتاحية',
                    '${initialFloat.toStringAsFixed(2)} ج.م'),
                const SizedBox(height: 12),
                _infoTile(Icons.point_of_sale_outlined, 'المبيعات النقدية بالوردية ($invoicesCount فاتورة)',
                    '${cashSales.toStringAsFixed(2)} ج.م'),
                const Divider(height: 28),
                _summaryRow('إجمالي النقدية المتوقعة في الدرج:', '${expectedCash.toStringAsFixed(2)} ج.م', isBold: true),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: _activeShift == null ? null : _showCloseShiftDialog,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.lock_clock, size: 18),
                  label: const Text('إغلاق الوردية وتسليم الشفت الجديد', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 20),

        // القسم الأيسر: سجل الورديات السابقة
        Expanded(
          flex: 6,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('سجل الورديات وجرد النقدية', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.grey.shade200))),
                  child: const Row(
                    children: [
                      Expanded(flex: 1, child: Text('#', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 3, child: Text('الصيدلي', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 2, child: Text('المتوقع', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 2, child: Text('الفعلي', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 3, child: Text('الحالة / الفرق', style: TextStyle(color: Colors.grey, fontSize: 12))),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    itemCount: _shiftsHistory.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.shade100),
                    itemBuilder: (context, i) {
                      final s = _shiftsHistory[i];
                      final bool isOpen = s['status'] == 'OPEN';
                      final double exp = ((s['expected_cash'] ?? s['initial_float']) as num).toInt() / 100.0;
                      final double act = ((s['actual_cash'] ?? 0) as num).toInt() / 100.0;
                      final double diff = ((s['discrepancy'] ?? 0) as num).toInt() / 100.0;

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        child: Row(
                          children: [
                            Expanded(flex: 1, child: Text('#${s['shift_id']}', style: const TextStyle(fontWeight: FontWeight.bold))),
                            Expanded(flex: 3, child: Text(s['cashier_name'].toString(), style: const TextStyle(fontWeight: FontWeight.w600))),
                            Expanded(flex: 2, child: Text(isOpen ? '—' : '${exp.toStringAsFixed(2)} ج.م')),
                            Expanded(flex: 2, child: Text(isOpen ? '—' : '${act.toStringAsFixed(2)} ج.م')),
                            Expanded(
                              flex: 3,
                              child: isOpen
                                  ? const Text('مفتوحة حالياً', style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 12))
                                  : Text(
                                diff == 0
                                    ? 'مطابق (0.00)'
                                    : diff < 0
                                    ? 'عجز (${diff.abs().toStringAsFixed(2)} ج.م)'
                                    : 'زيادة (+${diff.toStringAsFixed(2)} ج.م)',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: diff == 0
                                      ? AppTheme.primaryColor
                                      : diff < 0
                                      ? const Color(0xFFDC2626)
                                      : const Color(0xFFB45309),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _infoTile(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey.shade600),
        const SizedBox(width: 8),
        Text('$label: ', style: const TextStyle(fontSize: 13, color: Colors.black54)),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.left,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}