// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaly/models/solaly_message.dart';
import 'package:solaterra/features/solaly/widgets/solaly_ui_tokens.dart';

/// Bubble pesan percakapan untuk pengguna maupun asisten SOLALY.
class SolalyChatBubble extends StatelessWidget {
  final SolalyMessage message;

  const SolalyChatBubble({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == SolalyMessageRole.user;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.84,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 9),
          decoration: BoxDecoration(
            color: isUser ? SolalyUiTokens.forestGreen : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isUser ? 16 : 4),
              bottomRight: Radius.circular(isUser ? 4 : 16),
            ),
            border: isUser
                ? null
                : Border.all(
                    color: SolalyUiTokens.forestGreen.withValues(alpha: 0.14),
                  ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _FormattedMessageText(
                text: message.text,
                isUser: isUser,
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isUser) ...[
                    _SourceChip(source: message.source),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    SolalyUiTokens.formatTimeHm(message.timestamp),
                    style: TextStyle(
                      fontSize: 10,
                      color: isUser ? Colors.white70 : Colors.black45,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceChip extends StatelessWidget {
  final SolalyAnswerSource source;

  const _SourceChip({required this.source});

  @override
  Widget build(BuildContext context) {
    final isGemini = source == SolalyAnswerSource.gemini;
    final color = isGemini
        ? SolalyUiTokens.forestGreen
        : SolalyUiTokens.slateBlue;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        source.label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _FormattedMessageText extends StatelessWidget {
  final String text;
  final bool isUser;

  const _FormattedMessageText({
    required this.text,
    required this.isUser,
  });

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      fontSize: 13,
      height: 1.45,
      color: isUser ? Colors.white : const Color(0xFF1A2E22),
    );

    if (isUser) {
      return Text(text, style: baseStyle);
    }

    final spans = <InlineSpan>[];
    final pattern = RegExp(r'\*\*([^*]+)\*\*|\*([^*]+)\*');
    var lastEnd = 0;

    for (final match in pattern.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, match.start)));
      }
      if (match.group(1) != null) {
        spans.add(
          TextSpan(
            text: match.group(1),
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: SolalyUiTokens.forestGreen,
            ),
          ),
        );
      } else if (match.group(2) != null) {
        spans.add(
          TextSpan(
            text: match.group(2),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      }
      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd)));
    }

    return Text.rich(
      TextSpan(style: baseStyle, children: spans),
    );
  }
}
