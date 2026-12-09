import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../services/auth_service.dart';
import '../common/live_rides_view.dart';
import '../../core/app_routes.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/request_card.dart';
import '../../widgets/responsive_body.dart';

/// Driver tab: pending requests that match the driver's vehicle type.
class DriverRequestsView extends StatefulWidget {
  const DriverRequestsView({super.key});

  @override
  State<DriverRequestsView> createState() => _DriverRequestsViewState();
}

class _DriverRequestsViewState extends State<DriverRequestsView> {
  bool _nowOnly = false;

  @override
  Widget build(BuildContext context) {
    if (AuthService.enabled) return const LiveRidesView(board: 'incoming');
    final state = AppState.instance;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final driver = state.currentUser!;
        final items = state.incomingFor(driver).where((r) => !_nowOnly || !r.isScheduled).toList();
        return RefreshIndicator(
          color: AppColors.green,
          onRefresh: () async => state.refresh(),
          child: ResponsiveBody(
            scroll: false,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (!driver.verified)
                  NoteBox(
                    text: 'Your account is waiting for verification by the administrator. '
                        'You cannot receive requests yet.',
                    icon: Icons.hourglass_top,
                    color: AppColors.amber,
                    background: AppColors.amberTint,
                  )
                else ...[
                  Text(
                    '${driver.driverType} requests (${items.length})',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilterChip(label: const Text('Immediate pickups only'),
                      selected: _nowOnly,
                      onSelected: (selected) => setState(() => _nowOnly = selected)),
                  ),
                  if (items.isNotEmpty)
                    Text('Select a ride to accept or decline it.', style: TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: 12),
                  if (items.isEmpty)
                    EmptyState(
                      icon: Icons.inbox_outlined,
                      title: 'No pending requests',
                      message: _nowOnly ? 'Turn off the filter to see scheduled trips.' : 'New requests from passengers appear here.',
                    ),
                  for (final r in items)
                    RequestCard(
                      request: r,
                      subtitle: [
                        state.findUser(r.passenger)?.name ?? r.passenger,
                        if (!r.isScheduled) 'Pickup now',
                        r.fareText,
                      ].join(' · '),
                      onTap: () => Navigator.pushNamed(context, AppRoutes.requestDetails, arguments: r.id),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
