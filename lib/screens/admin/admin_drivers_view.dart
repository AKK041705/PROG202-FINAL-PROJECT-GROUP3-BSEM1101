import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/session.dart';
import '../../services/auth_service.dart';
import '../../core/ui_helpers.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/app_card.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/responsive_body.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/user_dialogs.dart';
import '../../core/app_routes.dart';

/// Administrator tab: verify new drivers and see the verified ones.
class AdminDriversView extends StatelessWidget {
  const AdminDriversView({super.key});

  @override
  Widget build(BuildContext context) {
    if (AuthService.enabled) return const _LiveDrivers();
    final state = AppState.instance;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final waiting = state.drivers.where((d) => !d.verified).toList();
        final verified = state.drivers.where((d) => d.verified).toList();
        return RefreshIndicator(
          color: AppColors.green,
          onRefresh: () async => state.refresh(),
          child: ResponsiveBody(
            scroll: false,
            child: ListView(
              children: [
                const SectionTitle('Waiting for verification'),
                if (waiting.isEmpty)
                  const NoteBox(text: 'No drivers are waiting for verification.'),
                for (final d in waiting) _DriverCard(driver: d, canVerify: true),
                const SectionTitle('Verified drivers'),
                for (final d in verified) _DriverCard(driver: d, canVerify: false),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DriverCard extends StatelessWidget {
  const _DriverCard({required this.driver, required this.canVerify});

  final AppUser driver;
  final bool canVerify;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(driver.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ),
              if (driver.suspended)
                StatusChip(label: 'Suspended', textColor: Colors.white, background: AppColors.red)
              else
                StatusChip(
                  label: driver.verified ? 'Verified' : 'Waiting',
                  textColor: driver.verified ? AppColors.success : AppColors.amber,
                  background: driver.verified ? AppColors.successTint : AppColors.amberTint,
                ),
            ],
          ),
          const SizedBox(height: 8),
          InfoRow('Type', driver.driverType ?? '-'),
          InfoRow('Vehicle', driver.vehicle ?? '-'),
          InfoRow('Plate', driver.plate ?? '-'),
          InfoRow('Phone', driver.phone),
          if (driver.suspended) InfoRow('Reason', driver.suspendReason),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: () => Navigator.pushNamed(context, AppRoutes.driverProfile, arguments: driver.username),
                icon: const Icon(Icons.person_search_outlined),
                label: const Text('Profile'),
              ),
              TextButton.icon(
                onPressed: () => messageUserDialog(context, driver),
                icon: const Icon(Icons.mail_outline),
                label: const Text('Message'),
              ),
              TextButton.icon(
                onPressed: () => toggleSuspendDialog(context, driver),
                icon: Icon(driver.suspended ? Icons.lock_open : Icons.block,
                    color: driver.suspended ? AppColors.green : AppColors.red),
                label: Text(
                  driver.suspended ? 'Reinstate' : 'Suspend',
                  style: TextStyle(color: driver.suspended ? AppColors.green : AppColors.red),
                ),
              ),
            ],
          ),
          if (canVerify) ...[
            const SizedBox(height: 10),
            PrimaryButton(
              label: 'Verify driver',
              icon: Icons.verified_outlined,
              onPressed: () {
                AppState.instance.verifyDriver(driver);
                showMessage(context, '${driver.name} is now verified.');
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _LiveDrivers extends StatefulWidget {
  const _LiveDrivers();

  @override
  State<_LiveDrivers> createState() => _LiveDriversState();
}

class _LiveDriversState extends State<_LiveDrivers> {
  late Future<List<Map<String, dynamic>>> _drivers = _fetch();
  final _approving = <String>{};

  Future<List<Map<String, dynamic>>> _fetch() async {
    return await Session.auth.client.from('drivers').select(
      'profile_id, driver_type, plate_number, vehicle_description, is_verified, '
          'profile:profiles!drivers_profile_id_fkey(full_name, is_suspended, suspend_reason)',
    ).order('created_at', ascending: false);
  }

  Future<List<Map<String, dynamic>>> _reloadDrivers() {
    final next = _fetch();
    setState(() => _drivers = next);
    return next;
  }

  Future<void> _refresh() async {
    try {
      await _reloadDrivers();
    } catch (_) {
      // FutureBuilder shows the retry button when the list cannot be read.
    }
  }

  Future<void> _approve(String id) async {
    if (_approving.contains(id)) return;
    setState(() => _approving.add(id));
    try {
      try {
        await Session.auth.client.rpc('approve_driver_application', params: {'driver_id': id});
      } catch (_) {
        // An approval may commit even if its response fails to reach the app.
        // Read the saved record before reporting the outcome.
      }
      if (!mounted) return;
      final drivers = await _reloadDrivers();
      if (!mounted) return;
      for (final driver in drivers) {
        if (driver['profile_id'] != id) continue;
        if (driver['is_verified'] == true) {
          showMessage(context, 'Driver verified.');
        } else {
          showMessage(context, 'This driver is still waiting for verification.', error: true);
        }
        return;
      }
      showMessage(context, 'This driver is no longer in the list.', error: true);
    } catch (_) {
      if (mounted) showMessage(context, 'Could not read the saved status. Tap Retry to check it.');
    } finally {
      if (mounted) setState(() => _approving.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _drivers,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: TextButton(onPressed: _refresh, child: const Text('Could not load drivers. Retry')));
        }
        final drivers = snapshot.data ?? [];
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ResponsiveBody(
            scroll: false,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                for (final verified in [false, true]) ...[
                  SectionTitle(verified ? 'Verified drivers' : 'Waiting for verification'),
                  if (!drivers.any((d) => d['is_verified'] == verified))
                    NoteBox(text: verified ? 'No verified drivers yet.' : 'No drivers are waiting for verification.'),
                  for (final driver in drivers.where((d) => d['is_verified'] == verified))
                    _applicationCard(driver),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _access(String id,bool suspended) async {
    var reason='';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(suspended?'Reinstate driver?':'Suspend driver?'),
      content:suspended?const Text('Restore access with their existing verification status.'):
        TextField(maxLength:300,onChanged:(v)=>reason=v.trim(),decoration:const InputDecoration(labelText:'Reason (required)')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        TextButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(suspended?'Reinstate':'Suspend'))]));
    if(ok!=true || !mounted || _approving.contains(id))return;
    if(!suspended && reason.length<3){showMessage(context,'Enter a reason of at least 3 characters.',error:true);return;}
    setState(()=>_approving.add(id));
    try{
      await Session.auth.client.rpc('set_driver_access',params:{'driver':id,'suspend':!suspended,'reason':reason});
      if(mounted)await _reloadDrivers();
    }catch(_){if(mounted)showMessage(context,'Could not update driver access. Refresh and retry.',error:true);}
    finally{if(mounted)setState(()=>_approving.remove(id));}
  }

  Widget _applicationCard(Map<String, dynamic> driver) {
    final id = driver['profile_id'] as String;
    final profile = driver['profile'] as Map<String, dynamic>?;
    final suspended = profile?['is_suspended'] == true;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(profile?['full_name'] as String? ?? 'Driver', style: Theme.of(context).textTheme.titleMedium),
        InfoRow('Type', driver['driver_type'] as String),
        InfoRow('Vehicle', driver['vehicle_description'] as String),
        InfoRow('Plate', driver['plate_number'] as String),
        if (suspended) Text("Suspended · ${profile?['suspend_reason']??''}"),
        if(profile!=null) TextButton.icon(onPressed:_approving.contains(id)?null:()=>_access(id,suspended),
          icon:Icon(suspended?Icons.lock_open:Icons.block),label:Text(suspended?'Reinstate driver':'Suspend driver')),
        if (profile != null && !suspended && driver['is_verified'] == false)
          PrimaryButton(label: _approving.contains(id) ? 'Verifying…' : 'Verify driver',
              onPressed: _approving.contains(id) ? null : () => _approve(id)),
      ]),
    );
  }
}