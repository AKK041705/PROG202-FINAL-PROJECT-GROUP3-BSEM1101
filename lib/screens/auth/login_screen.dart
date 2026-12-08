import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/app_routes.dart';
import '../../core/session.dart';
import '../../core/ui_helpers.dart';
import '../../core/validators.dart';
import '../../services/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;
import '../../state/app_state.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/app_top_bar.dart';
import '../../widgets/logo_widgets.dart';
import '../../widgets/social_sign_in.dart';
import '../../widgets/responsive_body.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _hidePassword = true;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool _busy = false;

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final user = AuthService.enabled
          ? await Session.auth.signIn(_usernameController.text, _passwordController.text)
          : AppState.instance.login(_usernameController.text, _passwordController.text);
      if (!mounted) return;
      if (user == null) {
        showMessage(context, AppState.instance.loginError ?? 'Wrong username or password', error: true);
        return;
      }
      Session.afterLogin(user);
      Navigator.pushNamedAndRemoveUntil(context, Session.dashboard(user), (route) => false);
    } on AuthException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    } catch (_) {
      if (mounted) showMessage(context, 'Could not load your account. Check your connection and try again.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showPasswordHelp() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const _ForgotPasswordScreen(),
    ));
  }

  void _fillDemo(String username, String password) {
    setState(() {
      _usernameController.text = username;
      _passwordController.text = password;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(canPop: !_busy, child: Scaffold(
      appBar: const AppTopBar(title: 'Log in'),
      body: SafeArea(
        child: ResponsiveBody(
          maxWidth: 480,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: AppLogo(size: 84)),
                const SizedBox(height: 16),
                const Text(
                  'Welcome back',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 20),
                AppTextField(
                  controller: _usernameController,
                  label: AuthService.enabled ? 'Email address' : 'Username',
                  keyboardType: AuthService.enabled ? TextInputType.emailAddress : TextInputType.text,
                  icon: Icons.person_outline,
                  validator: (v) => Validators.required(v, AuthService.enabled ? 'Email address' : 'Username'),
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _passwordController,
                  label: 'Password',
                  icon: Icons.lock_outline,
                  obscureText: _hidePassword,
                  textInputAction: TextInputAction.done,
                  validator: (v) => Validators.required(v, 'Password'),
                  onSubmitted: (_) => _submit(),
                  suffix: IconButton(
                    tooltip: _hidePassword ? 'Show password' : 'Hide password',
                    icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _hidePassword = !_hidePassword),
                  ),
                ),
                if (!AuthService.enabled) Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _showPasswordHelp,
                    child: const Text('Forgot password?'),
                  ),
                ),
                PrimaryButton(label: _busy ? 'Signing in…' : 'Log in', icon: Icons.login, onPressed: _busy ? null : _submit),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.register),
                  child: const Text('No account yet? Create one'),
                ),
                if (!AuthService.enabled) ...[
                  const SizedBox(height: 12),
                  const SocialSignInRow(heading: 'Or log in with'),
                  const SizedBox(height: 16),
                  AppCard(
                    color: AppColors.surface,
                    padding: EdgeInsets.zero,
                    child: ExpansionTile(
                      title: const Text('Demo accounts'),
                      iconColor: AppColors.green,
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _DemoChip('Administrator', () => _fillDemo('admin', 'admin123')),
                            _DemoChip('Passenger Amina', () => _fillDemo('amina', '1234')),
                            _DemoChip('Passenger Mohamed', () => _fillDemo('mohamed', '1234')),
                            _DemoChip('Visitor Sarah (UK)', () => _fillDemo('sarah', '1234')),
                            _DemoChip('Okada rider', () => _fillDemo('rider1', '1234')),
                            _DemoChip('Kekeh rider', () => _fillDemo('kekeh1', '1234')),
                            _DemoChip('Taxi driver 1', () => _fillDemo('taxi1', '1234')),
                            _DemoChip('Taxi driver 2', () => _fillDemo('taxi2', '1234')),
                            _DemoChip('Bus driver', () => _fillDemo('bus1', '1234')),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Tap an account to fill in the demo login details.',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ));
  }
}

class _DemoChip extends StatelessWidget {
  const _DemoChip(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(label, style: TextStyle(color: AppColors.green, fontWeight: FontWeight.w600)),
      backgroundColor: AppColors.surface,
      side: BorderSide(color: AppColors.green),
      onPressed: onTap,
    );
  }
}

class _ForgotPasswordScreen extends StatefulWidget {
  const _ForgotPasswordScreen();

  @override
  State<_ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<_ForgotPasswordScreen> {
  final form = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    void submit() {
      if (form.currentState?.validate() != true) return;
      FocusScope.of(context).unfocus();
      showMessage(context, 'Email delivery is unavailable in this preview.');
    }

    return Scaffold(
      appBar: const AppTopBar(title: 'Account recovery'),
      body: SafeArea(
        child: ResponsiveBody(
          maxWidth: 480,
          child: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerLeft,
                  child: CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.greenTint,
                    child: Icon(Icons.lock_reset, size: 32, color: AppColors.green),
                  ),
                ),
                const SizedBox(height: 20),
                Text('Reset your password', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                const Text('Enter the email address linked to your Salone Transport Hub account.'),
                const SizedBox(height: 24),
                TextFormField(
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    labelText: 'Email address',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    if (email.isEmpty) return 'Enter your email address.';
                    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
                      return 'Enter a valid email address.';
                    }
                    return null;
                  },
                  onFieldSubmitted: (_) => submit(),
                ),
                const SizedBox(height: 20),
                PrimaryButton(label: 'Send reset link', onPressed: submit),
                const SizedBox(height: 8),
                Text('Preview only. Email delivery is unavailable.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary)),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Back to login'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}