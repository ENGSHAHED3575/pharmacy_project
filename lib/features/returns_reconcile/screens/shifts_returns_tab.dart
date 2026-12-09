import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/database/pharmacy_repository.dart';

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
  bool _isLoading = true;
  Map? _activeShift;
  List _shiftsHistory = [];
  Timer? _clockTimer;

  final TextEditingController _invoiceSearchCtrl = TextEditingController();
  bool _isSearchingInvoice = false;
  Map? _foundInvoiceData;
  String? _returnSearchError;

  @override
  void initState() {
    super.initState();
    _loadShiftsData();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _invoiceSearchCtrl.dispose();
    super.dispose();
  }

  Future _loadShiftsData() async {
    setState(() => _isLoading = true);
    try {
      final active = await PharmacyRepository.instance.getActiveShiftDetails();
      final history = await PharmacyRepository.instance.getAllShiftsHistory();
      if (mounted) {
        setState(() {
          _activeShift = active;
          _shiftsHistory = history;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تحميل البيانات: $e'), backgroundColor: AppTheme.errorColor),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future _searchInvoiceForReturn() async {
    final query = _invoiceSearchCtrl.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _isSearchingInvoice = true;
      _returnSearchError = null;
      _foundInvoiceData = null;
    });

    try {
      final res = await PharmacyRepository.instance.getInvoiceForReturn(query);
      if (mounted) {
        setState(() {
          _foundInvoiceData = res;
          if (res == null) {
            _returnSearchError = 'لم يتم العثور على فاتورة مكتملة بهذا الرقم.';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _returnSearchError = 'خطأ أثناء البحث: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isSearchingInvoice = false);
      }
    }
  }

  Future _showReturnItemDialog(Map invoice, Map line) async {
    final int soldQty = (line['qty'] as num).toInt();
    final int returnedQty = (line['already_returned_qty'] as num).toInt();
    final int availableToReturn = soldQty - returnedQty;

    if (availableToReturn <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم استرجاع كامل كمية هذا الصنف مسبقاً.'), backgroundColor: Colors.orange),
      );
      return;
    }

    int selectedQty = 1;
    bool isProcessing = false;
    final int unitPriceMinor = (line['unit_price'] as num).toInt();

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (ctx, setDialogState) {
            final double refundEgp = (selectedQty * unitPriceMinor) / 100.0;
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.assignment_return_rounded, color: AppTheme.errorColor, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'مرتجع: ${line['medicine_name']}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الكمية المباعة: $soldQty  •  المتاح للاسترجاع: $availableToReturn',
                    style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          onPressed: selectedQty > 1 ? () => setDialogState(() => selectedQty--) : null,
                          icon: const Icon(Icons.remove_circle_rounded, color: AppTheme.primaryColor, size: 28),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            '$selectedQty',
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                          ),
                        ),
                        IconButton(
                          onPressed: selectedQty < availableToReturn ? () => setDialogState(() => selectedQty++) : null,
                          icon: const Icon(Icons.add_circle_rounded, color: AppTheme.primaryColor, size: 28),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Text(
                      'المبلغ المسترد للعميل نقداً: ${refundEgp.toStringAsFixed(2)} ج.م',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.errorColor, fontSize: 14),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isProcessing ? null : () => Navigator.pop(ctx),
                  child: const Text('إلغاء'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.errorColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: isProcessing
                      ? null
                      : () async {
                    setDialogState(() => isProcessing = true);
                    try {
                      final returnNo = await PharmacyRepository.instance.processSaleReturn(
                        originalInvoiceId: (invoice['invoice_id'] as num).toInt(),
                        saleLineId: (line['sale_line_id'] as num).toInt(),
                        returnQty: selectedQty,
                        unitPriceMinor: unitPriceMinor,
                        userId: widget.currentUserId,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('تم تسجيل المرتجع بنجاح برقم: $returnNo'),
                            backgroundColor: const Color(0xFF059669),
                          ),
                        );
                        await _searchInvoiceForReturn();
                        await _loadShiftsData();
                      }
                    } catch (e) {
                      setDialogState(() => isProcessing = false);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('فشل تنفيذ المرتجع: $e'), backgroundColor: AppTheme.errorColor),
                        );
                      }
                    }
                  },
                  child: isProcessing
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('تأكيد المرتجع'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future _showOpenShiftDialog() async {
    final floatCtrl = TextEditingController(text: '1000.00');
    bool isSubmitting = false;

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text('فتح وردية جديدة', style: TextStyle(fontWeight: FontWeight.bold)),
            content: TextField(
              controller: floatCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'العهدة الافتتاحية بالدرج (ج.م)',
                prefixIcon: const Icon(Icons.payments_outlined),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: isSubmitting
                    ? null
                    : () async {
                  final val = double.tryParse(floatCtrl.text.trim()) ?? 0.0;
                  setDialogState(() => isSubmitting = true);
                  await PharmacyRepository.instance.openNewShift(
                    userId: widget.currentUserId,
                    initialFloatEgp: val,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _loadShiftsData();
                },
                child: const Text('بدء الوردية'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future _showCloseShiftDialog() async {
    if (_activeShift == null) return;
    final double initialFloat = ((_activeShift!['initial_float'] as num).toInt()) / 100.0;
    final double cashSales = ((_activeShift!['live_cash_sales'] as num).toInt()) / 100.0;
    final double expectedCash = initialFloat + cashSales;

    final actualCtrl = TextEditingController();
    bool isSubmitting = false;

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text('إغلاق وتصفية الوردية', style: TextStyle(fontWeight: FontWeight.bold)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _summaryRow('العهدة الافتتاحية:', '${initialFloat.toStringAsFixed(2)} ج.م'),
                const SizedBox(height: 6),
                _summaryRow('صافي المبيعات النقدية:', '${cashSales.toStringAsFixed(2)} ج.م'),
                const SizedBox(height: 14),
                TextField(
                  controller: actualCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'المبلغ الفعلي الموجود بالدرج (ج.م)',
                    hintText: 'أدخل المبلغ بعد الجرد الفعلي',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: isSubmitting
                    ? null
                    : () async {
                  final actual = double.tryParse(actualCtrl.text.trim());
                  if (actual == null) return;
                  setDialogState(() => isSubmitting = true);
                  try {
                    await PharmacyRepository.instance.closeActiveShift(actualCashEgp: actual);
                    if (ctx.mounted) Navigator.pop(ctx);
                    await _loadShiftsData();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم إغلاق الوردية بنجاح.'), backgroundColor: Color(0xFF059669)),
                      );
                    }
                  } catch (e) {
                    setDialogState(() => isSubmitting = false);
                  }
                },
                child: const Text('تأكيد الإغلاق'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWide = constraints.maxWidth >= 920;

        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // العمود الأيمن: قسم المرتجعات
              Expanded(
                flex: 3,
                child: SingleChildScrollView(
                  child: _buildReturnsSection(),
                ),
              ),
              const SizedBox(width: 20),
              // العمود الأيسر: الوردية الحالية + السجل
              Expanded(
                flex: 2,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildActiveShiftSection(),
                      const SizedBox(height: 18),
                      _buildShiftsHistorySection(),
                    ],
                  ),
                ),
              ),
            ],
          );
        }

        return RefreshIndicator(
          onRefresh: _loadShiftsData,
          child: ListView(
            children: [
              _buildReturnsSection(),
              const SizedBox(height: 18),
              _buildActiveShiftSection(),
              const SizedBox(height: 18),
              _buildShiftsHistorySection(),
            ],
          ),
        );
      },
    );
  }

  // ==================== 1. قسم مرتجعات المبيعات ====================
  Widget _buildReturnsSection() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: AppTheme.cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.assignment_return_rounded, color: AppTheme.errorColor, size: 22),
              ),
              const SizedBox(width: 12),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'مرتجعات المبيعات',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                  ),
                  Text(
                    'ابحث برقم الفاتورة لاسترجاع الأصناف وإعادتها للمخزون',
                    style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _invoiceSearchCtrl,
                  decoration: InputDecoration(
                    hintText: 'رقم الفاتورة (مثل INV-2026-0002 أو 1)',
                    hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                    prefixIcon: const Icon(Icons.receipt_long_rounded, color: AppTheme.textSecondary, size: 20),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                  onSubmitted: (_) => _searchInvoiceForReturn(),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _isSearchingInvoice ? null : _searchInvoiceForReturn,
                icon: _isSearchingInvoice
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.search_rounded, size: 19),
                label: const Text('بحث', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          if (_returnSearchError != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, color: AppTheme.errorColor, size: 18),
                  const SizedBox(width: 8),
                  Text(_returnSearchError!, style: const TextStyle(color: AppTheme.errorColor, fontWeight: FontWeight.w600, fontSize: 13)),
                ],
              ),
            ),
          ],
          if (_foundInvoiceData == null && _returnSearchError == null) ...[
            const SizedBox(height: 28),
            Center(
              child: Column(
                children: [
                  Icon(Icons.manage_search_rounded, size: 48, color: Colors.grey.shade300),
                  const SizedBox(height: 8),
                  const Text(
                    'أدخل رقم الفاتورة في الأعلى لعرض بنودها',
                    style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_foundInvoiceData != null) ...[
            const Divider(height: 28),
            Builder(
              builder: (context) {
                final invoice = Map.from(_foundInvoiceData!['invoice']);
                final List lines = _foundInvoiceData!['lines'] as List;
                final double totalEgp = ((invoice['total'] as num).toInt()) / 100.0;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'فاتورة رقم: ${invoice['invoice_no'] ?? '#${invoice['invoice_id']}'}',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark),
                          ),
                          Text(
                            'الإجمالي: ${totalEgp.toStringAsFixed(2)} ج.م',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...lines.map((rawLine) {
                      final line = Map.from(rawLine);
                      final int sold = (line['qty'] as num).toInt();
                      final int ret = (line['already_returned_qty'] as num).toInt();
                      final int rem = sold - ret;
                      final double price = ((line['unit_price'] as num).toInt()) / 100.0;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    line['medicine_name'].toString(),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.textPrimary),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'المباع: $sold  •  المسترجع: $ret  •  السعر: ${price.toStringAsFixed(2)} ج.م',
                                    style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: rem > 0 ? AppTheme.errorColor : Colors.grey.shade300,
                                foregroundColor: rem > 0 ? Colors.white : Colors.grey.shade600,
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: rem > 0 ? () => _showReturnItemDialog(invoice, line) : null,
                              icon: const Icon(Icons.undo_rounded, size: 16),
                              label: Text(rem > 0 ? 'استرجاع' : 'مُسترجع'),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  // ==================== 2. قسم الوردية الحالية ====================
  Widget _buildActiveShiftSection() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: AppTheme.cardDecoration,
      child: _activeShift == null
          ? Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.point_of_sale_rounded, size: 32, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 12),
          const Text(
            'لا توجد وردية مفتوحة حالياً',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
          ),
          const SizedBox(height: 4),
          const Text(
            'افتح وردية جديدة للبدء في تسجيل المبيعات والمرتجعات',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _showOpenShiftDialog,
              icon: const Icon(Icons.play_arrow_rounded, size: 20),
              label: const Text('فتح وردية جديدة', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      )
          : Builder(
        builder: (context) {
          final double initialFloat = ((_activeShift!['initial_float'] as num).toInt()) / 100.0;
          final double cashSales = ((_activeShift!['live_cash_sales'] as num).toInt()) / 100.0;
          final double expectedCash = initialFloat + cashSales;
          final openedAt = DateTime.tryParse(_activeShift!['opened_at']?.toString() ?? '');
          final elapsed = openedAt != null ? DateTime.now().difference(openedAt) : Duration.zero;
          final bool isExpired = elapsed.inHours >= 12;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(color: AppTheme.primaryLight, borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.account_balance_wallet_rounded, color: AppTheme.primaryColor, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'الوردية النشطة #${_activeShift!['shift_id']}',
                        style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isExpired ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      isExpired ? 'تجاوزت 12 ساعة!' : 'مفتوحة الآن',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isExpired ? AppTheme.errorColor : const Color(0xFF059669),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _summaryRow('الكاشير المسؤول:', '${_activeShift!['cashier_name']}'),
              const SizedBox(height: 6),
              _summaryRow(
                'وقت الفتح:',
                openedAt != null
                    ? '${openedAt.hour.toString().padLeft(2, '0')}:${openedAt.minute.toString().padLeft(2, '0')} (منذ ${elapsed.inHours} س و ${elapsed.inMinutes % 60} د)'
                    : '-',
              ),
              const Divider(height: 22),
              _summaryRow('العهدة الافتتاحية:', '${initialFloat.toStringAsFixed(2)} ج.م'),
              const SizedBox(height: 6),
              _summaryRow('صافي المبيعات النقدية:', '${cashSales.toStringAsFixed(2)} ج.م'),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: _summaryRow(
                  'النقدية المتوقعة بالدرج:',
                  '${expectedCash.toStringAsFixed(2)} ج.م',
                  isBold: true,
                  valueColor: AppTheme.primaryColor,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _showCloseShiftDialog,
                  icon: const Icon(Icons.lock_clock_rounded, size: 19),
                  label: const Text('إغلاق وتصفية الوردية', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ==================== 3. سجل الورديات السابقة ====================
  Widget _buildShiftsHistorySection() {
    final closedShifts = _shiftsHistory.where((s) => s['status'] == 'CLOSED').toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: AppTheme.cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.history_rounded, color: AppTheme.textSecondary, size: 20),
              SizedBox(width: 8),
              Text(
                'سجل الورديات السابقة',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (closedShifts.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text('لا توجد ورديات مغلقة بعد', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
              ),
            )
          else
            ...closedShifts.map((s) {
              final double expected = ((s['expected_cash'] ?? 0) as num).toInt() / 100.0;
              final double actual = ((s['actual_cash'] ?? 0) as num).toInt() / 100.0;
              final double diff = ((s['discrepancy'] ?? 0) as num).toInt() / 100.0;
              final bool isExact = diff == 0;
              final bool isShort = diff < 0;

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'وردية #${s['shift_id']} • ${s['cashier_name']}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AppTheme.textPrimary),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'المتوقع: ${expected.toStringAsFixed(2)} ج.م  |  الفعلي: ${actual.toStringAsFixed(2)} ج.م',
                          style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isExact
                            ? const Color(0xFFECFDF5)
                            : (isShort ? const Color(0xFFFEF2F2) : const Color(0xFFFFFBEB)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isExact ? 'مطابق' : (diff > 0 ? '+${diff.toStringAsFixed(2)} ج.م' : '${diff.toStringAsFixed(2)} ج.م'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isExact
                              ? const Color(0xFF059669)
                              : (isShort ? AppTheme.errorColor : const Color(0xFFD97706)),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool isBold = false, Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 13, color: AppTheme.textSecondary, fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 14.5 : 13.5,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: valueColor ?? AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}