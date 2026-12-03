// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaly/widgets/solaly_ui_tokens.dart';

/// Tampilan awal ramah sebelum percakapan SOLALY dimulai beserta quick prompts.
class SolalyEmptyState extends StatelessWidget {
  static const List<String> defaultQuickPrompts = [
    'Bagaimana panduan perawatan Cabai?',
    'Jelaskan hasil SOLASOIL saya',
    'Jelaskan hasil pemeriksaan SOLACARE saya',
    'Bagaimana kondisi cuaca SOLACLIMATE saat ini?',
    'Ringkasan pertumbuhan dan panen saya',
  ];

  final ValueChanged<String> onSelectPrompt;
  final bool isBusy;

  const SolalyEmptyState({
    super.key,
    required this.onSelectPrompt,
    this.isBusy = false,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: SolalyUiTokens.forestGreen.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.smart_toy_outlined,
                color: SolalyUiTokens.forestGreen,
                size: 34,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Halo! Saya SOLALY',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: SolalyUiTokens.forestGreen,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Pendamping budidaya Solanaceae Anda. Tanyakan seputar perawatan tanaman atau minta ringkasan catatan SOLASOIL, SOLACARE, SOLACLIMATE, SOLAGROW, dan panen Anda.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.black54,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: SolalyUiTokens.forestGreen.withValues(alpha: 0.12),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CONTOH PERTANYAAN',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: defaultQuickPrompts.map((prompt) {
                      return ActionChip(
                        label: Text(
                          prompt,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: SolalyUiTokens.forestGreen,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        backgroundColor: SolalyUiTokens.botanicalCream,
                        side: BorderSide(
                          color: SolalyUiTokens.forestGreen.withValues(
                            alpha: 0.18,
                          ),
                        ),
                        onPressed: isBusy ? null : () => onSelectPrompt(prompt),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
