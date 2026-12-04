import 'package:flutter/material.dart';
import 'backend/rovix_backend.dart';

const _gold = Color(0xFFD9B66B);
const _black = Color(0xFF080808);
const _panel = Color(0xFF191919);

class RovixAuthScreen extends StatefulWidget {
  final bool initialRegister;
  const RovixAuthScreen({super.key, this.initialRegister = false});
  @override
  State<RovixAuthScreen> createState() => _RovixAuthScreenState();
}

class _RovixAuthScreenState extends State<RovixAuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _store = TextEditingController();
  bool _register = false;
  bool _seller = false;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _register = widget.initialRegister;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _store.dispose();
    super.dispose();
  }

  String _friendlyAuthError(Object error) {
    final message = error.toString();
    if (message.contains('invalid_credentials')) return 'البريد الإلكتروني أو كلمة المرور غير صحيحة. تحقق منهما أو استخدم «نسيت كلمة المرور؟».';
    if (message.contains('email_not_confirmed')) return 'يجب تأكيد بريدك الإلكتروني من رسالة التأكيد قبل تسجيل الدخول.';
    if (message.contains('user_already_exists')) return 'هذا البريد مسجل مسبقاً. سجّل الدخول أو استخدم «نسيت كلمة المرور؟». ';
    if (message.contains('weak_password')) return 'كلمة المرور ضعيفة. اختر كلمة مرور أقوى.';
    if (message.contains('email_address_invalid')) return 'صيغة البريد الإلكتروني غير صحيحة.';
    if (message.contains('SocketException') || message.contains('Failed host lookup')) return 'تعذر الاتصال بالإنترنت. تحقق من الاتصال ثم حاول مجدداً.';
    return message.replaceFirst('Exception: ', '').replaceFirst('AuthException: ', '');
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'أدخل بريدك الإلكتروني الصحيح أولاً');
      return;
    }
    setState(() { _busy = true; _error = null; _notice = null; });
    try {
      await RovixBackend.instance.sendPasswordReset(email);
      if (mounted) setState(() => _notice = 'إذا كان البريد مسجلاً، فسيصلك رابط إعادة تعيين كلمة المرور.');
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; _notice = null; });
    try {
      if (_register) {
        final response = await RovixBackend.instance.register(
          email: _email.text,
          password: _password.text,
          fullName: _name.text,
          phone: _phone.text,
          role: _seller ? 'seller' : 'customer',
          storeName: _seller ? _store.text : null,
        );
        if (!mounted) return;
        setState(() {
          _notice = response.session == null
              ? 'تم إنشاء الحساب. تحقق من بريدك الإلكتروني إذا طُلب منك ذلك، ثم سجّل الدخول.'
              : 'تم إنشاء الحساب وتسجيل الدخول بنجاح.';
        });
        if (response.session != null) Navigator.pop(context, true);
      } else {
        await RovixBackend.instance.signIn(
          email: _email.text,
          password: _password.text,
        );
        if (mounted) Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: _black,
      appBar: AppBar(
        backgroundColor: _black,
        title: const Text('حساب ROVIX', style: TextStyle(color: _gold)),
        iconTheme: const IconThemeData(color: _gold),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.shopping_bag_outlined, color: _gold, size: 66),
                  const SizedBox(height: 12),
                  Text(
                    _register ? 'إنشاء حساب جديد' : 'تسجيل الدخول',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _gold, fontSize: 25, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 22),
                  if (_register) ...[
                    _field(_name, 'الاسم الكامل', Icons.person_outline),
                    const SizedBox(height: 12),
                    _field(_phone, 'رقم الهاتف', Icons.phone_outlined),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(13), border: Border.all(color: _gold.withOpacity(.35))),
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeColor: _gold,
                        title: const Text('إنشاء حساب تاجر', style: TextStyle(color: Colors.white)),
                        subtitle: const Text('اتركه مغلقاً إذا كنت زبوناً', style: TextStyle(color: Colors.white54, fontSize: 11)),
                        value: _seller,
                        onChanged: (v) => setState(() => _seller = v),
                      ),
                    ),
                    if (_seller) ...[
                      const SizedBox(height: 12),
                      _field(_store, 'اسم المتجر', Icons.storefront_outlined),
                    ],
                    const SizedBox(height: 12),
                  ],
                  _field(_email, 'البريد الإلكتروني', Icons.email_outlined, type: TextInputType.emailAddress),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    style: const TextStyle(color: Colors.white),
                    decoration: _decoration('كلمة المرور', Icons.lock_outline),
                    validator: (v) => (v == null || v.length < 6) ? 'كلمة المرور يجب أن تكون 6 أحرف على الأقل' : null,
                  ),
                  if (!_register) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _busy ? null : _resetPassword,
                        child: const Text('نسيت كلمة المرور؟', style: TextStyle(color: _gold)),
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                  ],
                  if (_notice != null) ...[
                    const SizedBox(height: 12),
                    Text(_notice!, style: const TextStyle(color: _gold)),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: _gold, foregroundColor: _black, padding: const EdgeInsets.symmetric(vertical: 15)),
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: _black))
                        : Text(_register ? 'إنشاء الحساب' : 'دخول', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  TextButton(
                    onPressed: _busy ? null : () => setState(() { _register = !_register; _error = null; _notice = null; }),
                    child: Text(
                      _register ? 'لديك حساب؟ سجّل الدخول' : 'ليس لديك حساب؟ أنشئ حساباً',
                      style: const TextStyle(color: _gold),
                    ),
                  ),
                  const Text(
                    'تسجيل الحساب حالياً بالبريد الإلكتروني وكلمة المرور. لم يتم تفعيل رمز SMS أو الدفع الإلكتروني بعد.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _field(TextEditingController controller, String label, IconData icon, {TextInputType type = TextInputType.text}) => TextFormField(
    controller: controller,
    keyboardType: type,
    style: const TextStyle(color: Colors.white),
    decoration: _decoration(label, icon),
    validator: (v) => (v == null || v.trim().isEmpty) ? 'هذا الحقل مطلوب' : null,
  );

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: Colors.white60),
    prefixIcon: Icon(icon, color: _gold),
    filled: true,
    fillColor: _panel,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: _gold.withOpacity(.35))),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: _gold.withOpacity(.35))),
  );
}
