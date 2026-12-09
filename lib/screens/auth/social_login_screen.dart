import 'package:flutter/material.dart';

import '../../core/app_routes.dart';
import '../../core/session.dart';
import '../../core/ui_helpers.dart';
import '../../models/models.dart';
import '../../widgets/responsive_body.dart';
import '../../widgets/social_sign_in.dart';
import '../../state/app_state.dart';

/// A DEMO sign-in page that looks like Google, Apple or Facebook. Nothing is sent
/// anywhere: pick a sample account and the app signs you in as that person.
/// Real social sign-in will be added with Supabase in the final project.
class SocialLoginScreen extends StatefulWidget {
  const SocialLoginScreen({super.key, required this.provider});

  final String provider; // Google, Apple or Facebook

  @override
  State<SocialLoginScreen> createState() => _SocialLoginScreenState();
}

class _SocialLoginScreenState extends State<SocialLoginScreen> {
  void _signIn(String username) {
    final user = AppState.instance.loginAsDemo(username);
    if (user == null) {
      showMessage(context, 'This demo account is not available', error: true);
      return;
    }
    Session.afterLogin(user);
    showMessage(context, 'Signed in with ${widget.provider} (demo) as ${user.name}.');
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.passenger, (route) => false);
  }

  String? _selected;

  @override
  Widget build(BuildContext context) {
    final accounts = AppState.instance.users.where(
      (u) => u.role == UserRole.passenger && !u.suspended,
    ).toList();
    final apple = widget.provider == 'Apple';
    final google = widget.provider == 'Google';
    final accent = google ? const Color(0xFF174EA6)
        : apple ? Colors.black : const Color(0xFF1459B8);
    final selected = accounts.isEmpty ? null : accounts.firstWhere(
      (u) => u.username == _selected, orElse: () => accounts.first,
    );
    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.light),
    );
    return Theme(
      data: theme,
      child: Scaffold(
        backgroundColor: google ? Colors.white
            : apple ? const Color(0xFFF2F2F7) : const Color(0xFFEFF4FC),
        appBar: AppBar(
          title: const Text('Salone Transport Hub'),
          backgroundColor: Colors.transparent,
          foregroundColor: const Color(0xFF202124),
        ),
        body: SafeArea(
          child: ResponsiveBody(maxWidth: 480, child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: const Color(0xFFDADCE0)),
                  borderRadius: BorderRadius.circular(apple ? 24 : 14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: google ? Alignment.centerLeft : Alignment.center,
                      child: IconTheme(data: IconThemeData(color: accent),
                          child: ProviderMark(provider: widget.provider)),
                    ),
                    const SizedBox(height: 14),
                    Text(google ? 'Choose an account'
                        : apple ? 'Continue with Apple' : 'Continue with Facebook',
                      textAlign: google ? TextAlign.left : TextAlign.center,
                      style: TextStyle(fontSize: 25, fontWeight: FontWeight.w700,
                          color: apple || google ? Colors.black87 : accent)),
                    const SizedBox(height: 8),
                    Text('Preview sign-in with a sample passenger account.',
                        textAlign: google ? TextAlign.left : TextAlign.center),
                    const SizedBox(height: 20),
                    if (selected == null) const Text('No sample passengers are available.')
                    else if (google)
                      for (final user in accounts) ...[
                        const Divider(height: 1),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(child: Text(user.initials)),
                          title: Text(user.name),
                          subtitle: Text('${user.username}@demo.example'),
                          onTap: () => _signIn(user.username),
                        ),
                      ]
                    else ...[
                      if (!apple) ...[
                        CircleAvatar(radius: 32, backgroundColor: const Color(0xFFE7F0FF),
                            child: Text(selected.initials, style: TextStyle(color: accent, fontSize: 24))),
                        const SizedBox(height: 8),
                        Text(selected.name, textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                        const SizedBox(height: 16),
                      ],
                      DropdownButtonFormField<String>(
                        value: selected.username,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: apple ? 'Sample Apple account' : 'Switch sample profile',
                          border: const OutlineInputBorder(),
                        ),
                        items: [
                          for (final user in accounts)
                            DropdownMenuItem(value: user.username, child: Text(user.name)),
                        ],
                        onChanged: (value) => setState(() => _selected = value),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: accent, foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(apple ? 14 : 8)),
                        ),
                        onPressed: () => _signIn(selected.username),
                        child: Text(apple ? 'Continue' : 'Continue as ${selected.name.split(' ').first}'),
                      ),
                    ],
                  ],
                ),
              ),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Back')),
            ],
          )),
        ),
      ),
    );
  }
}