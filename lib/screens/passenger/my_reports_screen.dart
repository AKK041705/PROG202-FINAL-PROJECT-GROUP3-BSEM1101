import '../../services/auth_service.dart';
import '../common/live_reports.dart';
import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../state/app_state.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_top_bar.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/responsive_body.dart';
import '../../widgets/status_chip.dart';

class MyReportsScreen extends StatelessWidget {
  const MyReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    if(AuthService.enabled) return Scaffold(appBar: AppBar(title:const Text('My fare reports')),body:const LiveReports());
    final state = AppState.instance;
    return Scaffold(
      appBar: const AppTopBar(title: 'My fare reports'),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: state,
          builder: (context, _) {
            final reports = state.reportsOfPassenger(state.currentUser!.username);
            return RefreshIndicator(
              color: AppColors.green,
              onRefresh: () async => state.refresh(),
              child: ResponsiveBody(
                scroll: false,
                child: reports.isEmpty
                    ? ListView(
                  children: const [
                    EmptyState(
                      icon: Icons.flag_outlined,
                      title: 'No reports yet',
                      message: 'Reports you send about unusual fares will appear here.',
                    ),
                  ],
                )
                    : ListView(
                  children: [
                    for (final r in reports)
                      AppCard(
                        onTap: () => openPassengerReport(context, r.id),
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${r.id}  |  ${r.mode}',
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                StatusChip.report(r.status),
                              ],
                            ),
                            const SizedBox(height: 8),
                            InfoRow('Route', r.route),
                            const Align(
                              alignment: Alignment.centerRight,
                              child: Text('View report  ›'),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

void openPassengerReport(BuildContext context, String id) {
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => PassengerReportDetails(reportId: id),
  ));
}

class PassengerReportDetails extends StatelessWidget {
  const PassengerReportDetails({super.key, required this.reportId});
  final String reportId;

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    return Scaffold(
      appBar: AppTopBar(title: reportId),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: state,
          builder: (context, _) {
            final report = state.reportById(reportId);
            if (report == null || report.passenger != state.currentUser?.username) {
              return const EmptyState(icon: Icons.flag_outlined,
                  title: 'Report unavailable', message: 'Return to My fare reports.');
            }
            return ResponsiveBody(child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StatusChip.report(report.status),
                    const SizedBox(height: 12),
                    InfoRow('Route', report.route),
                    InfoRow('Transport', report.mode),
                    InfoRow('You paid', 'NLe ${report.reported.toStringAsFixed(1)}'),
                    InfoRow('System fare', report.systemFare),
                    InfoRow('Description', report.note),
                  ],
                )),
                const SectionTitle('Administrator response'),
                NoteBox(icon: Icons.reply, text: report.response.trim().isEmpty
                    ? 'No message from the administrator yet.' : report.response),
              ],
            ));
          },
        ),
      ),
    );
  }
}