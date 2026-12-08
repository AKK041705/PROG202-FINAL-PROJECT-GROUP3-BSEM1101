import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/app_routes.dart';
import '../../services/currency_service.dart';
import '../../state/app_state.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_top_bar.dart';
import '../../widgets/common_widgets.dart';

/// Demo payment: choose a method, confirm, see processing, then success.
/// No real money is taken.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.requestId});

  final String requestId;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  static const methods = {
    'Cash': Icons.payments_outlined,
    'Mobile money': Icons.phone_android,
    'Card': Icons.credit_card,
  };
  String _selected = 'Cash';
  String _wallet = 'Orange Money';

  String get _method => switch (_selected) {
    'Mobile money' => _wallet,
    'Card' => 'Card ending in 4242',
    _ => 'Cash to driver',
  };

  Future<void> _pay() async {
    final state = AppState.instance;
    final request = state.requestById(widget.requestId);

    if (request == null || request.payAmount == null) return;

    final amount = CurrencyService.money(
      request.payAmount!,
      request.payCurrency,
    );

    // 1. Confirm payment
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Confirm payment',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              amount,
              style: TextStyle(
                color: AppColors.green,
                fontSize: 28,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 16),
            InfoRow('Payment method', _method),
            const SizedBox(height: 6),
            InfoRow(
              'Trip',
              '${request.pickup} to ${request.destination}',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.green,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Yes, pay'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    // 2. Processing payment
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            SizedBox(
              width: 46,
              height: 46,
              child: CircularProgressIndicator(
                color: AppColors.green,
                strokeWidth: 4,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Processing payment',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              amount,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Please wait...',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );

    await Future<void>.delayed(const Duration(milliseconds: 1600));

    if (!mounted) return;

    Navigator.pop(context);
    state.payRequest(request, _method);

    // 3. Payment successful
    final wantsReceipt = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: AppColors.successTint,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_circle,
                color: AppColors.success,
                size: 42,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Payment successful!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 19,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              amount,
              style: TextStyle(
                color: AppColors.green,
                fontWeight: FontWeight.w900,
                fontSize: 25,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Your demo payment has been recorded.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Would you like a receipt?',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              'No, thanks',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.green,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('View receipt'),
          ),
        ],
      ),
    );

    if (!mounted) return;

    if (wantsReceipt == true) {
      Navigator.pushReplacementNamed(
        context,
        AppRoutes.receipt,
        arguments: request.id,
      );
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;

    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final request = state.requestById(widget.requestId);

        if (request == null || request.payAmount == null) {
          return Scaffold(
            backgroundColor: AppColors.background,
            appBar: const AppTopBar(title: 'Payment'),
            body: const EmptyState(
              icon: Icons.payments_outlined,
              title: 'Nothing to pay here',
              message:
              'This fare is agreed with the driver, so there is no amount to pay in the app.',
            ),
          );
        }

        final amount = CurrencyService.money(
          request.payAmount!,
          request.payCurrency,
        );

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: const AppTopBar(title: 'Payment'),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(amount, style: TextStyle(color: AppColors.textPrimary,
                    fontSize: 32, fontWeight: FontWeight.w800)),
                Text('${request.pickup} → ${request.destination} · ${request.id}'),
                const SectionTitle('Payment method'),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final entry in methods.entries)
                      ChoiceChip(
                        avatar: Icon(entry.value, size: 18),
                        label: Text(entry.key),
                        selected: _selected == entry.key,
                        onSelected: (_) => setState(() => _selected = entry.key),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_selected == 'Card')
                  _DemoCard(holder: state.currentUser?.name ?? 'Sample passenger')
                else if (_selected == 'Mobile money')
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('Choose your wallet', style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 17)),
                        for (final wallet in const ['Orange Money', 'Afrimoney'])
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor: wallet == 'Orange Money'
                                  ? const Color(0xFFFF7900) : const Color(0xFF7E191E),
                              foregroundColor: wallet == 'Orange Money' ? Colors.black : Colors.white,
                              child: const Icon(Icons.account_balance_wallet_outlined),
                            ),
                            title: Text(wallet),
                            trailing: Icon(_wallet == wallet
                                ? Icons.radio_button_checked : Icons.radio_button_off),
                            selected: _wallet == wallet,
                            onTap: () => setState(() => _wallet = wallet),
                          ),
                      ],
                    ),
                  )
                else
                  const AppCard(child: Text('Pay the driver in cash when you travel.')),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: 'Pay $amount',
                  icon: Icons.payments_outlined,
                  onPressed: _pay,
                ),
                const SizedBox(height: 8),
                const Text('Demo payment only. No money is transferred.',
                    textAlign: TextAlign.center),
                // Trip information
                const SectionTitle('Trip information'),

                AppCard(
                  child: Column(
                    children: [
                      InfoRow(
                        'Pickup',
                        request.pickup,
                      ),
                      const Divider(height: 18),
                      InfoRow(
                        'Destination',
                        request.destination,
                      ),
                      const Divider(height: 18),
                      InfoRow(
                        'Transport',
                        request.mode,
                      ),
                      const Divider(height: 18),
                      InfoRow(
                        'Fare (NLe)',
                        request.fareText,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

              ],
            ),
          ),
        );
      },
    );
  }
}

class _DemoCard extends StatelessWidget {
  const _DemoCard({required this.holder});

  final String holder;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF224F42), Color(0xFF102A33)],
        ),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(color: Colors.white, fontSize: 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(children: [
              Expanded(child: Text('Salone Transport Hub',
                  style: TextStyle(fontWeight: FontWeight.w700))),
              Icon(Icons.contactless_outlined, color: Colors.white),
            ]),
            const SizedBox(height: 12),
            const Icon(Icons.sim_card_outlined, color: Color(0xFFE5C780), size: 30),
            const SizedBox(height: 8),
            const FittedBox(fit: BoxFit.scaleDown, child: Text('••••   ••••   ••••   4242',
                style: TextStyle(fontSize: 22, letterSpacing: 1.4))),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: Text(holder)),
              const SizedBox(width: 8),
              const Text('DEMO CARD', style: TextStyle(fontSize: 12)),
            ]),
          ],
        ),
      ),
    );
  }
}