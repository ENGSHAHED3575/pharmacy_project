import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/database/pharmacy_repository.dart';

class MedicineItem {
  final int id;
  final String name;
  final String barcode;
  final int stock;
  final int min;
  final double price;
  final int near;

  MedicineItem({
    required this.id,
    required this.name,
    required this.barcode,
    required this.stock,
    required this.min,
    required this.price,
    required this.near,
  });
}

class CartItem {
  final MedicineItem medicine;
  int qty;

  CartItem({required this.medicine, this.qty = 1});
}

class PosTab extends StatefulWidget {
  final bool isOwner;

  const PosTab({super.key, this.isOwner = false});

  @override
  State<PosTab> createState() => _PosTabState();
}

class _PosTabState extends State<PosTab> {
  List _medicines = [];
  bool _isLoadingMeds = true;

  final List _cart = [];
  String _searchText = '';
  String _customer = 'عميل نقدي عابر (0%)';
  String _discountType = 'نسبة (%)';
  String _paymentMethod = 'نقدي';
  final TextEditingController _discountCtrl = TextEditingController(text: '0');

  @override
  void initState() {
    super.initState();
    _loadMedicinesFromDb();
  }

  @override
  void dispose() {
    _discountCtrl.dispose();
    super.dispose();
  }

  Future _loadMedicinesFromDb() async {
    setState(() => _isLoadingMeds = true);
    final rows = await PharmacyRepository.instance.getSellableMedicines();
    final List loaded = [];
    for (final r in rows) {
      loaded.add(MedicineItem(
        id: r['medicine_id'] as int,
        name: r['name'].toString(),
        barcode: (r['barcode'] ?? '').toString(),
        stock: (r['sellable_qty'] as num).toInt(),
        min: (r['min_stock'] as num).toInt(),
        price: ((r['selling_price'] as num).toInt()) / 100.0,
        near: (r['near_expiry_qty'] as num).toInt(),
      ));
    }
    if (mounted) {
      setState(() {
        _medicines = loaded;
        _isLoadingMeds = false;
      });
    }
  }

