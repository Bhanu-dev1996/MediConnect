import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';

class TicketThreadAttachment {
  const TicketThreadAttachment({
    required this.name,
    required this.sizeLabel,
    required this.isPdf,
    this.bytes,
    this.uploadError,
  });

  final String name;
  final String sizeLabel;
  final bool isPdf;
  final Uint8List? bytes;
  final String? uploadError;

  bool get hasError => uploadError != null;
}

enum TicketMessageSender { patient, support, system }

enum TicketMessageSendState { delivered, sending, failed }

class TicketThreadMessage {
  const TicketThreadMessage({
    required this.id,
    required this.sender,
    required this.text,
    required this.timestamp,
    this.dateGroupLabel,
    this.isNew = false,
    this.attachment,
    this.sendState = TicketMessageSendState.delivered,
  });

  final String id;
  final TicketMessageSender sender;
  final String text;
  final String timestamp;
  final String? dateGroupLabel;
  final bool isNew;
  final TicketThreadAttachment? attachment;
  final TicketMessageSendState sendState;

  TicketThreadMessage copyWith({
    String? text,
    String? timestamp,
    bool? isNew,
    TicketMessageSendState? sendState,
  }) {
    return TicketThreadMessage(
      id: id,
      sender: sender,
      text: text ?? this.text,
      timestamp: timestamp ?? this.timestamp,
      dateGroupLabel: dateGroupLabel,
      isNew: isNew ?? this.isNew,
      attachment: attachment,
      sendState: sendState ?? this.sendState,
    );
  }
}

class TicketActivityEntry {
  const TicketActivityEntry({
    required this.title,
    required this.subtitle,
    required this.timestamp,
  });

  final String title;
  final String subtitle;
  final String timestamp;
}

class TicketDetailsStrings {
  const TicketDetailsStrings({
    required this.appBarTitle,
    required this.conversationTab,
    required this.detailsTab,
    required this.activityTab,
    required this.awaitingTitle,
    required this.awaitingSubtitle,
    required this.replyNow,
    required this.writeReplyHint,
    required this.footerNotice,
  });

  final String appBarTitle;
  final String conversationTab;
  final String detailsTab;
  final String activityTab;
  final String awaitingTitle;
  final String awaitingSubtitle;
  final String replyNow;
  final String writeReplyHint;
  final String footerNotice;

  static TicketDetailsStrings forLanguage(String lang) {
    if (lang == 'Telugu') {
      return const TicketDetailsStrings(
        appBarTitle: 'టికెట్ వివరాలు',
        conversationTab: 'సంభాషణ',
        detailsTab: 'వివరాలు',
        activityTab: 'కార్యాచరణ',
        awaitingTitle: 'మీ స్పందన అవసరం.',
        awaitingSubtitle: 'సపోర్ట్ బృందం మీ నుండి మరింత సమాచారం కోసం వేచి ఉంది.',
        replyNow: 'ఇప్పుడే సమాధానం ఇవ్వండి',
        writeReplyHint: 'మీ సమాధానాన్ని వ్రాయండి...',
        footerNotice:
            'సపోర్ట్ యాప్ మరియు ఖాతా సహాయం కోసం మాత్రమే. వైద్య అత్యవసర పరిస్థితులకు ఉపయోగించవద్దు.',
      );
    }
    if (lang == 'Hindi') {
      return const TicketDetailsStrings(
        appBarTitle: 'टिकट विवरण',
        conversationTab: 'बातचीत',
        detailsTab: 'विवरण',
        activityTab: 'गतिविधि',
        awaitingTitle: 'आपकी प्रतिक्रिया आवश्यक है।',
        awaitingSubtitle: 'सपोर्ट टीम आपसे अतिरिक्त जानकारी की प्रतीक्षा कर रही है।',
        replyNow: 'अभी उत्तर दें',
        writeReplyHint: 'अपना उत्तर लिखें...',
        footerNotice:
            'सपोर्ट केवल ऐप और अकाउंट सहायता के लिए है। कृपया आपातकालीन चिकित्सा के लिए उपयोग न करें।',
      );
    }
    return const TicketDetailsStrings(
      appBarTitle: 'Ticket Details',
      conversationTab: 'Conversation',
      detailsTab: 'Details',
      activityTab: 'Activity',
      awaitingTitle: 'Your response is needed.',
      awaitingSubtitle:
          'The support team is waiting for additional information from you.',
      replyNow: 'Reply Now',
      writeReplyHint: 'Write your reply...',
      footerNotice:
          'Support is for application and account-related assistance. Please do not use this service for medical emergencies.',
    );
  }
}

/// Full-screen image / PDF document viewer opened from ticket attachments.
class TicketAttachmentViewerScreen extends StatefulWidget {
  const TicketAttachmentViewerScreen({
    super.key,
    required this.attachment,
  });

  final TicketThreadAttachment attachment;

  @override
  State<TicketAttachmentViewerScreen> createState() =>
      _TicketAttachmentViewerScreenState();
}

