import '../../services/auth_service.dart';
import '../../services/trip_sync.dart';
import '../../core/session.dart';
import 'live_rides_view.dart';
import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/app_routes.dart';
import '../../state/app_state.dart';
import '../../models/models.dart';
import '../passenger/my_reports_screen.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_top_bar.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/responsive_body.dart';

/// List of notifications. Pull down to refresh, like checking for a new grade.
class NotificationsView extends StatelessWidget {
  const NotificationsView({super.key});

  String _time(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final username = state.currentUser?.username;
        if (username == null) return const SizedBox.shrink();
        if (AuthService.enabled) {
          final sync = TripSync.instance;
          final items = sync.boards['inbox'];
          if (items == null && sync.error == null) return const Center(child:CircularProgressIndicator());
          return RefreshIndicator(onRefresh:sync.refresh,child:ListView(physics:const AlwaysScrollableScrollPhysics(),children:[
            if (sync.error != null) TextButton(onPressed:sync.refresh,child:Text(sync.error!)),
            if (items?.isEmpty == true) const ListTile(title:Text('No notifications yet')),
            for (final n in items ?? <Map<String,dynamic>>[]) ListTile(
              leading:Icon(n['is_read']==true ? Icons.notifications_none : Icons.notifications_active),
              title:Text(n['message'] as String),onTap:() async {
                try {
                  await Session.auth.client.from('notifications').update({'is_read':true}).eq('notification_id',n['notification_id']);
                  if (!context.mounted) return;
                  final board = state.currentUser?.role==UserRole.passenger ? 'passenger'
                    : (n['message'] as String).startsWith('New ') ? 'incoming' : 'trips';
                  if (n['request_id'] != null) {
                    Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>Scaffold(appBar:AppBar(title:const Text('Ride')),body:LiveRidesView(board:board, selectedId:n['request_id'] as int))));
                  }
                  await sync.refresh();
                } catch (_) { if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not open notification. Retry.'))); }
              }),
          ]));
        }
        final items = state.notificationsFor(username);
        final unread = state.unreadCount(username);
        return RefreshIndicator(
          color: AppColors.green,
          onRefresh: () async => state.refresh(),
          child: ResponsiveBody(
            scroll: false,
            child: items.isEmpty
                ? ListView(
              children: const [
                EmptyState(
                  icon: Icons.notifications_none,
                  title: 'No notifications yet',
                  message: 'When someone responds to your request or report, it shows up here. Pull down to refresh.',
                ),
              ],
            )
                : ListView(
              children: [
                if (unread > 0)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => state.markAllRead(username),
                      icon: const Icon(Icons.done_all),
                      label: Text('Mark $unread as read'),
                    ),
                  ),
                for (final n in items)
                  AppCard(
                    margin: const EdgeInsets.only(bottom: 10),
                    onTap: () {
                      n.read = true;
                      state.refresh();
                      if (n.requestId != null && state.requestById(n.requestId!) != null) {
                        Navigator.pushNamed(context, AppRoutes.requestDetails, arguments: n.requestId);
                        return;
                      }
                      final id = RegExp(r'^(?:Report |New fare issue report )(RPT-\d+)\b')
                          .firstMatch(n.text)?.group(1);
                      final report = id == null ? null : state.reportById(id);
                      if (report != null && report.passenger == username) {
                        openPassengerReport(context, report.id);
                      } else if (report != null && state.currentUser?.role == UserRole.administrator) {
                        Navigator.pushNamed(context, AppRoutes.reviewReport, arguments: report.id);
                      } else {
                        showDialog<void>(context: context, builder: (dialog) => AlertDialog(
                          title: const Text('Notification'),
                          content: SingleChildScrollView(child: Text(n.text)),
                          actions: [TextButton(onPressed: () => Navigator.pop(dialog),
                              child: const Text('Close'))],
                        ));
                      }
                    },
                    color: n.read ? AppColors.surface : AppColors.greenTint,
                    borderColor: n.read ? AppColors.border : AppColors.greenTint,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          n.read ? Icons.notifications_none : Icons.notifications_active,
                          color: AppColors.green,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(n.text, style: const TextStyle(height: 1.35)),
                              const SizedBox(height: 4),
                              Text(_time(n.time),
                                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Stand-alone page version of the notifications list.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: AppTopBar(title: 'Notifications'),
      body: SafeArea(child: NotificationsView()),
    );
  }
}