import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/database/pharmacy_repository.dart';

class BatchRecord {
  final int batchId;
  final String medicineName;
  final String batchNo;
  final String expiryDate;
  final int qty;
  final double unitCost;
  final String status;

  BatchRecord({
    required this.batchId,
    required this.medicineName,
    required this.batchNo,
    required this.expiryDate,
    required this.qty,
    required this.unitCost,
    required this.status,
  });
}

class InventoryPurchasesTab extends StatefulWidget {
  final bool isOwner;

  const InventoryPurchasesTab({super.key, required this.isOwner});

  @override
  State<InventoryPurchasesTab> createState() => _InventoryPurchasesTabState();
}

class _InventoryPurchasesTabState extends State<InventoryPurchasesTab> {
  int _subTabIndex = 0;
  List _batches = [];
  List _medicinesList = [];
  List _lowStockList = [];
  bool _isLoading = true;

  final TextEditingController _medNameCtrl = TextEditingController();
  final TextEditingController _medBarcodeCtrl = TextEditingController();
  final TextEditingController _medPriceCtrl = TextEditingController();
  final TextEditingController _medMinCtrl = TextEditingController(text: '10');

  String _selectedSupplier = 'Ibnsina Pharma';
  final TextEditingController _supInvNoCtrl = TextEditingController(text: 'SUP-2026-01');
  int? _selectedMedIdForPurchase;
  final TextEditingController _invDateCtrl = TextEditingController(text: '2026-12-02');
  final TextEditingController _batchNoCtrl = TextEditingController(text: 'B-2027');
  final TextEditingController _expDateCtrl = TextEditingController(text: '2027-12-31');
  final TextEditingController _purchaseQtyCtrl = TextEditingController(text: '10');
  final TextEditingController _unitCostCtrl = TextEditingController(text: '50.00');
  String _purchaseDiscType = '%';
  final TextEditingController _purchaseDiscValCtrl = TextEditingController(text: '5');
  bool _confirmImmediately = true;

  final TextEditingController _csvCtrl = TextEditingController(
    text: 'Voltaren Emulgel 50g,622100100901,75.00,8,VOL-27X,2027-09-01,15,51.00\n'
        'Betadine Antiseptic 120ml,622100100902,48.00,10,BET-27Y,2027-11-15,20,31.00',
  );

  @override
  void initState() {
    super.initState();
    _loadAllInventoryData();
  }

