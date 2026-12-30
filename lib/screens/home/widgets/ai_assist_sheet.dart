import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../../utils/lucide_icons.dart';
import '../../chatbot/civic_ai_lens_screen.dart';
import '../home_strings.dart';

class _ChatMessage {
  final String text;
  final bool isUser;
  final DateTime time;
  final bool isActionable;

  _ChatMessage({
    required this.text,
    required this.isUser,
    required this.time,
    this.isActionable = false,
  });
}

/// Displays the enhanced interactive bottom sheet modal for XARN.
void showAIAssistSheet(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primary = isDark ? Colors.indigoAccent : AppColors.headerNavy;
  final bg = isDark ? const Color(0xFF0F172A) : Colors.white;
  final surface = isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC);
  final text = isDark ? AppColors.darkModeText : AppColors.darkText;
  final subtext =
      isDark ? AppColors.darkModeSecondaryText : AppColors.secondaryText;
  final border = isDark ? Colors.white12 : Colors.grey.shade200;

  final chatController = TextEditingController();
  final scrollController = ScrollController();

  final List<_ChatMessage> messages = [
    _ChatMessage(
      text:
          'Hello Citizen! I am XARN, your autonomous civic intelligence assistant. '
          'Describe any civic grievance or pick a template below to formulate an official resolution plan.',
      isUser: false,
      time: DateTime.now(),
    ),
  ];

  final List<Map<String, String>> suggestions = [
    {'title': '🚧 Open Pothole / Manhole', 'prompt': 'An uncovered manhole on a busy road poses an immediate accident hazard for motorists and pedestrians.'},
    {'title': '💧 Pipeline Leakage', 'prompt': 'A high-pressure drinking water pipeline has burst, causing thousands of liters of clean water wastage and street flooding.'},
    {'title': '⚡ Hanging Live Wires', 'prompt': 'Degraded overhead electric cables are dangling dangerously close to the public footpath near children playground.'},
    {'title': '🗑️ Overflowing Garbage Dump', 'prompt': 'Uncollected municipal garbage has been accumulating for 5 days, spreading foul stench and breeding vectors.'},
  ];

  bool isAnalyzing = false;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (bottomSheetContext) => StatefulBuilder(
      builder: (context, setSheetState) {
        void scrollToBottom() {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (scrollController.hasClients) {
              scrollController.animateTo(
                scrollController.position.maxScrollExtent,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            }
          });
        }

        void handleSend(String promptText) {
          final query = promptText.trim();
          if (query.isEmpty) return;
          chatController.clear();

          setSheetState(() {
            messages.add(
              _ChatMessage(text: query, isUser: true, time: DateTime.now()),
            );
            isAnalyzing = true;
          });
          scrollToBottom();

          // Simulate smart intake and transition to XARN analysis
          Future.delayed(const Duration(milliseconds: 700), () {
            if (!bottomSheetContext.mounted) return;
            setSheetState(() {
              isAnalyzing = false;
              messages.add(
                _ChatMessage(
                  text:
                      'I have ingested your report: "$query". '
                      'Ready to generate risk evaluation, citizen impact metrics, and department remediation steps.',
                  isUser: false,
                  time: DateTime.now(),
                  isActionable: true,
                ),
              );
            });
            scrollToBottom();
          });
        }

        return Container(
          height: MediaQuery.of(context).size.height * 0.82,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Handle bar
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header Bar
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isDark
                              ? [Colors.indigoAccent, const Color(0xFF3949AB)]
                              : [AppColors.headerNavy, AppColors.headerNavyGradientEnd],
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.bot,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'XARN',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: text,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.success.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppColors.success,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Text(
                                    'Online',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.success,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Text(
                          HomeStrings.aiAssistantSubtitle,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(LucideIcons.maximize, size: 18),
                      tooltip: 'Full Screen XARN',
                      onPressed: () {
                        Navigator.pop(bottomSheetContext);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CivicAiLensScreen(),
                          ),
                        );
                      },
                    ),
                    IconButton(
                      icon: const Icon(LucideIcons.x, size: 18),
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(bottomSheetContext),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: border),

              // Chat Messages Area
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  itemCount: messages.length +
                      (isAnalyzing ? 1 : 0) +
                      (messages.length <= 2 ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index < messages.length) {
                      final msg = messages[index];
                      return _buildMessageBubble(
                        context,
                        msg,
                        isDark,
                        primary,
                        text,
                        subtext,
                        surface,
                        border,
                        bottomSheetContext,
                      );
                    } else if (isAnalyzing && index == messages.length) {
                      return _buildAnalyzingIndicator(isDark, subtext, surface);
                    } else {
                      // Suggestion Chips
                      return Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'QUICK TEMPLATES',
                              style: TextStyle(
                                fontSize: 11,
                                letterSpacing: 0.8,
                                fontWeight: FontWeight.bold,
                                color: subtext,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: suggestions.map((s) {
                                return ActionChip(
                                  backgroundColor: surface,
                                  side: BorderSide(color: border),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  label: Text(
                                    s['title']!,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: text,
                                    ),
                                  ),
                                  onPressed: () => handleSend(s['prompt']!),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      );
                    }
                  },
                ),
              ),

              // Input Bar Area
              Container(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom + 12,
                  left: 14,
                  right: 14,
                  top: 10,
                ),
                decoration: BoxDecoration(
                  color: surface,
                  border: Border(top: BorderSide(color: border)),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(LucideIcons.camera, size: 19),
                      tooltip: HomeStrings.attachPhotoTooltip,
                      color: subtext,
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Attach photo to XARN prompt'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                    ),
                    IconButton(
                      icon: const Icon(LucideIcons.paperclip, size: 19),
                      tooltip: 'Paste Sample',
                      color: subtext,
                      onPressed: () {
                        chatController.text =
                            'An uncovered manhole on a busy road poses a serious hazard for motorists and pedestrians.';
                      },
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF161B22) : Colors.white,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isDark ? Colors.white24 : const Color(0xFFE2E8F0),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black
                                  .withValues(alpha: isDark ? 0.25 : 0.05),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: TextField(
                          controller: chatController,
                          textAlignVertical: TextAlignVertical.center,
                          style: TextStyle(fontSize: 14, color: text),
                          onSubmitted: handleSend,
                          decoration: InputDecoration(
                            hintText: 'Ask XARN about any civic issue...',
                            hintStyle: TextStyle(
                              fontSize: 13.5,
                              color: subtext.withValues(alpha: 0.7),
                            ),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: primary,
                      shape: const CircleBorder(),
                      elevation: 2,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => handleSend(chatController.text),
                        child: const Padding(
                          padding: EdgeInsets.all(10.0),
                          child: Icon(
                            LucideIcons.send,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

Widget _buildMessageBubble(
  BuildContext context,
  _ChatMessage msg,
  bool isDark,
  Color primary,
  Color text,
  Color subtext,
  Color surface,
  Color border,
  BuildContext bottomSheetContext,
) {
  final isUser = msg.isUser;
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      mainAxisAlignment:
          isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isUser) ...[
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: primary.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.bot, size: 16, color: primary),
          ),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Column(
            crossAxisAlignment:
                isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isUser ? primary : surface,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(isUser ? 16 : 4),
                    bottomRight: Radius.circular(isUser ? 4 : 16),
                  ),
                  border: isUser ? null : Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      msg.text,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: isUser ? Colors.white : text,
                      ),
                    ),
                    if (msg.isActionable) ...[
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(LucideIcons.sparkles, size: 14),
                        label: const Text(
                          'View Full Action Plan in XARN',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                        onPressed: () {
                          Navigator.pop(bottomSheetContext);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CivicAiLensScreen(
                                initialPrompt: msg.text,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _buildAnalyzingIndicator(bool isDark, Color subtext, Color surface) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 8),
              Text(
                'XARN is processing...',
                style: TextStyle(fontSize: 12, color: subtext),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
