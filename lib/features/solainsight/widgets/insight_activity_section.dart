// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solainsight/models/cultivation_activity_item.dart';
import 'package:solaterra/features/solainsight/widgets/insight_ui_tokens.dart';

/// Bagian Riwayat Aktivitas gabungan lintas modul terurut dari timestamp terbaru,
/// dilengkapi label sumber modul pada setiap entri.
class InsightActivitySection extends StatelessWidget {
  final List<CultivationActivityItem> activities;
  final int maxItems;

  const InsightActivitySection({
    super.key,
    required this.activities,
    this.maxItems = 10,
  });

  @override
  Widget build(BuildContext context) {
    final visible = activities.take(maxItems).toList(growable: false);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: InsightUiTokens.forestGreen.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.history_rounded,
                size: 19,
                color: InsightUiTokens.forestGreen,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Riwayat Aktivitas (${activities.length})',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: InsightUiTokens.forestGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Urutan catatan aktual terbaru lintas modul beserta sumbernya.',
            style: TextStyle(fontSize: 11, color: Colors.black54, height: 1.35),
          ),
          const SizedBox(height: 10),
          if (visible.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: InsightUiTokens.botanicalCream,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Belum ada aktivitas budidaya yang tercatat. Catatan dari modul yang Anda gunakan akan muncul otomatis di sini.',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.black54,
                  height: 1.4,
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _ActivityItemTile(item: visible[i]),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _ActivityItemTile extends StatelessWidget {
  final CultivationActivityItem item;

  const _ActivityItemTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final color = InsightUiTokens.moduleColor(item.module);
    final icon = InsightUiTokens.moduleIcon(item.module);

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: InsightUiTokens.botanicalCream.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 12, color: color),
                    const SizedBox(width: 4),
                    Text(
                      item.module.label,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  InsightUiTokens.formatDateTime(item.timestamp),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: Colors.black54),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: InsightUiTokens.forestGreen,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.black87,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              if (item.badgeLabel != null && item.badgeLabel!.isNotEmpty) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: color.withValues(alpha: 0.25)),
                    ),
                    child: Text(
                      item.badgeLabel!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
