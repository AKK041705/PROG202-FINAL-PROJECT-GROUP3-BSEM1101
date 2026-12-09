import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/app_routes.dart';

class SocialSignInRow extends StatelessWidget {
  const SocialSignInRow({super.key, this.heading = 'Or continue with'});

  final String heading;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(heading, textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary)),
        for (final provider in const ['Google', 'Apple', 'Facebook'])
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton.icon(
              onPressed: () => Navigator.pushNamed(context, AppRoutes.socialLogin, arguments: provider),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: switch (provider) {
                  'Apple' => Colors.black,
                  'Facebook' => const Color(0xFF1459B8),
                  _ => Colors.white,
                },
                foregroundColor: provider == 'Google' ? Colors.black87 : Colors.white,
                side: BorderSide(color: AppColors.border),
              ),
              icon: ProviderMark(provider: provider),
              label: Text('Continue with $provider'),
            ),
          ),
      ],
    );
  }
}

class ProviderMark extends StatelessWidget {
  const ProviderMark({super.key, required this.provider});
  final String provider;

  @override
  Widget build(BuildContext context) {
    if (provider == 'Google') {
      return const CustomPaint(size: Size.square(22), painter: _GoogleMark());
    }
    return Icon(provider == 'Apple' ? Icons.apple : Icons.facebook, size: 24);
  }
}

class _GoogleMark extends CustomPainter {
  const _GoogleMark();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.4;
    const ring = Rect.fromLTWH(2.8, 2.8, 18.4, 18.4);
    for (final segment in const [
      (0.0, 0.80, Color(0xFF4285F4)),
      (0.80, 1.89, Color(0xFF34A853)),
      (2.69, 0.90, Color(0xFFFBBC05)),
      (3.59, 1.94, Color(0xFFEA4335)),
    ]) {
      arc.color = segment.$3;
      canvas.drawArc(ring, segment.$1, segment.$2, false, arc);
    }
    canvas.drawRect(const Rect.fromLTWH(12, 10.1, 11.4, 4.2),
        Paint()..color = const Color(0xFF4285F4));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GoogleMark oldDelegate) => false;
}