class _TicketAttachmentViewerScreenState
    extends State<TicketAttachmentViewerScreen> {
  double _zoom = 1.0;

  @override
  Widget build(BuildContext context) {
    final att = widget.attachment;
    return Scaffold(
      backgroundColor: const Color(0xFF0A141E),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Material(
                    color: const Color(0xFF192634),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(context).pop(),
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.arrow_back,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      att.name,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Material(
                    color: const Color(0xFF192634),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Saved ${att.name} to downloads.'),
                          ),
                        );
                      },
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          LucideIcons.download,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (att.isPdf) ...[
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Row(
                  children: [
                    Text(
                      'Page 1 of 2 · ${(_zoom * 100).round()}%',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () =>
                          setState(() => _zoom = (_zoom - 0.15).clamp(0.75, 2.0)),
                      icon: const Icon(
                        Icons.remove_circle_outline_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      onPressed: () =>
                          setState(() => _zoom = (_zoom + 0.15).clamp(0.75, 2.0)),
                      icon: const Icon(
                        Icons.add_circle_outline_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                  child: InteractiveViewer(
                    child: Transform.scale(
                      scale: _zoom,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Healora Diagnostic Summary',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Automated read-only document preview. Use the download button above to save a local copy.',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ] else
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: att.bytes != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: InteractiveViewer(
                              child: Image.memory(
                                att.bytes!,
                                fit: BoxFit.contain,
                              ),
                            ),
                          )
                        : Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              vertical: 34,
                              horizontal: 20,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF192634),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: AppColors.secondary
                                        .withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    LucideIcons.image,
                                    size: 20,
                                    color: AppColors.secondary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  att.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${att.sizeLabel} · Pinch to zoom preview',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.65),
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum TicketOptionAction {
  copyId,
  refresh,
  markResolved,
  closeTicket,
  helpCentre,
}

Future<TicketOptionAction?> showTicketOptionsSheet(
  BuildContext context, {
  required bool canMarkResolved,
  required bool canClose,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;

  Widget row(
    IconData icon,
    String label,
    TicketOptionAction action, {
    bool destructive = false,
  }) {
    final fg = destructive ? AppColors.error : null;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.of(context).pop(action),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: destructive ? AppColors.error : primaryColor,
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }

  return showModalBottomSheet<TicketOptionAction>(
    context: context,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Ticket Options',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color:
                    isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  row(
                    LucideIcons.copy,
                    'Copy Ticket Number',
                    TicketOptionAction.copyId,
                  ),
                  Divider(height: 1, color: borderColor),
                  row(
                    LucideIcons.refreshCw,
                    'Refresh Ticket',
                    TicketOptionAction.refresh,
                  ),
                  if (canMarkResolved) ...[
                    Divider(height: 1, color: borderColor),
                    row(
                      LucideIcons.circleCheck,
                      'Mark as Resolved',
                      TicketOptionAction.markResolved,
                    ),
                  ],
                  if (canClose) ...[
                    Divider(height: 1, color: borderColor),
                    row(
                      LucideIcons.circleX,
                      'Close Ticket',
                      TicketOptionAction.closeTicket,
                      destructive: true,
                    ),
                  ],
                  Divider(height: 1, color: borderColor),
                  row(
                    LucideIcons.helpCircle,
                    'Help Centre',
                    TicketOptionAction.helpCentre,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<bool> showMarkTicketResolvedSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final res = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Has your issue been resolved?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Mark this request as resolved if you no longer need assistance with this issue.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              child: const Text('Mark as Resolved'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: borderColor),
              ),
              child: const Text('Keep Ticket Open'),
            ),
          ],
        ),
      ),
    ),
  );
  return res == true;
}

Future<String?> showReopenTicketSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
  final ctrl = TextEditingController();

  final reason = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setSheetState) => SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            20 + MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Need more help?',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Tell us why you would like to reopen this support request.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: subtleText),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                maxLines: 3,
                maxLength: 2000,
                onChanged: (_) => setSheetState(() {}),
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Describe the issue.',
                  hintStyle: TextStyle(fontSize: 12.5, color: subtleText),
                  constraints: const BoxConstraints(minHeight: 84),
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  final val = ctrl.text.trim();
                  Navigator.of(sheetCtx).pop(
                    val.isEmpty ? 'Reopened for further assistance.' : val,
                  );
                },
                child: const Text('Reopen Ticket'),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.of(sheetCtx).pop(),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  ctrl.dispose();
  return reason;
}

Future<bool> showCloseTicketConfirmSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final res = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Close this support request?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'You will still be able to view the conversation, but you will no longer be able to reply or reopen this ticket.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
              ),
              child: const Text('Close Ticket'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: borderColor),
              ),
              child: const Text('Keep Ticket'),
            ),
          ],
        ),
      ),
    ),
  );
  return res == true;
}

Future<bool> showDiscardReplyConfirmSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final res = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Discard your reply?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Your unsent message and selected attachments will be removed.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              child: const Text('Keep Editing'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Discard Reply'),
            ),
          ],
        ),
      ),
    ),
  );
  return res == true;
}
