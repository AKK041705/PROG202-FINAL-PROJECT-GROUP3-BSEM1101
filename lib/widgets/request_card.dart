import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/date_format.dart';
import '../models/models.dart';
import 'app_card.dart';
import 'fare_tile.dart';
import 'status_chip.dart';

/// Summary of one transport request, used in lists.
class RequestCard extends StatelessWidget {
  const RequestCard({super.key, required this.request, required this.onTap, this.subtitle});

  final TransportRequest request;
  final VoidCallback onTap;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: AppColors.greenTint, shape: BoxShape.circle),
                child: Icon(modeIcon(request.mode), color: AppColors.green),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${request.pickup} to ${request.destination}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${request.id}  |  ${request.mode}  |  ${request.people} ${request.people == 1 ? 'passenger' : 'passengers'}',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusChip.request(request.status),
                    if (request.isScheduled)
                      StatusChip(
                        label: DateText.when(request.scheduledAt!),
                        textColor: AppColors.info,
                        background: AppColors.infoTint,
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(subtitle!, style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          ],
        ],
      ),
    );
  }
}