import 'package:flutter/material.dart';

import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../core/session.dart';
import '../../models/models.dart';
import '../../core/app_colors.dart';
import '../../core/ui_helpers.dart';
import '../../state/app_state.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/app_top_bar.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/rating_widgets.dart';
import '../../widgets/responsive_body.dart';

/// Rate a driver and leave a comment after a completed trip.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.requestId})
      : liveId = null, liveDriver = null, liveRoute = null;

  const ReviewScreen.live({super.key, required this.requestId, required int rideId,
    required String driverName, required String route})
      : liveId = rideId, liveDriver = driverName, liveRoute = route;

  final int? liveId;
  final String? liveDriver;
  final String? liveRoute;
  final String requestId;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  final _formKey = GlobalKey<FormState>();
  final _commentController = TextEditingController();
  int _rating = 0;
  bool _showRatingError = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  bool _saving = false;
  late Future<Map<String, dynamic>?> _existing;

  @override
  void initState() {
    super.initState();
    if (widget.liveId != null) _existing = _readExisting();
  }

  Future<Map<String, dynamic>?> _readExisting() {
    return Session.auth.client.from('reviews').select('rating, comment')
        .eq('request_id', widget.liveId!).maybeSingle();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final valid = _formKey.currentState!.validate();
    setState(() => _showRatingError = _rating == 0);
    if (!valid || _rating == 0) return;
    if (widget.liveId != null) {
      setState(() => _saving = true);
      try {
        final client = Session.auth.client;
        final passenger = client.auth.currentUser?.id;
        if (passenger == null) throw StateError('Signed out');
        final trip = await client.from('transport_requests').select('driver_id')
            .eq('request_id', widget.liveId!).eq('passenger_id', passenger)
            .eq('status', 'completed').single();
        await client.from('reviews').insert({
          'request_id': widget.liveId, 'driver_id': trip['driver_id'],
          'passenger_id': passenger, 'rating': _rating, 'comment': _commentController.text.trim(),
        });
      } on PostgrestException catch (e) {
        if (!mounted) return;
        if (e.code == '23505') {
          setState(() => _existing = _readExisting());
        } else {
          showMessage(context, e.message, error: true);
        }
        return;
      } catch (_) {
        if (mounted) {
          setState(() => _existing = _readExisting());
          showMessage(context, 'Check the saved review before retrying.');
        }
        return;
      } finally {
        if (mounted) setState(() => _saving = false);
      }
      if (!mounted) return;
    } else {
      final state = AppState.instance;
      final trip = state.requestById(widget.requestId);
      if (trip == null || trip.passenger != state.currentUser?.username ||
          state.addReview(trip, _rating, _commentController.text) == null) {
        showMessage(context, 'This trip cannot be reviewed.', error: true);
        return;
      }
    }
    showMessage(context, 'Thank you for your review.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    final request = state.requestById(widget.requestId);
    if (widget.liveId != null) {
      return FutureBuilder<Map<String, dynamic>?>(
        future: _existing,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done && !snapshot.hasError && !snapshot.hasData) {
            return _form(widget.liveDriver!, widget.liveRoute!);
          }
          return Scaffold(appBar: const AppTopBar(title: 'Your review'), body: Center(
            child: snapshot.hasError
                ? TextButton(onPressed: () => setState(() => _existing = _readExisting()), child: const Text('Could not load review. Retry'))
                : snapshot.data == null
                    ? const CircularProgressIndicator()
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(widget.liveDriver!), RatingStars(rating: (snapshot.data!['rating'] as num).toDouble()),
                        Text(snapshot.data!['comment'] as String? ?? ''),
                      ]),
          ));
        },
      );
    }
    final driver = request?.driver;
    if (request == null || driver == null || request.status != RequestStatus.completed ||
        request.passenger != state.currentUser?.username) {
      return Scaffold(
        appBar: const AppTopBar(title: 'Rate your driver'),
        body: const EmptyState(
          icon: Icons.rate_review_outlined,
          title: 'Nothing to review',
          message: 'You can review a driver after a completed trip.',
        ),
      );
    }
    return _form(state.findUser(driver)?.name ?? driver, '${request.pickup} to ${request.destination}');
  }

  Widget _form(String driverName, String route) {
    const labels = ['Tap a star', 'Poor', 'Fair', 'Good', 'Very good', 'Excellent'];
    return Scaffold(
      appBar: const AppTopBar(title: 'Rate your driver'),
      body: SafeArea(
        child: ResponsiveBody(
          maxWidth: 520,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: AppColors.green,
                        child: const Icon(Icons.person, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(driverName, style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text(route,
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SectionTitle('How was your trip?'),
                AppCard(
                  child: Column(
                    children: [
                      StarSelector(rating: _rating, onChanged: (v) => setState(() => _rating = v)),
                      Text(labels[_rating], style: const TextStyle(fontWeight: FontWeight.w700)),
                      if (_showRatingError && _rating == 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text('Please choose a rating', style: TextStyle(color: AppColors.red)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _commentController,
                  label: 'Comment (optional)',
                  icon: Icons.rate_review_outlined,
                  maxLines: 4,
                  textInputAction: TextInputAction.done,
                  validator: (v) => (v ?? '').length > 300 ? 'Please use 300 characters or fewer' : null,
                ),
                const SizedBox(height: 8),
                const NoteBox(
                  text: 'Your review is linked to this trip.',
                ),
                const SizedBox(height: 20),
                PrimaryButton(label: 'Send review', icon: Icons.send, onPressed: _saving ? null : _submit),
              ],
            ),
          ),
        ),
      ),
    );
  }
}