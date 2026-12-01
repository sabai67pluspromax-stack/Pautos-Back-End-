import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../auth_state.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _plate = TextEditingController();

  String _role = 'customer';
  bool _busy = false;
  String? _error;
  Map<String, String> _fieldErrors = {};

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _confirm, _plate]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v, String message) =>
      (v == null || v.trim().isEmpty) ? message : null;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = {};
    });
    final data = <String, dynamic>{
      'role': _role,
      'full_name': _name.text.trim(),
      'email': _email.text.trim(),
      'phone': _phone.text.trim(),
      'password': _password.text,
      'confirm_password': _confirm.text,
      if (_role == 'rider') 'plate_number': _plate.text.trim(),
    };
    try {
      await context.read<AuthState>().register(data);
      // The login gate now shows the home screen. Close this page so it isn't left on top.
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.fields.isEmpty ? e.message : 'Please fix the highlighted fields.';
          _fieldErrors = e.fields;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rider = _role == 'rider';
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Create account', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: const [ThemeToggleButton(), SizedBox(width: 8)],
      ),
      extendBodyBehindAppBar: false,
      body: GlowBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AuthHeader(
                      icon: Icons.person_add_alt_1_outlined,
                      title: 'Join PaUtos',
                      subtitle: 'Order errands, or deliver them and earn.',
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: _RoleChoice(
                            label: 'Customer',
                            icon: Icons.shopping_bag_outlined,
                            selected: !rider,
                            onTap: () => setState(() => _role = 'customer'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _RoleChoice(
                            label: 'Rider',
                            icon: Icons.two_wheeler,
                            selected: rider,
                            onTap: () => setState(() => _role = 'rider'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      child: Form(
                        key: _form,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_error != null) ErrorBanner(_error!),
                            AppTextField(
                              controller: _name,
                              label: 'Full name',
                              icon: Icons.person_outline,
                              textCapitalization: TextCapitalization.words,
                              errorText: _fieldErrors['full_name'],
                              validator: (v) => _required(v, 'Enter your name'),
                            ),
                            const SizedBox(height: 14),
                            AppTextField(
                              controller: _email,
                              label: 'Email',
                              icon: Icons.mail_outline,
                              keyboardType: TextInputType.emailAddress,
                              errorText: _fieldErrors['email'],
                              validator: (v) => (v == null || !v.contains('@'))
                                  ? 'Enter a valid email'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                            AppTextField(
                              controller: _phone,
                              label: 'Mobile number',
                              hint: '09171234567',
                              icon: Icons.phone_outlined,
                              keyboardType: TextInputType.phone,
                              errorText: _fieldErrors['phone'],
                              validator: (v) => _required(v, 'Enter your mobile number'),
                            ),
                            if (rider) ...[
                              const SizedBox(height: 14),
                              AppTextField(
                                controller: _plate,
                                label: 'Motorcycle plate number',
                                helper: 'PaUtos accepts motorcycle riders only.',
                                icon: Icons.tag,
                                textCapitalization: TextCapitalization.characters,
                                errorText: _fieldErrors['plate_number'],
                                validator: (v) => _required(v, 'Enter your plate number'),
                              ),
                            ],
                            const SizedBox(height: 14),
                            PasswordField(
                              controller: _password,
                              label: 'Password',
                              helper: 'At least 8 characters, with letters and numbers.',
                              errorText: _fieldErrors['password'],
                              validator: (v) => _required(v, 'Choose a password'),
                            ),
                            const SizedBox(height: 14),
                            PasswordField(
                              controller: _confirm,
                              label: 'Confirm password',
                              errorText: _fieldErrors['confirm_password'],
                              textInputAction: TextInputAction.done,
                              validator: (v) =>
                                  v != _password.text ? 'Passwords do not match' : null,
                              onSubmitted: _submit,
                            ),
                            const SizedBox(height: 20),
                            PrimaryButton(
                              label: 'Create account',
                              busy: _busy,
                              onPressed: _submit,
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
}

/// Big tappable Customer / Rider choice.
class _RoleChoice extends StatelessWidget {
  const _RoleChoice({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(14);
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: radius,
          color: selected ? c.orange.withValues(alpha: 0.14) : c.surface,
          border: Border.all(
            color: selected ? c.orange : c.line,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              children: [
                Icon(icon, color: selected ? c.orangeText : c.muted),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: selected ? c.orangeText : c.text2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
