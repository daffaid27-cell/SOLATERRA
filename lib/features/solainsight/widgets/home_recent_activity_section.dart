// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solainsight/models/cultivation_activity_item.dart';
import 'package:solaterra/features/solainsight/widgets/insight_ui_tokens.dart';

/// Bagian Aktivitas Terbaru pada Beranda (maksimal 5 entri terbaru dari snapshot)
/// dengan label sumber modul yang jelas dan empty state informatif.
class HomeRecentActivitySection extends StatelessWidget {
  final List<CultivationActivityItem> activities;
  final VoidCallback? onOpenInsightTab;

  const HomeRecentActivitySection({
    super.key,
    required this.activities,
    this.onOpenInsightTab,
  });

  @override
  Widget build(BuildContext context) {
    final visible = activities.take(5).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Aktivitas Terbaru',
                    style: TextStyle(
                      color: InsightUiTokens.forestGreen,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Catatan aktual terbaru lintas modul',
                    style: TextStyle(color: Colors.black54, fontSize: 11),
                  ),
                ],
              ),
            ),
            if (onOpenInsightTab != null && visible.isNotEmpty)
              TextButton(
                onPressed: onOpenInsightTab,
                style: TextButton.styleFrom(
                  foregroundColor: InsightUiTokens.forestGreen,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Lihat Semua',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          Container(
            key: const Key('home_recent_activity_empty'),
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: InsightUiTokens.forestGreen.withValues(alpha: 0.10),
              ),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.history_toggle_off_rounded,
                  size: 22,
                  color: InsightUiTokens.forestGreen,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Belum ada aktivitas budidaya yang tercatat. Catatan dari SOLAGROW, SOLAHARVEST, SOLASOIL, SOLACARE, SOLASPACE, atau SOLACLIMATE akan muncul di sini.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.black54,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            key: const Key('home_recent_activity_list'),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: InsightUiTokens.forestGreen.withValues(alpha: 0.10),
              ),
            ),
            child: Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 16,
                      color: InsightUiTokens.forestGreen.withValues(alpha: 0.08),
                    ),
                  _HomeActivityRow(
                    key: Key('home_activity_item_$i'),
                    item: visible[i],
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _HomeActivityRow extends StatelessWidget {
  final CultivationActivityItem item;

  const _HomeActivityRow({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final color = InsightUiTokens.moduleColor(item.module);
    final icon = InsightUiTokens.moduleIcon(item.module);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 36,
          width: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      item.module.label,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      InsightUiTokens.formatDateTime(item.timestamp),
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.black45,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: InsightUiTokens.forestGreen,
                ),
              ),
              if (item.subtitle.trim().isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  item.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.black54,
                    height: 1.3,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
