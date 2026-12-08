import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class ShiftRecord {
  final String id;
  final String cashier;
  final String opening;
  final String expected;
  final String actual;
  final String variance;

  ShiftRecord({
    required this.id,
    required this.cashier,
    required this.opening,
    required this.expected,
    required this.actual,
    required this.variance,
  });
}

class CustomerRecord {
  final String name;
  final String phone;
  final String discount;
  double balance;

  CustomerRecord({
    required this.name,
    required this.phone,
    required this.discount,
    required this.balance,
  });
}

class ShiftsReturnsTab extends StatefulWidget {
  const ShiftsReturnsTab({super.key});

  @override
  State<ShiftsReturnsTab> createState() => _ShiftsReturnsTabState();
}

class _ShiftsReturnsTabState extends State<ShiftsReturnsTab> {
  int _subTabIndex = 0;

  final List _shifts = [
    ShiftRecord(
      id: '#1 • مفتوحة',
      cashier: 'د. أحمد حسن',
      opening: '1000.00 ج.م',
      expected: 'أعمى',
      actual: '-',
      variance: '-',
    ),
  ];
  final TextEditingController _actualCashCtrl = TextEditingController(text: '0.00');

  final TextEditingController _invoiceCtrl = TextEditingController(text: 'INV-20261127-0001');
  bool _invoiceFound = false;

  final List _customers = [
    CustomerRecord(name: 'Hossam El-Din (Credit + 10%)', phone: '01098765432', discount: '10.00%', balance: 150.00),
    CustomerRecord(name: 'Mona Youssef (5% VIP)', phone: '01187654321', discount: '5.00%', balance: 0.00),
    CustomerRecord(name: 'Tarek Mansour', phone: '01276543210', discount: '0.00%', balance: 45.00),
  ];

  String? _selectedDebtor;
  final TextEditingController _payAmountCtrl = TextEditingController();
  String _payMethod = 'نقدي';
  final TextEditingController _newNameCtrl = TextEditingController();
  final TextEditingController _newPhoneCtrl = TextEditingController();
  final TextEditingController _newDiscountCtrl = TextEditingController(text: '0');

