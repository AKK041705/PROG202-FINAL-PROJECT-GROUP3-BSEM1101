import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../models/models.dart';
import '../admin/admin_fares_view.dart';
import '../../core/app_palette.dart';
import '../../core/app_preferences.dart';
import '../../services/currency_service.dart';
import '../../core/ui_helpers.dart';
import '../../state/app_state.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_top_bar.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/responsive_body.dart';

/// Appearance (light or dark, accent colour) and the currency shown beside prices.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = AppPreferences.instance;
    return ListenableBuilder(
      listenable: prefs,
      builder: (context, _) {
        final user = AppState.instance.currentUser;
        final example = CurrencyService.secondary(12.0, prefs.currency);
        return Scaffold(
          appBar: const AppTopBar(title: 'Settings'),
          body: SafeArea(
            child: ResponsiveBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: AppColors.greenTint,
                      child: Icon(Icons.person_outline, color: AppColors.textPrimary),
                    ),
                    title: Text(user?.name ?? 'Guest'),
                    subtitle: Text(user == null
                        ? 'Preferences apply until you sign in.'
                        : 'Personal preferences for this demo session.'),
                  ),
                  if (user?.role == UserRole.administrator) ...[
                    const SectionTitle('Platform settings'),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: ListTile(
                        leading: const Icon(Icons.payments_outlined),
                        title: const Text('Manage published fares'),
                        subtitle: const Text('Edit the fares passengers see for each transport mode.'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => const Scaffold(
                            appBar: AppTopBar(title: 'Manage published fares'),
                            body: SafeArea(child: AdminFaresView()),
                          ),
                        )),
                      ),
                    ),
                  ],
                  const SectionTitle('Appearance'),
                  AppCard(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                      secondary: Icon(
                        prefs.dark ? Icons.dark_mode : Icons.light_mode,
                        color: AppColors.green,
                      ),
                      title: const Text('Dark mode', style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        prefs.dark ? 'Dark theme is on' : 'Light theme is on',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      value: prefs.dark,
                      onChanged: prefs.setDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Accent colour', style: TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 14,
                          runSpacing: 12,
                          children: [
                            for (final option in AccentOption.values)
                              _AccentDot(
                                option: option,
                                selected: option == prefs.accent,
                                onTap: () => prefs.setAccent(option),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SectionTitle('Prices'),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Also show prices in',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Choose a currency to show an estimate alongside fares in leones.',
                          style: TextStyle(color: AppColors.textSecondary, height: 1.35),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final code in CurrencyService.options)
                              ChoiceChip(
                                label: Text(code == 'NLe' ? 'NLe only' : CurrencyService.label(code)),
                                selected: prefs.currency == code,
                                selectedColor: AppColors.greenDark,
                                backgroundColor: AppColors.surface,
                                side: BorderSide(color: AppColors.border),
                                labelStyle: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: prefs.currency == code ? Colors.white : AppColors.textPrimary,
                                ),
                                showCheckmark: false,
                                onSelected: (_) => prefs.setCurrency(code),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          example == null
                              ? 'Fare preview · NLe 12.0'
                              : 'Fare preview · NLe 12.0 ($example)',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SecondaryButton(
                    label: 'Restore personal defaults',
                    icon: Icons.restart_alt,
                    onPressed: () async {
                      final ok = await confirmAction(
                        context,
                        title: 'Restore personal defaults?',
                        message: 'Use light mode, a green accent and ${user?.homeCurrency ?? 'NLe'} for displayed fares?',
                        confirmLabel: 'Restore',
                      );
                      if (!ok || !context.mounted) return;
                      prefs.restoreDefaults();
                      showMessage(context, 'Appearance and currency restored.');
                    },
                  ),
                  const SizedBox(height: 12),
                  ExpansionTile(
                    title: const Text('About currency estimates'),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    children: [
                      Text('Fare estimates use reference rates dated ${CurrencyService.ratesDate}. '
                          'The currency you choose at checkout is recorded on the receipt.'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AccentDot extends StatelessWidget {
  const _AccentDot({required this.option, required this.selected, required this.onTap});

  final AccentOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: option.swatch,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? AppColors.textPrimary : AppColors.border,
                width: selected ? 3 : 1,
              ),
            ),
            child: selected ? const Icon(Icons.check, color: Colors.white) : null,
          ),
          const SizedBox(height: 4),
          Text(option.label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}