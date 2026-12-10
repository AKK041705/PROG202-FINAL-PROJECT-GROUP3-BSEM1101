import 'activity_detail.dart';
import '../../services/auth_service.dart';
import '../../services/trip_sync.dart';
import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/app_routes.dart';
import '../../models/models.dart';
import '../../services/currency_service.dart';
import '../../state/app_state.dart';
import '../../widgets/app_card.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/request_card.dart';
import '../../widgets/responsive_body.dart';
import '../../widgets/status_chip.dart';

/// Administrator home: what needs attention, key numbers and simple charts.
class AdminDashboardView extends StatelessWidget {
  const AdminDashboardView({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        if (AuthService.enabled) {
          final sync=TripSync.instance;
          final report=sync.boards['overview'];
          if(report==null && sync.error==null) return const Center(child:CircularProgressIndicator());
          return RefreshIndicator(onRefresh:sync.refresh,child:ListView(padding:const EdgeInsets.all(16),physics:const AlwaysScrollableScrollPhysics(),children:[
            const SectionTitle('Administrator dashboard'),
            if(sync.error!=null) TextButton(onPressed:sync.refresh,child:Text(sync.error!)),
            if(report!=null && report.isNotEmpty) GridView.count(crossAxisCount:2,shrinkWrap:true,
              physics:const NeverScrollableScrollPhysics(),crossAxisSpacing:10,mainAxisSpacing:10,childAspectRatio:1.5,
              children:[
                for(final item in report.first.entries) StatCard(label:item.key,value:item.value.toString(),
                  icon:switch(item.key){
                    'Passengers'=>Icons.people_outline,
                    'Total rides'||'Completed rides'=>Icons.route_outlined,
                    'Open fare reports'=>Icons.flag_outlined,
                    _=>Icons.badge_outlined,
                  },
                  onTap:(){
                    if(item.key=='Passengers'){ Navigator.pushNamed(context,AppRoutes.adminPassengers); }
                    else if(item.key=='Open fare reports'){ onOpenTab(3); }
                    else if(item.key.endsWith('rides')){Navigator.pushNamed(context,AppRoutes.adminRequests,
                      arguments:item.key=='Completed rides'?'Completed':'All');}
                    else {onOpenTab(1);}
                  }),
              ]),
            ListTile(leading:const Icon(Icons.payments_outlined),title:const Text('Recent transactions'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const TransactionMonitor()))),
            const SectionTitle('Recent audit activity'),
            for(final r in sync.boards['audit'] ?? <Map<String,dynamic>>[]) ListTile(
              trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>ActivityDetail(entry:r))),
              title:Text("${r['action']} · ${r['table_name']} #${r['record_id'] ?? ''}"),
              subtitle:Text(DateTime.parse(r['created_at']).toLocal().toString().split('.').first)),
          ]));
        }
        final drivers = state.drivers;
        final waiting = drivers.where((d) => !d.verified).length;
        final passengers = state.users.where((u) => u.role == UserRole.passenger).length;
        int count(RequestStatus s) => state.requests.where((r) => r.status == s).length;
        final pendingReports = state.reports.where((r) => r.status == ReportStatus.pendingReview).length;
        final pendingRequests = count(RequestStatus.pending);
        final totalRequests = state.requests.length;
        final recent = state.requests.reversed.take(3).toList();
        final recentReports = state.reports.reversed.take(2).toList();

        final payments = <String, double>{};
        final paymentCounts = <String, int>{};
        for (final r in state.requests) {
          if (r.status == RequestStatus.cancelled || r.payAmount == null) continue;
          payments[r.payCurrency] = (payments[r.payCurrency] ?? 0) + r.payAmount!;
          paymentCounts[r.payCurrency] = (paymentCounts[r.payCurrency] ?? 0) + 1;
        }

        final sources = <String, int>{};
        for (final t in state.tariffs) {
          sources[t.source] = (sources[t.source] ?? 0) + 1;
        }

        return ResponsiveBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: AppColors.greenDark, borderRadius: BorderRadius.circular(18)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Administrator dashboard',
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${drivers.length} drivers  |  $totalRequests requests  |  ${state.reports.length} reports',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
              const SectionTitle('Needs your attention'),
              if (waiting == 0 && pendingReports == 0 && pendingRequests == 0)
                NoteBox(
                  text: 'All caught up. Nothing is waiting for you.',
                  icon: Icons.check_circle_outline,
                  color: AppColors.success,
                  background: AppColors.successTint,
                ),
              if (waiting > 0)
                AttentionTile(
                  icon: Icons.badge_outlined,
                  text: 'Drivers waiting for verification',
                  count: waiting,
                  onTap: () => onOpenTab(1),
                ),
              if (pendingReports > 0)
                AttentionTile(
                  icon: Icons.flag_outlined,
                  text: 'Fare reports to review',
                  count: pendingReports,
                  onTap: () => onOpenTab(3),
                ),
              if (pendingRequests > 0)
                AttentionTile(
                  icon: Icons.hourglass_top,
                  text: 'Requests still waiting for a driver',
                  count: pendingRequests,
                  onTap: () => Navigator.pushNamed(context, AppRoutes.adminRequests, arguments: 'Pending'),
                ),
              const SectionTitle('Overview'),
              GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 200,
                  mainAxisExtent: 140,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                children: [
                  StatCard(
                    label: 'Passengers',
                    value: '$passengers',
                    icon: Icons.people_outline,
                    onTap: () => Navigator.pushNamed(context, AppRoutes.adminPassengers),
                  ),
                  StatCard(
                    label: 'Verified drivers',
                    value: '${drivers.length - waiting}',
                    icon: Icons.verified_outlined,
                    onTap: () => onOpenTab(1),
                  ),
                  StatCard(
                    label: 'Fare records',
                    value: '${state.tariffs.length}',
                    icon: Icons.payments_outlined,
                    onTap: () => onOpenTab(2),
                  ),
                  StatCard(
                    label: 'Requests',
                    value: '$totalRequests',
                    icon: Icons.list_alt,
                    onTap: () => Navigator.pushNamed(context, AppRoutes.adminRequests, arguments: 'All'),
                  ),
                  StatCard(
                    label: 'Completed trips',
                    value: '${count(RequestStatus.completed)}',
                    icon: Icons.flag_circle_outlined,
                    onTap: () => Navigator.pushNamed(context, AppRoutes.adminRequests, arguments: 'Completed'),
                  ),
                  StatCard(
                    label: 'Fare reports',
                    value: '${state.reports.length}',
                    icon: Icons.flag_outlined,
                    onTap: () => onOpenTab(3),
                  ),
                ],
              ),
              const SectionTitle('Requests by status'),
              AppCard(
                child: Column(
                  children: [
                    BarRow(label: 'Pending', value: count(RequestStatus.pending), total: totalRequests, color: AppColors.amber),
                    BarRow(label: 'Awaiting passenger', value: count(RequestStatus.awaitingPassenger), total: totalRequests, color: AppColors.info),
                    BarRow(label: 'Confirmed', value: count(RequestStatus.confirmed), total: totalRequests, color: AppColors.green),
                    BarRow(label: 'Completed', value: count(RequestStatus.completed), total: totalRequests, color: AppColors.success),
                    BarRow(label: 'Cancelled', value: count(RequestStatus.cancelled), total: totalRequests, color: AppColors.red),
                  ],
                ),
              ),
              const SectionTitle('Expected payments by currency'),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (payments.isEmpty) const Text('No payments yet.'),
                    for (final entry in payments.entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${entry.key}  (${paymentCounts[entry.key]} request(s))',
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                            Text(
                              CurrencyService.money(entry.value, entry.key),
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      'Each currency is added up on its own. Nothing is converted to leones.',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SectionTitle('Fare records by source'),
              AppCard(
                child: Column(
                  children: [
                    for (final entry in sources.entries)
                      BarRow(
                        label: entry.key,
                        value: entry.value,
                        total: state.tariffs.length,
                        color: entry.key == 'Administrator update' ? AppColors.info : AppColors.green,
                      ),
                  ],
                ),
              ),
              const SectionTitle('Recent requests'),
              if (recent.isEmpty)
                const EmptyState(
                  icon: Icons.inbox_outlined,
                  title: 'No requests yet',
                  message: 'Requests from passengers will appear here.',
                ),
              for (final r in recent)
                RequestCard(
                  request: r,
                  onTap: () => Navigator.pushNamed(context, AppRoutes.requestDetails, arguments: r.id),
                ),
              SectionTitle('Latest fare reports', actionLabel: 'See all', onAction: () => onOpenTab(3)),
              if (recentReports.isEmpty) const NoteBox(text: 'No fare reports yet.'),
              for (final r in recentReports)
                AppCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  onTap: () => Navigator.pushNamed(context, AppRoutes.reviewReport, arguments: r.id),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${r.id}  |  ${r.mode}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(r.route, style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                          ],
                        ),
                      ),
                      StatusChip.report(r.status),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}