  @override
  void dispose() {
    _actualCashCtrl.dispose();
    _invoiceCtrl.dispose();
    _payAmountCtrl.dispose();
    _newNameCtrl.dispose();
    _newPhoneCtrl.dispose();
    _newDiscountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List subTitles = [
      'الورديات والإغلاق الأعمى',
      'المرتجعات وإهلاك التالف',
      'العملاء وسداد الآجل',
    ];

    final List subIcons = [
      Icons.access_time,
      Icons.refresh,
      Icons.people_outline,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // شريط التبويبات الفرعية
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
        const SizedBox(height: 16),

        Expanded(
          child: _subTabIndex == 0
              ? _buildBlindShiftView()
              : _subTabIndex == 1
              ? _buildReturnsView()
              : _buildCustomersView(),
        ),
      ],
    );
  }

  // 1. الورديات والإغلاق الأعمى
  Widget _buildBlindShiftView() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                const Text('إغلاق الوردية الأعمى — وردية #1',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 6),
                const Text('فتحت في 2026/11/27، 7:11:04 م • العهدة الافتتاحية 1000.00 ج.م',
                    style: TextStyle(fontSize: 12, color: Colors.grey)),
                const Text('إغلاق أعمى: أدخل النقدية المعدودة فعلياً في الدرج دون إظهار الرصيد المتوقع مسبقاً.',
                    style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 20),
                const Text('النقدية المعدودة فعلياً في الدرج (ج.م)',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                TextField(
                  controller: _actualCashCtrl,
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(isDense: true),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('تم تسجيل الجرد الفعلي وإغلاق الوردية بنجاح.'),
                        backgroundColor: AppTheme.primaryColor,
                      ),
                    );
                  },
                  icon: const Icon(Icons.lock_outline, size: 18),
                  label: const Text('تأكيد الإغلاق الأعمى'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 20),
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
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('سجل الورديات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.grey.shade200))),
                  child: const Row(
                    children: [
                      Expanded(flex: 2, child: Text('الوردية', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 2, child: Text('الكاشير', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 2, child: Text('العهدة', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 1, child: Text('المتوقع', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 1, child: Text('الفعلي', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 1, child: Text('الفرق', style: TextStyle(color: Colors.grey, fontSize: 12))),
                    ],
                  ),
                ),
                ..._shifts.map((item) {
                  final ShiftRecord s = item;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      children: [
                        Expanded(flex: 2, child: Text(s.id, style: const TextStyle(fontWeight: FontWeight.bold))),
                        Expanded(flex: 2, child: Text(s.cashier)),
                        Expanded(flex: 2, child: Text(s.opening)),
                        Expanded(flex: 1, child: Text(s.expected, style: const TextStyle(color: Colors.grey))),
                        Expanded(flex: 1, child: Text(s.actual)),
                        Expanded(flex: 1, child: Text(s.variance)),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // 2. المرتجعات وإهلاك التالف
  Widget _buildReturnsView() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('المرتجعات المرتبطة بالتشغيلة وإهلاك التالف',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    SizedBox(height: 4),
                    Text(
                      'إرجاع مرتبط بالتشغيلة الأصلية (SALE_LINE_BATCH): السليم يرجع للمخزون، والتالف أو المنتهي الصلاحية يُهلك بقيد متوازن.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              SizedBox(
                width: 240,
                child: TextField(
                  controller: _invoiceCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => setState(() => _invoiceFound = true),
                icon: const Icon(Icons.search, size: 18),
                label: const Text('بحث'),
              ),
            ],
          ),
        ),
        if (_invoiceFound) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('تفاصيل الفاتورة: INV-20261127-0001', style: TextStyle(fontWeight: FontWeight.bold)),
                    SizedBox(height: 4),
                    Text('الصنف: Panadol Extra 24s | الكمية المباعة: 2 | صافي سعر الوحدة: 45.00 ج.م',
                        style: TextStyle(color: Colors.grey, fontSize: 13)),
                  ],
                ),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('تم إرجاع الصنف للرف وتحديث النقدية.')),
                        );
                      },
                      child: const Text('إرجاع للرف (صالح)'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorColor),
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('تم تسجيل الصنف في سجل الهالك (WRITE_OFF).')),
                        );
                      },
                      child: const Text('إهلاك تالف (Damaged)'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // 3. العملاء وسداد الآجل
  Widget _buildCustomersView() {
    final debtors = _customers.where((c) => (c as CustomerRecord).balance > 0).toList();

    return SingleChildScrollView(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                  const Text('العملاء والمديونيات الآجلة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.grey.shade200))),
                    child: const Row(
                      children: [
                        Expanded(flex: 4, child: Text('العميل', style: TextStyle(color: Colors.grey, fontSize: 12))),
                        Expanded(flex: 3, child: Text('الهاتف', style: TextStyle(color: Colors.grey, fontSize: 12))),
                        Expanded(flex: 2, child: Text('الخصم الثابت', style: TextStyle(color: Colors.grey, fontSize: 12))),
                        Expanded(flex: 2, child: Text('الرصيد المستحق', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      ],
                    ),
                  ),
                  ..._customers.map((item) {
                    final CustomerRecord c = item;
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.grey.shade100))),
                      child: Row(
                        children: [
                          Expanded(flex: 4, child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                          Expanded(flex: 3, child: Text(c.phone)),
                          Expanded(flex: 2, child: Text(c.discount)),
                          Expanded(
                            flex: 2,
                            child: Text(
                              '${c.balance.toStringAsFixed(2)} ج.م',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: c.balance > 0 ? Colors.deepOrange : Colors.black87,
                              ),
                            ),
                          ),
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
            flex: 4,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('\$ تسجيل سداد مديونية (يحدث نقدية الوردية)',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 12),
                      DropdownButtonFormField(
                        value: _selectedDebtor,
                        isDense: true,
                        hint: const Text('اختر عميلاً عليه مديونية...'),
                        items: debtors.map((item) {
                          final CustomerRecord c = item;
                          return DropdownMenuItem(
                            value: c.name,
                            child: Text('${c.name} (${c.balance} ج.م)'),
                          );
                        }).toList(),
                        onChanged: (v) => setState(() => _selectedDebtor = v.toString()),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _payAmountCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'المبلغ (ج.م)', isDense: true),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField(
                              value: _payMethod,
                              isDense: true,
                              items: const [
                                DropdownMenuItem(value: 'نقدي', child: Text('نقدي')),
                                DropdownMenuItem(value: 'بطاقة', child: Text('بطاقة')),
                              ],
                              onChanged: (v) => setState(() => _payMethod = v.toString()),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('تم تسجيل الدفعة وتحديث رصيد العميل.')),
                          );
                        },
                        child: const Text('تسجيل الدفعة'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('إضافة عميل جديد', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _newNameCtrl,
                        decoration: const InputDecoration(labelText: 'الاسم الكامل', isDense: true),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _newPhoneCtrl,
                              decoration: const InputDecoration(labelText: 'رقم الهاتف', isDense: true),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _newDiscountCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'الخصم الثابت (%)', isDense: true),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F172A)),
                        onPressed: () {
                          if (_newNameCtrl.text.isNotEmpty) {
                            setState(() {
                              _customers.add(CustomerRecord(
                                name: _newNameCtrl.text,
                                phone: _newPhoneCtrl.text,
                                discount: '${_newDiscountCtrl.text}.00%',
                                balance: 0.0,
                              ));
                              _newNameCtrl.clear();
                              _newPhoneCtrl.clear();
                            });
                          }
                        },
                        child: const Text('إضافة العميل'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}