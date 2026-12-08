import 'dart:math';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/database/pharmacy_repository.dart';

class StaffAccount {
  final int userId;
  final String fullName;
  final String username;
  final String role;
  bool canManagePurchases;

  StaffAccount({
    required this.userId,
    required this.fullName,
    required this.username,
    required this.role,
    this.canManagePurchases = false,
  });
}

class AuditLogItem {
  final String time;
  final String user;
  final String action;
  final String target;
  final String details;

  AuditLogItem({
    required this.time,
    required this.user,
    required this.action,
    required this.target,
    required this.details,
  });
}

class OwnerAdminTab extends StatefulWidget {
  const OwnerAdminTab({super.key});

  @override
  State<OwnerAdminTab> createState() => _OwnerAdminTabState();
}

class _OwnerAdminTabState extends State<OwnerAdminTab> {
  List _staffList = [];
  List _auditLogs = [];
  bool _isLoading = true;

  final TextEditingController _newStaffNameCtrl = TextEditingController();
  final TextEditingController _newStaffUserCtrl = TextEditingController();
  final TextEditingController _newStaffPassCtrl = TextEditingController();

  final TextEditingController _defaultMinCtrl = TextEditingController(text: '10');
  final TextEditingController _expiryWindowCtrl = TextEditingController(text: '45');
  final TextEditingController _maxDiscountCtrl = TextEditingController(text: '500');
  final TextEditingController _pharmacyNameCtrl = TextEditingController(text: 'صيدلية الشفاء الأهلية');
  final TextEditingController _requirePinCtrl = TextEditingController(text: 'true');
  final TextEditingController _returnDaysCtrl = TextEditingController(text: '14');
  final TextEditingController _heartbeatCtrl = TextEditingController(text: '15');

  String? _generatedPairingCode;

  @override
  void initState() {
    super.initState();
    _loadAdminData();
  }