  void _addToCart(MedicineItem med) {
    if (med.stock <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا يوجد رصيد متاح للبيع من هذا الصنف!'), backgroundColor: Colors.red),
      );
      return;
    }
    setState(() {
      final idx = _cart.indexWhere((e) => (e as CartItem).medicine.id == med.id);
      if (idx != -1) {
        final CartItem existing = _cart[idx];
        if (existing.qty < med.stock) {
          existing.qty++;
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('وصلت للحد الأقصى المتاح في المخزون!'), backgroundColor: Colors.orange),
          );
        }
      } else {
        _cart.add(CartItem(medicine: med, qty: 1));
      }
    });
  }

  double get _subTotalPrice {
    double sum = 0;
    for (final item in _cart) {
      final CartItem c = item;
      sum += c.medicine.price * c.qty;
    }
    return sum;
  }

  double get _manualDiscountPercent {
    final val = double.tryParse(_discountCtrl.text.trim()) ?? 0.0;
    if (val <= 0 || _subTotalPrice <= 0) return 0.0;
    if (_discountType == 'نسبة (%)') {
      return val;
    } else {
      return (val / _subTotalPrice) * 100.0;
    }
  }

  double get _manualDiscountAmount {
    final val = double.tryParse(_discountCtrl.text.trim()) ?? 0.0;
    if (val <= 0 || _subTotalPrice <= 0) return 0.0;
    if (_discountType == 'نسبة (%)') {
      return _subTotalPrice * (val / 100.0);
    } else {
      return val > _subTotalPrice ? _subTotalPrice : val;
    }
  }

  double get _finalTotalPrice {
    final net = _subTotalPrice - _manualDiscountAmount;
    return net < 0 ? 0.0 : net;
  }

  bool get _exceedsPharmacistLimit => _manualDiscountPercent > 5.0001;

  Future<bool> _requestManagerApprovalDialog() async {
    final pinCtrl = TextEditingController();
    String? errorMsg;

    final approved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Row(
                children: [
                  Icon(Icons.admin_panel_settings, color: Colors.deepOrange),
                  SizedBox(width: 8),
                  Text('موافقة المدير مطلوبة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الخصم اليدوي المدخل (${_manualDiscountPercent.toStringAsFixed(1)}%) يتجاوز الحد المسموح للصيدلي (5%).',
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  const Text('أدخل رمز موافقة المدير (PIN) للمتابعة:', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: pinCtrl,
                    obscureText: true,
                    autofocus: true,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      hintText: '****',
                      isDense: true,
                      errorText: errorMsg,
                      prefixIcon: const Icon(Icons.lock_outline, size: 18),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('إلغاء وتعديل الخصم'),
                ),
                ElevatedButton(
                  onPressed: () {
                    const validPins = ['1234', 'admin123'];
                    if (validPins.contains(pinCtrl.text.trim())) {
                      Navigator.of(ctx).pop(true);
                    } else {
                      setDialogState(() {
                        errorMsg = 'رمز المدير غير صحيح!';
                      });
                    }
                  },
                  child: const Text('اعتماد الخصم'),
                ),
              ],
            );
          },
        );
      },
    );

    pinCtrl.dispose();
    return approved == true;
  }

  Future _confirmSale() async {
    if (_cart.isEmpty) return;

    if (_manualDiscountPercent < 0 || _manualDiscountPercent > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('قيمة الخصم غير صحيحة!'), backgroundColor: Colors.red),
      );
      return;
    }

    if (!widget.isOwner && _exceedsPharmacistLimit) {
      final isApproved = await _requestManagerApprovalDialog();
      if (!isApproved) return;
    }

    final double discountRatio = _subTotalPrice > 0
        ? (_finalTotalPrice / _subTotalPrice)
        : 1.0;

    final List saleItems = [];
    for (final item in _cart) {
      final CartItem c = item;
      final discountedUnitPrice = (c.medicine.price * discountRatio * 100).round();
      saleItems.add({
        'medicine_id': c.medicine.id,
        'qty': c.qty,
        'unit_price': discountedUnitPrice,
      });
    }

    String dbPayment = 'CASH';
    int? custId;
    if (_paymentMethod == 'بطاقة') dbPayment = 'CARD';
    if (_paymentMethod == 'آجل') {
      dbPayment = 'CREDIT';
      if (_customer.contains('Hossam')) {
        custId = 1;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('البيع الآجل يتطلب اختيار عميل مسجل (مثل Hossam El-Din)'), backgroundColor: Colors.red),
        );
        return;
      }
    }

    try {
      final String invoiceNo = await PharmacyRepository.instance.executeFefoSale(
        items: saleItems,
        paymentMethod: dbPayment,
        customerId: custId,
      );

      setState(() {
        _cart.clear();
        _discountCtrl.text = '0';
      });
      await _loadMedicinesFromDb();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم اعتماد الفاتورة ($invoiceNo) وخصم التشغيلات بنظام FEFO!'),
            backgroundColor: AppTheme.primaryColor,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _medicines.where((item) {
      final MedicineItem m = item;
      return m.name.toLowerCase().contains(_searchText.toLowerCase()) ||
          m.barcode.contains(_searchText);
    }).toList();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 65,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Text(
                      'دليل الأدوية (خصم تلقائي حسب الأقرب انتهاءً FEFO)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextField(
                        onChanged: (v) => setState(() => _searchText = v),
                        decoration: const InputDecoration(
                          hintText: 'ابحث بالاسم أو امسح الباركود...',
                          prefixIcon: Icon(Icons.search, size: 20),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
                  ),
                  child: const Row(
                    children: [
                      Expanded(flex: 4, child: Text('الدواء', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 2, child: Text('المتاح للبيع', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 2, child: Text('السعر', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      SizedBox(width: 85, child: Text('إجراء', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey, fontSize: 12))),
                    ],
                  ),
                ),
                Expanded(
                  child: _isLoadingMeds
                      ? const Center(child: CircularProgressIndicator())
                      : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.shade100),
                    itemBuilder: (context, i) {
                      final MedicineItem med = filtered[i];

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 4,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(med.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Text(med.barcode, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                      if (med.stock < med.min)
                                        Text('  • نقص مخزون (الحد ${med.min})',
                                            style: const TextStyle(fontSize: 11, color: Colors.red, fontWeight: FontWeight.bold)),
                                      if (med.near > 0)
                                        Text('  • ${med.near} قريب الانتهاء',
                                            style: const TextStyle(fontSize: 11, color: Colors.orange, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text('${med.stock}', style: const TextStyle(fontWeight: FontWeight.bold)),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text('${med.price.toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold)),
                            ),
                            SizedBox(
                              width: 85,
                              child: ElevatedButton.icon(
                                onPressed: med.stock > 0 ? () => _addToCart(med) : null,
                                icon: const Icon(Icons.add, size: 15),
                                label: const Text('إضافة', style: TextStyle(fontSize: 12)),
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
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
          flex: 35,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('سلة المبيعات الحالية', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 12),
                Expanded(
                  child: _cart.isEmpty
                      ? Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: Text('اختر الأدوية من الدليل للبدء في الفاتورة.', style: TextStyle(color: Colors.grey)),
                    ),
                  )
                      : ListView.builder(
                    itemCount: _cart.length,
                    itemBuilder: (context, idx) {
                      final CartItem item = _cart[idx];
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(item.medicine.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${item.medicine.price.toStringAsFixed(2)} ج.م × ${item.qty}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline, size: 18),
                              onPressed: () {
                                setState(() {
                                  if (item.qty > 1) {
                                    item.qty--;
                                  } else {
                                    _cart.removeAt(idx);
                                  }
                                });
                              },
                            ),
                            Text('${item.qty}'),
                            IconButton(
                              icon: const Icon(Icons.add_circle_outline, size: 18),
                              onPressed: () => _addToCart(item.medicine),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                const Text('العميل (الخصم الثابت / البيع الآجل)', style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 4),
                DropdownButtonFormField(
                  value: _customer,
                  isDense: true,
                  items: const [
                    DropdownMenuItem(value: 'عميل نقدي عابر (0%)', child: Text('عميل نقدي عابر (0%)')),
                    DropdownMenuItem(value: 'Hossam El-Din (Credit + 10%)', child: Text('Hossam El-Din (Credit + 10%)')),
                    DropdownMenuItem(value: 'Mona Youssef (5% VIP)', child: Text('Mona Youssef (5% VIP)')),
                  ],
                  onChanged: (v) => setState(() => _customer = v.toString()),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('نوع الخصم اليدوي', style: TextStyle(fontSize: 12, color: Colors.grey)),
                          const SizedBox(height: 4),
                          DropdownButtonFormField(
                            value: _discountType,
                            isDense: true,
                            items: const [
                              DropdownMenuItem(value: 'نسبة (%)', child: Text('نسبة (%)')),
                              DropdownMenuItem(value: 'مبلغ (ج.م)', child: Text('مبلغ (ج.م)')),
                            ],
                            onChanged: (v) => setState(() => _discountType = v.toString()),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('القيمة (حد الصيدلي 5%)', style: TextStyle(fontSize: 12, color: Colors.grey)),
                          const SizedBox(height: 4),
                          TextField(
                            controller: _discountCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              isDense: true,
                              suffixIcon: _exceedsPharmacistLimit
                                  ? const Tooltip(
                                message: 'يتطلب موافقة المدير (> 5%)',
                                child: Icon(Icons.lock_outline, size: 16, color: Colors.deepOrange),
                              )
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_exceedsPharmacistLimit && _cart.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'تنبيه: الخصم (${_manualDiscountPercent.toStringAsFixed(1)}%) يتجاوز 5% وسيتطلب رمز موافقة المدير.',
                      style: const TextStyle(fontSize: 11, color: Colors.deepOrange, fontWeight: FontWeight.bold),
                    ),
                  ),
                const SizedBox(height: 10),
                const Text('طريقة الدفع', style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 4),
                Row(
                  children: ['نقدي', 'بطاقة', 'آجل'].map((m) {
                    final active = _paymentMethod == m;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: OutlinedButton(
                          onPressed: () => setState(() => _paymentMethod = m),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: active ? AppTheme.primaryColor.withOpacity(0.1) : null,
                            side: BorderSide(color: active ? AppTheme.primaryColor : Colors.grey.shade300),
                          ),
                          child: Text(m, style: TextStyle(color: active ? AppTheme.primaryColor : Colors.black87)),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: _cart.isEmpty ? null : _confirmSale,
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: Text(_cart.isEmpty
                      ? 'مراجعة البيع قبل الاعتماد'
                      : 'اعتماد الفاتورة (${_finalTotalPrice.toStringAsFixed(2)} ج.م)'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}