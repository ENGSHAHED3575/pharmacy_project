import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../pos_shifts/screens/app_shell.dart';
import '../../admin_mobile/screens/mobile_owner_app.dart';
import '../../../core/database/pharmacy_repository.dart';

class LoginScreen extends StatefulWidget {
  final bool isShiftHandover;
  const LoginScreen({super.key, this.isShiftHandover = false});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  String _selectedRole = 'PHARMACIST'; // 'OWNER' أو 'PHARMACIST'
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleLogin() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text.trim();

    if (username.isEmpty || password.isEmpty) {
      _showMessage('يرجى إدخال اسم المستخدم وكلمة المرور', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    final user = await PharmacyRepository.instance.loginUser(username, password, _selectedRole);
    setState(() => _isLoading = false);

    if (user != null) {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => AppShell(
            userId: user.userId,
            userRole: user.role,
            fullName: user.fullName,
          ),
        ),
      );
    } else {
      _showMessage(
        _selectedRole == 'OWNER' ? 'بيانات حساب المدير غير صحيحة' : 'بيانات حساب الصيدلي غير صحيحة',
        isError: true,
      );
    }
  }

  void _showResetDialog() {
    final resetUserController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.lock_reset, color: AppTheme.primaryColor),
              SizedBox(width: 8),
              Text('طلب إعادة تعيين كلمة المرور', style: TextStyle(fontSize: 18)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'سيتم إرسال إشعار فوري إلى لوحة تحكم المدير لإعادة تعيين كلمة المرور الخاصة بحسابك.',
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: resetUserController,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: 'اسم المستخدم (Username)',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () {
                if (resetUserController.text.trim().isNotEmpty) {
                  Navigator.pop(context);
                  _showMessage('تم إرسال طلب إعادة التعيين إلى المدير بنجاح', isError: false);
                }
              },
              child: const Text('إرسال الطلب'),
            ),
          ],
        ),
      ),
    );
  }

  void _showMessage(String msg, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: isError ? const Color(0xFFD32F2F) : AppTheme.primaryColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isWideScreen = MediaQuery.of(context).size.width > 850;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFEEF2F5),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              constraints: BoxConstraints(maxWidth: isWideScreen ? 920 : 450),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Row(
                  children: [
                    // النصف الأيمن: فورم تسجيل الدخول
                    Expanded(
                      flex: 5,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 40),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!isWideScreen) ...[
                              const Center(
                                child: CircleAvatar(
                                  radius: 28,
                                  backgroundColor: Color(0xFFE6F4F0),
                                  child: Icon(Icons.local_pharmacy, size: 32, color: AppTheme.primaryColor),
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            const Text(
                              'تسجيل الدخول',
                              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'اختر نوع الحساب ثم أدخل بيانات الدخول للمتابعة',
                              style: TextStyle(fontSize: 13, color: Colors.grey),
                            ),
                            const SizedBox(height: 24),

                            // اختيار الدور (مدير أو صيدلي)
                            const Text('نوع الحساب (الصلاحية)',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildRoleCard(
                                    roleKey: 'PHARMACIST',
                                    title: 'صيدلي',
                                    subtitle: 'الكاشير والورديات',
                                    icon: Icons.medical_services_outlined,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildRoleCard(
                                    roleKey: 'OWNER',
                                    title: 'مدير / المالك',
                                    subtitle: 'الإدارة والتقارير',
                                    icon: Icons.admin_panel_settings_outlined,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),

                            // حقل اسم المستخدم
                            const Text('اسم المستخدم (Username)',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _usernameController,
                              textDirection: TextDirection.ltr,
                              decoration: InputDecoration(
                                hintText: _selectedRole == 'OWNER' ? 'owner' : 'pharmacist',
                                prefixIcon: const Icon(Icons.person_outline, size: 20),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // حقل كلمة المرور
                            const Text('كلمة المرور (Password)',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              textDirection: TextDirection.ltr,
                              onSubmitted: (_) => _handleLogin(),
                              decoration: InputDecoration(
                                hintText: '••••••',
                                prefixIcon: const Icon(Icons.lock_outline, size: 20),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                    size: 20,
                                  ),
                                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),

                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                onPressed: _showResetDialog,
                                child: const Text('نسيت كلمة المرور؟', style: TextStyle(fontSize: 13)),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // زر الدخول
                            SizedBox(
                              height: 50,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _handleLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.primaryColor,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: _isLoading
                                    ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                                )
                                    : Text(
                                  _selectedRole == 'OWNER'
                                      ? 'دخول لوحة تحكم المدير'
                                      : 'دخول شاشة الكاشير والصيدلي',
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 46,
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pushReplacement(
                                    context,
                                    MaterialPageRoute(builder: (_) => const MobileOwnerApp()),
                                  );
                                },
                                icon: const Icon(Icons.smartphone, size: 18),
                                label: const Text('فتح تطبيق المالك (واجهة الهاتف)'),
                                style: OutlinedButton.styleFrom(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // النصف الأيسر: الهوية البصرية للصيدلية (يظهر في شاشات الديسكتوب)
                    if (isWideScreen)
                      Expanded(
                        flex: 4,
                        child: Container(
                          height: 560,
                          padding: const EdgeInsets.all(36),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                              colors: [
                                Color(0xFF0D7A5F),
                                Color(0xFF064E3B),
                              ],
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(Icons.local_pharmacy_rounded, color: Colors.white, size: 40),
                              ),
                              const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'صيدلية الشفاء الأهلية',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 26,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    'نظام متكامل لإدارة نقاط البيع، تتبع الصلاحية الذكي (FEFO)، والرقابة المالية اللحظية.',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 14,
                                      height: 1.6,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('بيانات التجربة السريعة:',
                                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                                    SizedBox(height: 6),
                                    Text('• المدير: owner  |  123456',
                                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                                    Text('• الصيدلي: pharmacist  |  123456',
                                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoleCard({
    required String roleKey,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final bool isSelected = _selectedRole == roleKey;
    return InkWell(
      onTap: () => setState(() => _selectedRole = roleKey),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryColor.withOpacity(0.08) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppTheme.primaryColor : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: isSelected ? AppTheme.primaryColor : Colors.grey.shade600, size: 22),
                if (isSelected)
                  const Icon(Icons.check_circle, color: AppTheme.primaryColor, size: 18),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: isSelected ? AppTheme.primaryColor : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }
}