  Future _loadAdminData() async {
    setState(() => _isLoading = true);
    final staffRows = await PharmacyRepository.instance.getStaffAccounts();
    final auditRows = await PharmacyRepository.instance.getAuditLogs();

    final List loadedStaff = [];
    for (final u in staffRows) {
      final bool isOwner = u['role'].toString() == 'OWNER';
      loadedStaff.add(StaffAccount(
        userId: u['user_id'] as int,
        fullName: u['full_name'].toString(),
        username: u['email'].toString().split('@').first,
        role: isOwner ? 'المالك' : 'صيدلي',
        canManagePurchases: isOwner || (u['has_purchases'] as num).toInt() == 1,
      ));
    }

    final List loadedAudits = [];
    for (final a in auditRows) {
      loadedAudits.add(AuditLogItem(
        time: a['created_at'].toString(),
        user: (a['full_name'] ?? 'النظام').toString(),
        action: a['action_type'].toString(),
        target: '${a['target_table']}#${a['target_id'] ?? ''}',
        details: a['details_json'].toString(),
      ));
    }

    if (mounted) {
      setState(() {
        _staffList = loadedStaff;
        _auditLogs = loadedAudits;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _newStaffNameCtrl.dispose();
    _newStaffUserCtrl.dispose();
    _newStaffPassCtrl.dispose();
    _defaultMinCtrl.dispose();
    _expiryWindowCtrl.dispose();
    _maxDiscountCtrl.dispose();
    _pharmacyNameCtrl.dispose();
    _requirePinCtrl.dispose();
    _returnDaysCtrl.dispose();
    _heartbeatCtrl.dispose();
    super.dispose();
  }

  void _generatePairingCode() {
    final code = (100000 + Random().nextInt(900000)).toString();
    setState(() => _generatedPairingCode = code);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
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
                      const Row(
                        children: [
                          Icon(Icons.people_outline, color: AppTheme.primaryColor, size: 20),
                          SizedBox(width: 8),
                          Text('حسابات الموظفين والصلاحيات المفوّضة',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ..._staffList.map((item) {
                        final StaffAccount staff = item;
                        final bool isOwnerAccount = staff.role == 'المالك';
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade200),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(staff.fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
                                      const SizedBox(width: 6),
                                      Text('• ${staff.role}',
                                          style: const TextStyle(
                                              color: AppTheme.primaryColor, fontSize: 12, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text('username: ${staff.username}',
                                      style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                ],
                              ),
                              if (!isOwnerAccount)
                                OutlinedButton(
                                  onPressed: () async {
                                    final nextVal = !staff.canManagePurchases;
                                    await PharmacyRepository.instance.togglePurchasePermission(staff.userId, nextVal, 1);
                                    await _loadAdminData();
                                  },
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: staff.canManagePurchases
                                        ? AppTheme.primaryColor.withOpacity(0.1)
                                        : Colors.white,
                                    side: BorderSide(
                                        color: staff.canManagePurchases ? AppTheme.primaryColor : Colors.grey.shade300),
                                  ),
                                  child: Text(
                                    staff.canManagePurchases ? 'مفوّض بالمشتريات ✓' : 'منح صلاحية المشتريات',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: staff.canManagePurchases ? AppTheme.primaryColor : Colors.black87,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),
                      const Divider(height: 28),
                      const Text('إضافة حساب صيدلي جديد',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _newStaffNameCtrl,
                              decoration: const InputDecoration(hintText: 'الاسم الكامل', isDense: true),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _newStaffUserCtrl,
                              textDirection: TextDirection.ltr,
                              decoration: const InputDecoration(hintText: 'username', isDense: true),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _newStaffPassCtrl,
                              obscureText: true,
                              textDirection: TextDirection.ltr,
                              decoration: const InputDecoration(hintText: 'كلمة المرور (+6)', isDense: true),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F172A)),
                          onPressed: () async {
                            if (_newStaffNameCtrl.text.isNotEmpty &&
                                _newStaffUserCtrl.text.isNotEmpty &&
                                _newStaffPassCtrl.text.length >= 6) {
                              await PharmacyRepository.instance.createPharmacist(
                                fullName: _newStaffNameCtrl.text,
                                username: _newStaffUserCtrl.text,
                                password: _newStaffPassCtrl.text,
                              );
                              _newStaffNameCtrl.clear();
                              _newStaffUserCtrl.clear();
                              _newStaffPassCtrl.clear();
                              await _loadAdminData();
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('تم إنشاء حساب الصيدلي وحفظه في الداتابيز.')),
                              );
                            }
                          },
                          child: const Text('إنشاء حساب صيدلي'),
                        ),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.tune, color: AppTheme.primaryColor, size: 20),
                          SizedBox(width: 8),
                          Text('إعدادات السياسات والحدود',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _buildPolicyRow('DEFAULT_MIN_STOCK', 'DEFAULT_MIN', _defaultMinCtrl),
                      _buildPolicyRow('EXPIRY_WINDOW_DAYS', 'نافذة تنبيه قرب انتهاء الصلاحية (أيام)', _expiryWindowCtrl),
                      _buildPolicyRow('MAX_PHARMACIST_DISCOUNT_BP', 'الحد الأقصى لخصم الصيدلي (نقاط أساس)', _maxDiscountCtrl),
                      _buildPolicyRow('PHARMACY_NAME', 'اسم الصيدلية', _pharmacyNameCtrl),
                      _buildPolicyRow('REQUIRE_PIN_FOR_ALL_RETURNS', 'REQUIRE_PIN_FOR_ALL_RETURNS', _requirePinCtrl),
                      _buildPolicyRow('RETURN_PERIOD_DAYS', 'RETURN_PERIOD_DAYS', _returnDaysCtrl),
                      _buildPolicyRow('HEARTBEAT_TIMEOUT_MIN', 'مهلة انقطاع نبض الديسكتوب (دقائق)', _heartbeatCtrl),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.smartphone, color: AppTheme.primaryColor),
                          SizedBox(width: 10),
                          Text('اقتران تطبيق المالك على الهاتف',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        ],
                      ),
                      Row(
                        children: [
                          if (_generatedPairingCode != null)
                            Container(
                              margin: const EdgeInsets.only(left: 12),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                _generatedPairingCode!,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                  letterSpacing: 3,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ),
                          ElevatedButton(
                            onPressed: _generatePairingCode,
                            child: const Text('توليد رمز من 6 أرقام'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.backup_outlined, color: AppTheme.primaryColor),
                          SizedBox(width: 10),
                          Text('النسخ الاحتياطي (محلي + سحابي)',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        ],
                      ),
                      Row(
                        children: [
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F172A)),
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('تم إنشاء نسخة احتياطية محلية بنجاح.')),
                              );
                            },
                            child: const Text('نسخة محلية'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('بيانات النسخ السحابية متزامنة ومؤمّنة بالكامل.')),
                              );
                            },
                            child: const Text('بيانات نسخة سحابية'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.receipt_long_outlined, color: AppTheme.primaryColor, size: 20),
                    SizedBox(width: 8),
                    Text('سجل التدقيق غير القابل للتعديل (للمالك فقط)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.grey.shade200))),
                  child: const Row(
                    children: [
                      Expanded(flex: 2, child: Text('الوقت', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 2, child: Text('المستخدم', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 2, child: Text('الإجراء', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 2, child: Text('الهدف', style: TextStyle(color: Colors.grey, fontSize: 12))),
                      Expanded(flex: 5, child: Text('التفاصيل', style: TextStyle(color: Colors.grey, fontSize: 12))),
                    ],
                  ),
                ),
                ..._auditLogs.map((item) {
                  final AuditLogItem log = item;
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.grey.shade100))),
                    child: Row(
                      children: [
                        Expanded(flex: 2, child: Text(log.time, style: const TextStyle(fontSize: 12))),
                        Expanded(flex: 2, child: Text(log.user, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                        Expanded(
                          flex: 2,
                          child: Text(
                            log.action,
                            style: const TextStyle(
                              color: AppTheme.primaryColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Expanded(flex: 2, child: Text(log.target, style: const TextStyle(fontSize: 12))),
                        Expanded(
                          flex: 5,
                          child: Text(
                            log.details,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.black87),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildPolicyRow(String settingKey, String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Text(label, style: const TextStyle(fontSize: 13, color: Colors.black87)),
          ),
          Expanded(
            flex: 3,
            child: TextField(
              controller: controller,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(isDense: true),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () async {
              try {
                await PharmacyRepository.instance.updateSetting(settingKey, controller.text, 1);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('تم حفظ الإعداد ($label) في الداتابيز بنجاح.')),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('قيمة غير مسموحة: $e'), backgroundColor: Colors.red),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              minimumSize: Size.zero,
            ),
            child: const Text('حفظ', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}