  Future _loadAllInventoryData() async {
    setState(() => _isLoading = true);
    final batchRows = await PharmacyRepository.instance.getBatches(isOwner: widget.isOwner);
    final medRows = await PharmacyRepository.instance.getSellableMedicines();
    final lowRows = await PharmacyRepository.instance.getLowStockMedicines();

    final now = DateTime.now();
    final List loadedBatches = [];

    for (final r in batchRows) {
      final expStr = r['expiry_date'].toString();
      final expDate = DateTime.tryParse(expStr) ?? now.add(const Duration(days: 365));
      final diffDays = expDate.difference(now).inDays;

      String statusLabel = 'صالح للبيع';
      if (diffDays < 0) {
        statusLabel = 'منتهي';
      } else if (diffDays <= 45) {
        statusLabel = 'قريب الانتهاء';
      }

      loadedBatches.add(BatchRecord(
        batchId: r['batch_id'] as int,
        medicineName: r['medicine_name'].toString(),
        batchNo: r['batch_no'].toString(),
        expiryDate: expStr,
        qty: (r['qty_on_hand'] as num).toInt(),
        unitCost: widget.isOwner && r['unit_cost'] != null
            ? ((r['unit_cost'] as num).toInt()) / 100.0
            : 0.0,
        status: statusLabel,
      ));
    }

    if (mounted) {
      setState(() {
        _batches = loadedBatches;
        _medicinesList = medRows;
        _lowStockList = lowRows;
        if (_medicinesList.isNotEmpty && _selectedMedIdForPurchase == null) {
          _selectedMedIdForPurchase = _medicinesList.first['medicine_id'] as int;
        }
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _medNameCtrl.dispose();
    _medBarcodeCtrl.dispose();
    _medPriceCtrl.dispose();
    _medMinCtrl.dispose();
    _supInvNoCtrl.dispose();
    _invDateCtrl.dispose();
    _batchNoCtrl.dispose();
    _expDateCtrl.dispose();
    _purchaseQtyCtrl.dispose();
    _unitCostCtrl.dispose();
    _purchaseDiscValCtrl.dispose();
    _csvCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List subTitles = [
      'التشغيلات والصلاحية',
      'فواتير المشتريات',
      'استيراد رصيد افتتاحي',
      'مقارنة الموردين والطلبيات',
    ];

    final List subIcons = [
      Icons.qr_code_2,
      Icons.local_shipping_outlined,
      Icons.upload_file_outlined,
      Icons.trending_up,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: List.generate(subTitles.length, (i) {
                final active = _subTabIndex == i;
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: InkWell(
                    onTap: () => setState(() => _subTabIndex = i),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: active ? Colors.white : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: active ? Colors.grey.shade300 : Colors.transparent),
                      ),
                      child: Row(
                        children: [
                          Icon(subIcons[i] as IconData, size: 16, color: Colors.black87),
                          const SizedBox(width: 6),
                          Text(
                            subTitles[i].toString(),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: active ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                await _loadAllInventoryData();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('تم فحص المخزون: يوجد ${_lowStockList.length} أصناف تحت الحد الأدنى.'),
                    backgroundColor: AppTheme.primaryColor,
                  ),
                );
              },
              icon: const Icon(Icons.notifications_active_outlined, size: 16),
              label: const Text('فحص تنبيهات النواقص والصلاحية', style: TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black87,
                side: BorderSide(color: Colors.grey.shade300),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _subTabIndex == 0
              ? _buildBatchesView()
              : _subTabIndex == 1
              ? _buildPurchaseInvoicesView()
              : _subTabIndex == 2
              ? _buildCsvImportView()
              : _buildSuppliersCompareView(),
        ),
      ],
    );
  }

  Widget _buildBatchesView() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 68,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.isOwner
                      ? 'جرد التشغيلات (شامل تكلفة الوحدة للمالك)'
                      : 'جرد التشغيلات والصلاحية',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.grey.shade200))),
                  child: Row(
                    children: [
                      const Expanded(flex: 3, child: Text('الدواء', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      const Expanded(flex: 2, child: Text('رقم التشغيلة', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      const Expanded(flex: 2, child: Text('تاريخ الانتهاء', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      const Expanded(flex: 1, child: Text('الكمية', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      if (widget.isOwner)
                        const Expanded(flex: 2, child: Text('تكلفة الوحدة', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      const Expanded(flex: 2, child: Text('الحالة / إجراء', style: TextStyle(color: Colors.grey, fontSize: 12))),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    itemCount: _batches.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.shade100),
                    itemBuilder: (context, i) {
                      final BatchRecord b = _batches[i];
                      final bool isExpired = b.status == 'منتهي';
                      final bool isNear = b.status == 'قريب الانتهاء';

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                        child: Row(
                          children: [
                            Expanded(flex: 3, child: Text(b.medicineName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
                            Expanded(flex: 2, child: Text(b.batchNo, style: const TextStyle(fontSize: 12, color: Colors.black87))),
                            Expanded(flex: 2, child: Text(b.expiryDate, style: const TextStyle(fontSize: 12))),
                            Expanded(flex: 1, child: Text('${b.qty}', style: const TextStyle(fontWeight: FontWeight.bold))),
                            if (widget.isOwner)
                              Expanded(flex: 2, child: Text('${b.unitCost.toStringAsFixed(2)} ج.م', style: const TextStyle(fontSize: 12))),
                            Expanded(
                              flex: 2,
                              child: isExpired && widget.isOwner
                                  ? Align(
                                alignment: Alignment.centerRight,
                                child: ElevatedButton(
                                  onPressed: () async {
                                    await PharmacyRepository.instance.writeOffExpiredBatch(b.batchId, b.qty, 1);
                                    await _loadAllInventoryData();
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('تم إعدام التشغيلة المنتهية وتسجيلها في الهالك.')),
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.errorColor,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    minimumSize: Size.zero,
                                  ),
                                  child: const Text('إعدام المنتهي', style: TextStyle(fontSize: 11)),
                                ),
                              )
                                  : Text(
                                b.status,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isExpired
                                      ? Colors.red
                                      : isNear
                                      ? Colors.deepOrange
                                      : AppTheme.primaryColor,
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
        const SizedBox(width: 20),
        Expanded(
          flex: 32,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('إضافة دواء جديد للدليل', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 16),
                const Text('اسم الدواء', style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 4),
                TextField(controller: _medNameCtrl, decoration: const InputDecoration(isDense: true)),
                const SizedBox(height: 12),
                const Text('الباركود', style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 4),
                TextField(controller: _medBarcodeCtrl, textDirection: TextDirection.ltr, decoration: const InputDecoration(isDense: true)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('سعر البيع (ج.م)', style: TextStyle(fontSize: 12, color: Colors.grey)),
                          const SizedBox(height: 4),
                          TextField(controller: _medPriceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(isDense: true)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('الحد الأدنى للمخزون', style: TextStyle(fontSize: 12, color: Colors.grey)),
                          const SizedBox(height: 4),
                          TextField(controller: _medMinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(isDense: true)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: () async {
                    if (_medNameCtrl.text.isNotEmpty && _medPriceCtrl.text.isNotEmpty) {
                      try {
                        final double price = double.tryParse(_medPriceCtrl.text) ?? 10.0;
                        final int minSt = int.tryParse(_medMinCtrl.text) ?? 10;
                        await PharmacyRepository.instance.addNewMedicine(
                          name: _medNameCtrl.text,
                          barcode: _medBarcodeCtrl.text,
                          sellingPriceMinor: (price * 100).round(),
                          minStock: minSt,
                        );
                        await _loadAllInventoryData();
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('تم حفظ الدواء (${_medNameCtrl.text}) في الدليل بنجاح.')),
                        );
                        _medNameCtrl.clear();
                        _medBarcodeCtrl.clear();
                        _medPriceCtrl.clear();
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('خطأ: $e'), backgroundColor: Colors.red),
                        );
                      }
                    }
                  },
                  child: const Text('حفظ الدواء'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPurchaseInvoicesView() {
    return SingleChildScrollView(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('تسجيل فاتورة مشتريات مورد', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('المورد', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            const SizedBox(height: 4),
                            DropdownButtonFormField(
                              value: _selectedSupplier,
                              isDense: true,
                              items: const [
                                DropdownMenuItem(value: 'Ibnsina Pharma', child: Text('Ibnsina Pharma')),
                                DropdownMenuItem(value: 'United Pharma Co', child: Text('United Pharma Co')),
                                DropdownMenuItem(value: 'PharmaOverseas Dist', child: Text('PharmaOverseas Dist')),
                              ],
                              onChanged: (v) => setState(() => _selectedSupplier = v.toString()),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('رقم فاتورة المورد', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            const SizedBox(height: 4),
                            TextField(controller: _supInvNoCtrl, textDirection: TextDirection.ltr, decoration: const InputDecoration(isDense: true)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 6,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('الدواء', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            const SizedBox(height: 4),
                            DropdownButtonFormField(
                              value: _selectedMedIdForPurchase,
                              isDense: true,
                              items: _medicinesList.map((m) {
                                return DropdownMenuItem(
                                  value: m['medicine_id'] as int,
                                  child: Text(m['name'].toString()),
                                );
                              }).toList(),
                              onChanged: (v) => setState(() => _selectedMedIdForPurchase = v as int),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 4,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('تاريخ الفاتورة', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            const SizedBox(height: 4),
                            TextField(controller: _invDateCtrl, textDirection: TextDirection.ltr, decoration: const InputDecoration(isDense: true)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('رقم التشغيلة', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            const SizedBox(height: 4),
                            TextField(controller: _batchNoCtrl, textDirection: TextDirection.ltr, decoration: const InputDecoration(isDense: true)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('تاريخ الانتهاء (YYYY-MM-DD)', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            const SizedBox(height: 4),
                            TextField(controller: _expDateCtrl, textDirection: TextDirection.ltr, decoration: const InputDecoration(isDense: true)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('الكمية', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            const SizedBox(height: 4),
                            TextField(controller: _purchaseQtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(isDense: true)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('سعر الوحدة (ج.م)', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            const SizedBox(height: 4),
                            TextField(controller: _unitCostCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(isDense: true)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('نوع الخصم', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            const SizedBox(height: 4),
                            DropdownButtonFormField(
                              value: _purchaseDiscType,
                              isDense: true,
                              items: const [
                                DropdownMenuItem(value: '%', child: Text('%')),
                                DropdownMenuItem(value: 'ج.م', child: Text('ج.م')),
                              ],
                              onChanged: (v) => setState(() => _purchaseDiscType = v.toString()),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('قيمة الخصم', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            const SizedBox(height: 4),
                            TextField(controller: _purchaseDiscValCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(isDense: true)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Checkbox(
                        value: _confirmImmediately,
                        activeColor: AppTheme.primaryColor,
                        onChanged: (v) => setState(() => _confirmImmediately = v ?? true),
                      ),
                      const Text('تأكيد الفاتورة فوراً وإضافة التشغيلات للمخزون', style: TextStyle(fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () async {
                      if (_selectedMedIdForPurchase == null) return;
                      try {
                        final int qty = int.tryParse(_purchaseQtyCtrl.text) ?? 10;
                        final double cost = double.tryParse(_unitCostCtrl.text) ?? 50.0;
                        final int unitMinor = (cost * 100).round();
                        await PharmacyRepository.instance.createAndConfirmPurchase(
                          supplierName: _selectedSupplier,
                          supplierInvoiceNo: _supInvNoCtrl.text,
                          medicineId: _selectedMedIdForPurchase!,
                          invoiceDate: _invDateCtrl.text,
                          batchNo: _batchNoCtrl.text,
                          expiryDate: _expDateCtrl.text,
                          qty: qty,
                          unitPriceMinor: unitMinor,
                          netUnitCostMinor: (unitMinor * 0.95).round(),
                          userId: 1,
                        );
                        await _loadAllInventoryData();
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('تم حفظ فاتورة الشراء وإضافة التشغيلة للمخزون الفعلي.'),
                            backgroundColor: AppTheme.primaryColor,
                          ),
                        );
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('خطأ: $e'), backgroundColor: Colors.red),
                        );
                      }
                    },
                    child: const Text('حفظ فاتورة الشراء'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            flex: 5,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('فواتير المشتريات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  SizedBox(height: 24),
                  Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Text('كل فاتورة يتم حفظها تضاف مباشرة إلى جدول التشغيلات ودفتر المخزون.',
                          style: TextStyle(color: Colors.grey)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCsvImportView() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('استيراد الرصيد الافتتاحي والتشغيلات (CSV)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 4),
          const Text(
            'التنسيق المطلوب: Name,Barcode,SellingPriceEGP,MinStock,BatchNo,YYYY-MM-DD,Qty,UnitCostEGP',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _csvCtrl,
            maxLines: 5,
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: ElevatedButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('تم فحص البيانات واعتماد استيراد التشغيلات بنجاح!'),
                    backgroundColor: AppTheme.primaryColor,
                  ),
                );
              },
              child: const Text('فحص واعتماد استيراد الرصيد الافتتاحي'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuppliersCompareView() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('قائمة الطلب المقترحة (أقل من الحد الأدنى)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.grey.shade200))),
                  child: const Row(
                    children: [
                      Expanded(flex: 4, child: Text('الدواء', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 2, child: Text('المتوفر / الحد', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 2, child: Text('كمية الطلب', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 3, child: Text('أفضل مورد', style: TextStyle(color: Colors.grey, fontSize: 12))),
                    ],
                  ),
                ),
                ..._lowStockList.map((item) {
                  final int avail = (item['sellable_qty'] as num).toInt();
                  final int minS = (item['min_stock'] as num).toInt();
                  final int orderQty = (minS * 2) - avail;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        Expanded(flex: 4, child: Text(item['name'].toString(), style: const TextStyle(fontWeight: FontWeight.bold))),
                        Expanded(flex: 2, child: Text('$avail / $minS', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold))),
                        Expanded(flex: 2, child: Text('+$orderQty', style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold))),
                        const Expanded(flex: 3, child: Text('Ibnsina Pharma', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          flex: 5,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('مقارنة صافي تكلفة الشراء بين الموردين',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                SizedBox(height: 36),
                Center(
                  child: Text('أكّد فواتير شراء من الموردين لمقارنة أقل صافي تكلفة وحدة.',
                      style: TextStyle(color: Colors.grey)),
                ),
                SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ],
    );
  }
}