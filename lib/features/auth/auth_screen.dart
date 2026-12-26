import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _isRegister = false;
  bool _loading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final auth = ref.read(authProvider.notifier);
      final user = _isRegister
          ? await auth.register(
              _nameCtrl.text, _emailCtrl.text, _passwordCtrl.text)
          : await auth.login(_emailCtrl.text, _passwordCtrl.text);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ស្វាគមន៍ ${user.name}!')),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text(e.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isRegister
            ? s.t('ចុះឈ្មោះគណនីថ្មី', 'Create Account')
            : s.t('ចូលគណនី', 'Sign In')),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Icon(Icons.directions_run_rounded,
                size: 56, color: AppColors.primary),
            const SizedBox(height: 10),
            const Text(
              'StepUp Shoes',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 24),
            if (_isRegister) ...[
              TextFormField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: s.t('ឈ្មោះពេញ', 'Full Name'),
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? s.t('សូមបញ្ចូលឈ្មោះ', 'Name required')
                    : null,
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: s.t('អ៊ីមែល', 'Email'),
                hintText: 'admin@stepupshoes.com',
                prefixIcon: const Icon(Icons.email_outlined),
              ),
              validator: (v) => (v == null || !v.contains('@'))
                  ? s.t('សូមបញ្ចូលអ៊ីមែលត្រឹមត្រូវ', 'Enter a valid email')
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _passwordCtrl,
              obscureText: true,
              decoration: InputDecoration(
                labelText: s.t('ពាក្យសម្ងាត់', 'Password'),
                prefixIcon: const Icon(Icons.lock_outline),
              ),
              validator: (v) => (v == null || v.length < 4)
                  ? s.t('ពាក្យសម្ងាត់យ៉ាងតិច ៤ តួអក្សរ', 'Min 4 characters')
                  : null,
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : Text(_isRegister
                        ? s.t('ចុះឈ្មោះ', 'Register')
                        : s.t('ចូលគណនី', 'Sign In')),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => setState(() => _isRegister = !_isRegister),
              child: Text(
                _isRegister
                    ? s.t('មានគណនីរួចហើយ? ចូលគណនី',
                        'Already have an account? Sign In')
                    : s.t('មិនទាន់មានគណនី? ចុះឈ្មោះថ្មី',
                        "Don't have an account? Register"),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lightbulb_outline_rounded,
                    size: 15, color: Colors.grey),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    s.t(
                      'គន្លឹះសាកល្បង៖ ប្រើអ៊ីមែលដែលមានពាក្យ "admin" ដើម្បីចូលផ្ទាំង Admin Dashboard',
                      'Demo tip: Sign in with an email containing "admin" to access Admin Dashboard.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
