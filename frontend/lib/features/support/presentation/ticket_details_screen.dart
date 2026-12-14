import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/support/presentation/contact_support_subscreens.dart';
import 'package:mediconnect/features/support/presentation/help_centre_data.dart';
import 'package:mediconnect/features/support/presentation/ticket_details_subscreens.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _TicketDetailTab { conversation, details, activity }

/// Full Ticket Details workspace featuring a 4-stage status tracker,
/// Conversation / Details / Activity tabs, attachment viewer, reply composer
/// with unsent-changes guard, resolution survey, and two-column tablet view.
class TicketDetailsScreen extends ConsumerStatefulWidget {
  const TicketDetailsScreen({
    super.key,
    required this.ticketId,
    this.initialTicket,
    this.isOffline = false,
  });

  final String ticketId;
  final RecentSupportRequest? initialTicket;
  final bool isOffline;

  @override
  ConsumerState<TicketDetailsScreen> createState() =>
      _TicketDetailsScreenState();
}

class _TicketDetailsScreenState extends ConsumerState<TicketDetailsScreen> {
  static const String _langPrefKey = 'healora_app_language';

  final TextEditingController _replyCtrl = TextEditingController();
  final TextEditingController _ratingCommentCtrl = TextEditingController();
  final FocusNode _replyFocusNode = FocusNode();
  final ImagePicker _picker = ImagePicker();

  RecentSupportRequest? _ticket;
  List<TicketThreadMessage> _messages = const [];
  List<TicketActivityEntry> _activities = const [];
  final List<TicketThreadAttachment> _pendingAttachments = [];

  bool _isLoading = true;
  String? _loadError;
  String _language = 'English';
  _TicketDetailTab _tab = _TicketDetailTab.conversation;
  bool _allowPopOnce = false;

  int _starRating = 0;
  bool _ratingSubmitted = false;

  @override
  void initState() {
    super.initState();
    _replyCtrl.addListener(_onReplyChanged);
    _loadTicket();
  }

  @override
  void dispose() {
    _replyCtrl.removeListener(_onReplyChanged);
    _replyCtrl.dispose();
    _ratingCommentCtrl.dispose();
    _replyFocusNode.dispose();
    super.dispose();
  }

  void _onReplyChanged() {
    if (mounted) setState(() {});
  }

  bool get _hasUnsentReply {
    if (_ticket == null || _ticket!.status == 'Closed') return false;
    return _replyCtrl.text.trim().isNotEmpty || _pendingAttachments.isNotEmpty;
  }

  Future<void> _loadTicket() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final lang = prefs.getString(_langPrefKey) ?? 'English';
      if (!kUseMockData) {
        try {
          final detail = await ref
              .read(phase3ApiServiceProvider)
              .fetchSupportTicketDetail(widget.ticketId);
          await recordSupportTicketLocally(detail.ticket);
          if (detail.ticket.unreadReplies > 0) {
            try {
              await ref
                  .read(phase3ApiServiceProvider)
                  .patchSupportTicket(widget.ticketId, markRead: true);
            } catch (_) {}
          }
          if (!mounted) return;
          setState(() {
            _language = lang;
            _ticket = detail.ticket.copyWith(unreadReplies: 0);
            _messages = detail.messages.isNotEmpty
                ? detail.messages
                : _buildInitialMessages(detail.ticket);
            _activities = detail.activities.isNotEmpty
                ? detail.activities
                : _buildInitialActivities(detail.ticket);
            if (detail.rating != null) {
              _starRating = detail.rating!;
              _ratingSubmitted = true;
              _ratingCommentCtrl.text = detail.ratingComment;
            }
            _isLoading = false;
          });
          return;
        } catch (_) {}
      }

      final all = await loadRecentSupportTickets();
      RecentSupportRequest? found = widget.initialTicket;
      for (final t in all) {
        if (t.id == widget.ticketId) {
          found = t;
          break;
        }
      }
      if (!mounted) return;
      if (found == null) {
        setState(() {
          _language = lang;
          _ticket = null;
          _isLoading = false;
        });
        return;
      }

      final seededMessages = _buildInitialMessages(found);
      final seededActivities = _buildInitialActivities(found);
      setState(() {
        _language = lang;
        _ticket = found;
        _messages = seededMessages;
        _activities = seededActivities;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Please check your connection and try again.';
      });
    }
  }

  List<TicketThreadMessage> _buildInitialMessages(RecentSupportRequest t) {
    final msgs = <TicketThreadMessage>[
      TicketThreadMessage(
        id: 'sys_created',
        sender: TicketMessageSender.system,
        text: 'Support request created · 2:00 PM',
        timestamp: '2:00 PM',
        dateGroupLabel: '13 December 2026',
      ),
      TicketThreadMessage(
        id: 'patient_initial',
        sender: TicketMessageSender.patient,
        text: t.message.isNotEmpty
            ? t.message
            : 'Hi, I need assistance with ${t.subject.toLowerCase()}.',
        timestamp: '13 Dec, 2:00 PM',
      ),
    ];

    if (t.status != 'Open') {
      msgs.add(
        const TicketThreadMessage(
          id: 'sys_progress',
          sender: TicketMessageSender.system,
          text: 'Ticket status changed to In Progress · 11:20 AM',
          timestamp: '11:20 AM',
          dateGroupLabel: 'Today',
        ),
      );
    }

    if (t.lastSnippet.isNotEmpty && t.status != 'Open') {
      msgs.add(
        TicketThreadMessage(
          id: 'support_reply',
          sender: TicketMessageSender.support,
          text: t.status == 'Awaiting You'
              ? 'Hello! Thank you for contacting Healora Support. ${t.lastSnippet}'
              : t.lastSnippet,
          timestamp: t.updatedAt,
          isNew: t.unreadReplies > 0,
          attachment: t.attachmentCount > 0
              ? const TicketThreadAttachment(
                  name: 'profile-upload-error.png',
                  sizeLabel: 'PNG · 245 KB',
                  isPdf: false,
                )
              : null,
        ),
      );
    }

    if (t.status == 'Awaiting You') {
      msgs.add(
        const TicketThreadMessage(
          id: 'sys_awaiting',
          sender: TicketMessageSender.system,
          text: 'Additional information requested · 3:30 PM',
          timestamp: '3:30 PM',
        ),
      );
    }

    return msgs;
  }

  List<TicketActivityEntry> _buildInitialActivities(RecentSupportRequest t) {
    final list = <TicketActivityEntry>[];
    if (t.status == 'Awaiting You') {
      list.add(
        TicketActivityEntry(
          title: 'Additional information requested.',
          subtitle:
              'Healora Support asked for a screenshot of the error.',
          timestamp: '14 Dec 2026, 3:30 PM',
        ),
      );
    }
    if (t.status != 'Open') {
      list.add(
        const TicketActivityEntry(
          title: 'Ticket moved to In Progress.',
          subtitle: 'Your request is being reviewed by Healora Support.',
          timestamp: '14 Dec 2026, 11:20 AM',
        ),
      );
    }
    list.add(
      TicketActivityEntry(
        title: 'Support request created.',
        subtitle: 'Submitted under ${t.category}.',
        timestamp: '13 Dec 2026, 2:00 PM',
      ),
    );
    return list;
  }

  int _progressStageForStatus(String status) {
    return switch (status) {
      'Open' => 0,
      'In Progress' || 'Awaiting You' => 1,
      'Resolved' => 2,
      'Closed' => 4, // All 4 stages completed
      _ => 0,
    };
  }

  Future<void> _persistTicket(RecentSupportRequest next) async {
    setState(() => _ticket = next);
    await recordSupportTicketLocally(next);
  }

  Future<void> _handleBackOrLeave() async {
    if (!_hasUnsentReply) {
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    final discard = await showDiscardReplyConfirmSheet(context);
    if (discard && mounted) {
      setState(() => _allowPopOnce = true);
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _pickReplyAttachment() async {
    if (_pendingAttachments.length >= 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maximum of 3 attachments per reply reached.'),
        ),
      );
      return;
    }
    final source = await showAddAttachmentSourceSheet(context);
    if (source == null || !mounted) return;

    if (source == AttachmentPickSource.samplePdf) {
      setState(() {
        _pendingAttachments.add(
          const TicketThreadAttachment(
            name: 'error-log.pdf',
            sizeLabel: 'PDF · 180 KB',
            isPdf: true,
          ),
        );
      });
      return;
    }

    try {
      final XFile? picked = await _picker.pickImage(
        source: source == AttachmentPickSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      final name = picked.name.isEmpty ? 'screenshot.png' : picked.name;
      final kb = (bytes.length / 1024).clamp(1, 5120).round();
      setState(() {
        _pendingAttachments.add(
          TicketThreadAttachment(
            name: name,
            sizeLabel: 'PNG · $kb KB',
            isPdf: false,
            bytes: bytes,
          ),
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _pendingAttachments.add(
          const TicketThreadAttachment(
            name: 'profile-error.png',
            sizeLabel: 'PNG',
            isPdf: false,
            uploadError: "Couldn't upload this attachment",
          ),
        );
      });
    }
  }

  Future<void> _sendReply() async {
    final ticket = _ticket;
    if (ticket == null || widget.isOffline) return;
    final text = _replyCtrl.text.trim();
    if (text.isEmpty && _pendingAttachments.isEmpty) return;
    if (_pendingAttachments.any((a) => a.hasError)) return;

    final firstAtt =
        _pendingAttachments.isNotEmpty ? _pendingAttachments.first : null;
    final msgId = 'msg_${DateTime.now().millisecondsSinceEpoch}';
    final nowLabel = DateFormat('h:mm a').format(DateTime.now());

    final pendingMsg = TicketThreadMessage(
      id: msgId,
      sender: TicketMessageSender.patient,
      text: text.isNotEmpty ? text : 'Attached ${firstAtt?.name ?? 'file'}',
      timestamp: '$nowLabel · Sending...',
      attachment: firstAtt,
      sendState: TicketMessageSendState.sending,
    );

    _replyCtrl.clear();
    setState(() {
      _pendingAttachments.clear();
      _messages = [
        for (final m in _messages) m.copyWith(isNew: false),
        pendingMsg,
      ];
    });

    if (!kUseMockData) {
      try {
        await ref.read(phase3ApiServiceProvider).replyToSupportTicket(
          ticket.id,
          body: pendingMsg.text,
          attachments: [
            if (firstAtt != null)
              {
                'name': firstAtt.name,
                'sizeLabel': firstAtt.sizeLabel,
                'isPdf': firstAtt.isPdf,
              },
          ],
        );
      } catch (_) {}
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    if (!mounted) return;

    final deliveredMsg = pendingMsg.copyWith(
      timestamp: '$nowLabel · Delivered',
      sendState: TicketMessageSendState.delivered,
    );

    final nextTicket = ticket.copyWith(
      status: ticket.status == 'Awaiting You' ? 'In Progress' : ticket.status,
      updatedAt: 'Just now',
      lastSnippet: 'You replied: ${pendingMsg.text}',
      unreadReplies: 0,
      updatedEpochMs: DateTime.now().millisecondsSinceEpoch,
    );

    setState(() {
      _messages = [
        for (final m in _messages)
          if (m.id == msgId) deliveredMsg else m,
      ];
      _activities = [
        TicketActivityEntry(
          title: 'You replied to support.',
          subtitle: pendingMsg.text,
          timestamp: 'Just now',
        ),
        ..._activities,
      ];
    });
    await _persistTicket(nextTicket);
  }

  Future<void> _handleOptionMenu() async {
    final ticket = _ticket;
    if (ticket == null) return;
    final action = await showTicketOptionsSheet(
      context,
      canMarkResolved: ticket.isActive,
      canClose: ticket.status != 'Closed',
    );
    if (action == null || !mounted) return;

    switch (action) {
      case TicketOptionAction.copyId:
        await Clipboard.setData(ClipboardData(text: ticket.id));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Copied ${ticket.id} to clipboard.')),
          );
        }
      case TicketOptionAction.refresh:
        await _loadTicket();
      case TicketOptionAction.markResolved:
        final ok = await showMarkTicketResolvedSheet(context);
        if (ok && mounted) {
          if (!kUseMockData) {
            try {
              await ref
                  .read(phase3ApiServiceProvider)
                  .patchSupportTicket(ticket.id, status: 'Resolved');
            } catch (_) {}
          }
          final next = ticket.copyWith(
            status: 'Resolved',
            updatedAt: 'Just now',
            unreadReplies: 0,
            updatedEpochMs: DateTime.now().millisecondsSinceEpoch,
          );
          setState(() {
            _activities = [
              const TicketActivityEntry(
                title: 'Marked as Resolved.',
                subtitle: 'You marked this support request as resolved.',
                timestamp: 'Just now',
              ),
              ..._activities,
            ];
          });
          await _persistTicket(next);
        }
      case TicketOptionAction.closeTicket:
        final ok = await showCloseTicketConfirmSheet(context);
        if (ok && mounted) {
          if (!kUseMockData) {
            try {
              await ref
                  .read(phase3ApiServiceProvider)
                  .patchSupportTicket(ticket.id, status: 'Closed');
            } catch (_) {}
          }
          final next = ticket.copyWith(
            status: 'Closed',
            updatedAt: 'Just now',
            unreadReplies: 0,
            updatedEpochMs: DateTime.now().millisecondsSinceEpoch,
          );
          setState(() {
            _activities = [
              const TicketActivityEntry(
                title: 'Ticket closed.',
                subtitle: 'This support request has been closed.',
                timestamp: 'Just now',
              ),
              ..._activities,
            ];
          });
          await _persistTicket(next);
        }
      case TicketOptionAction.helpCentre:
        context.push('/help-centre');
    }
  }

  Future<void> _handleReopenTicket() async {
    final ticket = _ticket;
    if (ticket == null) return;
    final reason = await showReopenTicketSheet(context);
    if (reason == null || !mounted) return;
    if (!kUseMockData) {
      try {
        await ref.read(phase3ApiServiceProvider).patchSupportTicket(
              ticket.id,
              status: 'Open',
              reason: reason,
            );
      } catch (_) {}
    }

    final next = ticket.copyWith(
      status: 'Open',
      updatedAt: 'Just now',
      lastSnippet: reason,
      unreadReplies: 0,
      updatedEpochMs: DateTime.now().millisecondsSinceEpoch,
    );
    setState(() {
      _messages = [
        ..._messages,
        const TicketThreadMessage(
          id: 'sys_reopen',
          sender: TicketMessageSender.system,
          text: 'Ticket reopened · Just now',
          timestamp: 'Just now',
        ),
        TicketThreadMessage(
          id: 'msg_reopen_${DateTime.now().millisecondsSinceEpoch}',
          sender: TicketMessageSender.patient,
          text: reason,
          timestamp: 'Just now · Delivered',
        ),
      ];
      _activities = [
        TicketActivityEntry(
          title: 'Ticket reopened.',
          subtitle: reason,
          timestamp: 'Just now',
        ),
        ..._activities,
      ];
    });
    await _persistTicket(next);
  }

  void _openAttachment(TicketThreadAttachment att) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        pageBuilder: (_, __, ___) => TicketAttachmentViewerScreen(
          attachment: att,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final patient = ref.watch(authControllerProvider).value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final isTablet = MediaQuery.sizeOf(context).width >= 760;
    final strings = TicketDetailsStrings.forLanguage(_language);

    return PopScope(
      canPop: _allowPopOnce || !_hasUnsentReply,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackOrLeave();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              _DetailsTopBar(
                title: strings.appBarTitle,
                showMenu: !_isLoading && _loadError == null && _ticket != null,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                onBack: _handleBackOrLeave,
                onMenuTap: _handleOptionMenu,
              ),
              Expanded(
                child: patient == null && !_isLoading
                    ? _SessionExpiredTicketsView(
                        subtleText: subtleText,
                        onSignIn: () => context.go('/login'),
                      )
                    : _isLoading
                        ? _ConversationLoadingSkeleton(
                            surfaceColor: surfaceColor,
                            borderColor: borderColor,
                          )
                        : _loadError != null
                            ? _DetailsErrorView(
                                message: _loadError!,
                                borderColor: borderColor,
                                subtleText: subtleText,
                                onRetry: _loadTicket,
                                onBackTickets: () =>
                                    Navigator.of(context).maybePop(),
                              )
                            : _ticket == null
                                ? _UnavailableTicketView(
                                    primaryColor: primaryColor,
                                    subtleText: subtleText,
                                    onBackTickets: () =>
                                        Navigator.of(context).maybePop(),
                                  )
                                : isTablet
                                    ? _buildTabletBody(
                                        ticket: _ticket!,
                                        patient: patient,
                                        strings: strings,
                                        isDark: isDark,
                                        surfaceColor: surfaceColor,
                                        borderColor: borderColor,
                                        primaryColor: primaryColor,
                                        subtleText: subtleText,
                                      )
                                    : _buildMobileBody(
                                        ticket: _ticket!,
                                        patient: patient,
                                        strings: strings,
                                        isDark: isDark,
                                        surfaceColor: surfaceColor,
                                        borderColor: borderColor,
                                        primaryColor: primaryColor,
                                        subtleText: subtleText,
                                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileBody({
    required RecentSupportRequest ticket,
    required Patient? patient,
    required TicketDetailsStrings strings,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            children: [
              _TicketOverviewHeaderCard(
                ticket: ticket,
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                onCopyId: () async {
                  await Clipboard.setData(ClipboardData(text: ticket.id));
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Copied ${ticket.id}.')),
                    );
                  }
                },
              ),
              const SizedBox(height: 12),
              _TicketProgressStepperCard(
                activeStage: _progressStageForStatus(ticket.status),
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
              ),
              if (ticket.status == 'Awaiting You') ...[
                const SizedBox(height: 12),
                _ActionRequiredDetailBanner(
                  strings: strings,
                  isDark: isDark,
                  surfaceColor: surfaceColor,
                  onReplyNow: () {
                    setState(() => _tab = _TicketDetailTab.conversation);
                    _replyFocusNode.requestFocus();
                  },
                ),
              ],
              const SizedBox(height: 14),
              _DetailsSegmentedTabs(
                strings: strings,
                selected: _tab,
                unreadCount: ticket.unreadReplies,
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                onSelect: (t) => setState(() => _tab = t),
              ),
              const SizedBox(height: 14),
              if (widget.isOffline && _tab == _TicketDetailTab.conversation) ...[
                _OfflineConversationNotice(
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  subtleText: subtleText,
                ),
                const SizedBox(height: 12),
              ],
              switch (_tab) {
                _TicketDetailTab.conversation => _buildConversationTab(
                    ticket: ticket,
                    isDark: isDark,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                  ),
                _TicketDetailTab.details => _buildDetailsTab(
                    ticket: ticket,
                    patient: patient,
                    isDark: isDark,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                  ),
                _TicketDetailTab.activity => _buildActivityTab(
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                  ),
              },
            ],
          ),
        ),
        _buildBottomComposerOrBanner(
          ticket: ticket,
          strings: strings,
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
      ],
    );
  }

  Widget _buildTabletBody({
    required RecentSupportRequest ticket,
    required Patient? patient,
    required TicketDetailsStrings strings,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 340,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TicketOverviewHeaderCard(
                        ticket: ticket,
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                        onCopyId: () async {
                          await Clipboard.setData(
                            ClipboardData(text: ticket.id),
                          );
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Copied ${ticket.id}.')),
                            );
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      _TicketProgressStepperCard(
                        activeStage: _progressStageForStatus(ticket.status),
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                      ),
                      if (ticket.status == 'Awaiting You') ...[
                        const SizedBox(height: 12),
                        _ActionRequiredDetailBanner(
                          strings: strings,
                          isDark: isDark,
                          surfaceColor: surfaceColor,
                          onReplyNow: () {
                            setState(
                              () => _tab = _TicketDetailTab.conversation,
                            );
                            _replyFocusNode.requestFocus();
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  children: [
                    _DetailsSegmentedTabs(
                      strings: strings,
                      selected: _tab,
                      unreadCount: ticket.unreadReplies,
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      onSelect: (t) => setState(() => _tab = t),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.only(bottom: 20),
                        children: [
                          if (widget.isOffline &&
                              _tab == _TicketDetailTab.conversation) ...[
                            _OfflineConversationNotice(
                              surfaceColor: surfaceColor,
                              borderColor: borderColor,
                              subtleText: subtleText,
                            ),
                            const SizedBox(height: 12),
                          ],
                          switch (_tab) {
                            _TicketDetailTab.conversation =>
                              _buildConversationTab(
                                ticket: ticket,
                                isDark: isDark,
                                surfaceColor: surfaceColor,
                                borderColor: borderColor,
                                primaryColor: primaryColor,
                                subtleText: subtleText,
                              ),
                            _TicketDetailTab.details => _buildDetailsTab(
                                ticket: ticket,
                                patient: patient,
                                isDark: isDark,
                                surfaceColor: surfaceColor,
                                borderColor: borderColor,
                                primaryColor: primaryColor,
                                subtleText: subtleText,
                              ),
                            _TicketDetailTab.activity => _buildActivityTab(
                                surfaceColor: surfaceColor,
                                borderColor: borderColor,
                                primaryColor: primaryColor,
                                subtleText: subtleText,
                              ),
                          },
                        ],
                      ),
                    ),
                    _buildBottomComposerOrBanner(
                      ticket: ticket,
                      strings: strings,
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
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

  Widget _buildConversationTab({
    required RecentSupportRequest ticket,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    var showedNewDivider = false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final msg in _messages) ...[
          if (msg.dateGroupLabel != null) ...[
            _DateDividerLabel(
              label: msg.dateGroupLabel!,
              borderColor: borderColor,
              subtleText: subtleText,
            ),
            const SizedBox(height: 10),
          ],
          if (msg.isNew && !showedNewDivider) ...[
            Builder(
              builder: (_) {
                showedNewDivider = true;
                return _DateDividerLabel(
                  label: 'New messages',
                  borderColor: primaryColor.withValues(alpha: 0.45),
                  subtleText: primaryColor,
                );
              },
            ),
            const SizedBox(height: 10),
          ],
          if (msg.sender == TicketMessageSender.system)
            _SystemActivityPill(
              text: msg.text,
              isDark: isDark,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              subtleText: subtleText,
            )
          else if (msg.sender == TicketMessageSender.patient)
            _PatientBubble(
              message: msg,
              isDark: isDark,
              primaryColor: primaryColor,
              subtleText: subtleText,
              onOpenAttachment: _openAttachment,
            )
          else
            _SupportBubble(
              message: msg,
              isDark: isDark,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              primaryColor: primaryColor,
              subtleText: subtleText,
              onOpenAttachment: _openAttachment,
            ),
          const SizedBox(height: 10),
        ],
        if (ticket.status == 'Resolved') ...[
          const SizedBox(height: 6),
          _ResolvedExperienceSurveyCard(
            starRating: _starRating,
            submitted: _ratingSubmitted,
            commentController: _ratingCommentCtrl,
            isDark: isDark,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onStarTap: (s) => setState(() => _starRating = s),
            onSubmit: () async {
              setState(() => _ratingSubmitted = true);
              if (!kUseMockData) {
                try {
                  await ref.read(phase3ApiServiceProvider).patchSupportTicket(
                        ticket.id,
                        rating: _starRating,
                        ratingComment: _ratingCommentCtrl.text.trim(),
                      );
                } catch (_) {}
              }
            },
          ),
        ],
      ],
    );
  }

  Widget _buildDetailsTab({
    required RecentSupportRequest ticket,
    required Patient? patient,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Request Information',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _DetailMetaCell(
                      label: 'Ticket Reference',
                      value: ticket.id,
                      subtleText: subtleText,
                    ),
                  ),
                  Expanded(
                    child: _DetailMetaCell(
                      label: 'Current Status',
                      value: ticket.status,
                      subtleText: subtleText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _DetailMetaCell(
                      label: 'Category',
                      value: ticket.category,
                      subtleText: subtleText,
                    ),
                  ),
                  Expanded(
                    child: _DetailMetaCell(
                      label: 'Issue Type',
                      value: ticket.issueType ?? 'General',
                      subtleText: subtleText,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Original Description',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                ticket.message.isNotEmpty ? ticket.message : ticket.subject,
                style:
                    TextStyle(fontSize: 12.5, color: subtleText, height: 1.45),
              ),
            ],
          ),
        ),
        if (ticket.attachmentCount > 0) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Original Attachments',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _openAttachment(
                    const TicketThreadAttachment(
                      name: 'profile-upload-error.png',
                      sizeLabel: 'PNG · 245 KB',
                      isPdf: false,
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkSurfaceAlt
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Icon(LucideIcons.image, size: 17, color: primaryColor),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'profile-upload-error.png',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'PNG · 245 KB',
                                style: TextStyle(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'View',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: primaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (patient != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Contact Information',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '${patient.fullName} · ${patient.email}',
                  style: TextStyle(fontSize: 12.5, color: subtleText),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildActivityTab({
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          for (var i = 0; i < _activities.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: primaryColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _activities[i].title,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _activities[i].subtitle,
                        style: TextStyle(fontSize: 12, color: subtleText),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _activities[i].timestamp,
                        style: TextStyle(fontSize: 11, color: subtleText),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (i < _activities.length - 1) const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }

  Widget _buildBottomComposerOrBanner({
    required RecentSupportRequest ticket,
    required TicketDetailsStrings strings,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    if (ticket.status == 'Resolved') {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        decoration: BoxDecoration(
          color: surfaceColor,
          border: Border(top: BorderSide(color: borderColor)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(LucideIcons.circleCheck, size: 17, color: primaryColor),
                const SizedBox(width: 8),
                const Text(
                  'This issue has been resolved.',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _handleReopenTicket,
                    style: FilledButton.styleFrom(
                      backgroundColor: isDark
                          ? const Color(0xFF0E3E3A)
                          : const Color(0xFFD5F5EE),
                      foregroundColor: primaryColor,
                      minimumSize: const Size(0, 42),
                    ),
                    child: const Text('Reopen Ticket'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      side: BorderSide(color: borderColor),
                    ),
                    child: const Text('Back to My Tickets'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (ticket.status == 'Closed') {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        decoration: BoxDecoration(
          color: surfaceColor,
          border: Border(top: BorderSide(color: borderColor)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(LucideIcons.lock, size: 16, color: subtleText),
                const SizedBox(width: 8),
                const Text(
                  'This ticket is closed.',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () => context.push('/support'),
              child: const Text('New Support Request'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: const Text('Back to My Tickets'),
            ),
          ],
        ),
      );
    }

    final canSend = !widget.isOffline &&
        (_replyCtrl.text.trim().isNotEmpty || _pendingAttachments.isNotEmpty) &&
        _pendingAttachments.every((a) => !a.hasError);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < _pendingAttachments.length; i++) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: _pendingAttachments[i].hasError
                    ? (isDark
                        ? const Color(0xFF2D161A)
                        : const Color(0xFFFEF2F2))
                    : (isDark
                        ? AppColors.darkSurfaceAlt
                        : const Color(0xFFF8FAFC)),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _pendingAttachments[i].hasError
                      ? AppColors.error.withValues(alpha: 0.4)
                      : borderColor,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _pendingAttachments[i].isPdf
                        ? LucideIcons.fileText
                        : LucideIcons.image,
                    size: 16,
                    color: _pendingAttachments[i].hasError
                        ? AppColors.error
                        : primaryColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _pendingAttachments[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          _pendingAttachments[i].uploadError ??
                              _pendingAttachments[i].sizeLabel,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: _pendingAttachments[i].hasError
                                ? AppColors.error
                                : subtleText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        setState(() => _pendingAttachments.removeAt(i)),
                    icon: const Icon(Icons.close_rounded, size: 16),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                onPressed: widget.isOffline ? null : _pickReplyAttachment,
                icon: Icon(LucideIcons.paperclip, size: 19, color: subtleText),
              ),
              Expanded(
                child: TextField(
                  controller: _replyCtrl,
                  focusNode: _replyFocusNode,
                  enabled: !widget.isOffline,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 2000,
                  buildCounter: (_,
                          {required currentLength,
                          required isFocused,
                          maxLength}) =>
                      null,
                  style: const TextStyle(fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: strings.writeReplyHint,
                    hintStyle: TextStyle(fontSize: 13, color: subtleText),
                    filled: true,
                    fillColor: isDark
                        ? AppColors.darkSurfaceAlt
                        : const Color(0xFFF8FAFC),
                    constraints: const BoxConstraints(minHeight: 42),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: primaryColor),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: canSend
                    ? primaryColor
                    : (isDark
                        ? AppColors.darkSurfaceAlt
                        : const Color(0xFFE2E8F0)),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: canSend ? _sendReply : null,
                  child: SizedBox(
                    width: 42,
                    height: 42,
                    child: Icon(
                      LucideIcons.sendHorizontal,
                      size: 18,
                      color: canSend ? Colors.white : subtleText,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            strings.footerNotice,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10, color: subtleText),
          ),
        ],
      ),
    );
  }
}

class _DetailsTopBar extends StatelessWidget {
  const _DetailsTopBar({
    required this.title,
    required this.showMenu,
    required this.surfaceColor,
    required this.borderColor,
    required this.onBack,
    required this.onMenuTap,
  });

  final String title;
  final bool showMenu;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onBack;
  final VoidCallback onMenuTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            _TopButton(
              icon: Icons.arrow_back,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              onTap: onBack,
            ),
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (showMenu)
              _TopButton(
                icon: Icons.more_vert_rounded,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                onTap: onMenuTap,
              )
            else
              const SizedBox(width: 40),
          ],
        ),
      ),
    );
  }
}

class _TopButton extends StatelessWidget {
  const _TopButton({
    required this.icon,
    required this.surfaceColor,
    required this.borderColor,
    required this.onTap,
  });

  final IconData icon;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(width: 40, height: 40, child: Icon(icon, size: 20)),
      ),
    );
  }
}

class _TicketOverviewHeaderCard extends StatelessWidget {
  const _TicketOverviewHeaderCard({
    required this.ticket,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onCopyId,
  });

  final RecentSupportRequest ticket;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onCopyId;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3330)
                      : const Color(0xFFE6F7F4),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(LucideIcons.user, size: 14, color: primaryColor),
              ),
              const SizedBox(width: 8),
              Text(
                ticket.id,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: subtleText,
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                onTap: onCopyId,
                child: Icon(LucideIcons.copy, size: 13, color: subtleText),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3E3A)
                      : const Color(0xFFDFF7F2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  ticket.status,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: primaryColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF0E3E3A)
                  : const Color(0xFFDFF7F2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Demo Support',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: primaryColor,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            ticket.subject,
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            ticket.issueType != null
                ? '${ticket.category} · ${ticket.issueType}'
                : ticket.category,
            style: TextStyle(fontSize: 12, color: subtleText),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: borderColor),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _DetailMetaCell(
                  label: 'Created',
                  value: '13 Dec 2026, 2:00 PM',
                  subtleText: subtleText,
                ),
              ),
              Expanded(
                child: _DetailMetaCell(
                  label: 'Last updated',
                  value: ticket.updatedAt,
                  subtleText: subtleText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailMetaCell extends StatelessWidget {
  const _DetailMetaCell({
    required this.label,
    required this.value,
    required this.subtleText,
  });

  final String label;
  final String value;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 10.5, color: subtleText)),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _TicketProgressStepperCard extends StatelessWidget {
  const _TicketProgressStepperCard({
    required this.activeStage,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
  });

  final int activeStage; // 0..4
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    const labels = ['Submitted', 'Under Review', 'Resolved', 'Closed'];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            Expanded(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: i == 0
                            ? const SizedBox.shrink()
                            : Divider(
                                height: 2,
                                thickness: 2,
                                color: i <= activeStage
                                    ? primaryColor
                                    : borderColor,
                              ),
                      ),
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: i < activeStage
                              ? primaryColor
                              : i == activeStage
                                  ? primaryColor.withValues(alpha: 0.14)
                                  : Colors.transparent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color:
                                i <= activeStage ? primaryColor : borderColor,
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: i < activeStage
                              ? const Icon(
                                  LucideIcons.check,
                                  size: 13,
                                  color: Colors.white,
                                )
                              : i == activeStage
                                  ? Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: primaryColor,
                                        shape: BoxShape.circle,
                                      ),
                                    )
                                  : null,
                        ),
                      ),
                      Expanded(
                        child: i == labels.length - 1
                            ? const SizedBox.shrink()
                            : Divider(
                                height: 2,
                                thickness: 2,
                                color: i < activeStage
                                    ? primaryColor
                                    : borderColor,
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight:
                          i <= activeStage ? FontWeight.w700 : FontWeight.w500,
                      color: i <= activeStage ? null : subtleText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActionRequiredDetailBanner extends StatelessWidget {
  const _ActionRequiredDetailBanner({
    required this.strings,
    required this.isDark,
    required this.surfaceColor,
    required this.onReplyNow,
  });

  final TicketDetailsStrings strings;
  final bool isDark;
  final Color surfaceColor;
  final VoidCallback onReplyNow;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF2B2416)
                      : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  LucideIcons.messageSquareText,
                  size: 15,
                  color: Color(0xFFD97706),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  strings.awaitingTitle,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            strings.awaitingSubtitle,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: onReplyNow,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFD97706),
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            child: Text(
              strings.replyNow,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailsSegmentedTabs extends StatelessWidget {
  const _DetailsSegmentedTabs({
    required this.strings,
    required this.selected,
    required this.unreadCount,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.onSelect,
  });

  final TicketDetailsStrings strings;
  final _TicketDetailTab selected;
  final int unreadCount;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final ValueChanged<_TicketDetailTab> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget tabBtn(
      _TicketDetailTab tab,
      String label, {
      int badge = 0,
    }) {
      final isSel = tab == selected;
      return Expanded(
        child: Material(
          color: isSel
              ? (isDark ? const Color(0xFF0E3E3A) : const Color(0xFFDFF7F2))
              : surfaceColor,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onSelect(tab),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                      color: isSel ? primaryColor : null,
                    ),
                  ),
                  if (badge > 0) ...[
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: primaryColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$badge',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          tabBtn(
            _TicketDetailTab.conversation,
            strings.conversationTab,
            badge: unreadCount,
          ),
          tabBtn(_TicketDetailTab.details, strings.detailsTab),
          tabBtn(_TicketDetailTab.activity, strings.activityTab),
        ],
      ),
    );
  }
}

class _DateDividerLabel extends StatelessWidget {
  const _DateDividerLabel({
    required this.label,
    required this.borderColor,
    required this.subtleText,
  });

  final String label;
  final Color borderColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Divider(height: 1, color: borderColor)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: subtleText,
            ),
          ),
        ),
        Expanded(child: Divider(height: 1, color: borderColor)),
      ],
    );
  }
}

class _SystemActivityPill extends StatelessWidget {
  const _SystemActivityPill({
    required this.text,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
  });

  final String text;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurfaceAlt : surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: subtleText),
        ),
      ),
    );
  }
}

class _PatientBubble extends StatelessWidget {
  const _PatientBubble({
    required this.message,
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
    required this.onOpenAttachment,
  });

  final TicketThreadMessage message;
  final bool isDark;
  final Color primaryColor;
  final Color subtleText;
  final ValueChanged<TicketThreadAttachment> onOpenAttachment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0A473E)
                    : const Color(0xFFD5F5EE),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.text,
                    style: const TextStyle(fontSize: 13, height: 1.4),
                  ),
                  if (message.attachment != null) ...[
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () => onOpenAttachment(message.attachment!),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              message.attachment!.isPdf
                                  ? LucideIcons.fileText
                                  : LucideIcons.image,
                              size: 15,
                              color: primaryColor,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                message.attachment!.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              message.timestamp,
              style: TextStyle(fontSize: 10.5, color: subtleText),
            ),
          ],
        ),
      ),
    );
  }
}

class _SupportBubble extends StatelessWidget {
  const _SupportBubble({
    required this.message,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onOpenAttachment,
  });

  final TicketThreadMessage message;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final ValueChanged<TicketThreadAttachment> onOpenAttachment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0E3330)
                    : const Color(0xFFE6F7F4),
                shape: BoxShape.circle,
              ),
              child: Icon(
                LucideIcons.headphones,
                size: 14,
                color: primaryColor,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Healora Support',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(4),
                        topRight: Radius.circular(16),
                        bottomLeft: Radius.circular(16),
                        bottomRight: Radius.circular(16),
                      ),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          message.text,
                          style: const TextStyle(fontSize: 13, height: 1.4),
                        ),
                        if (message.attachment != null) ...[
                          const SizedBox(height: 8),
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => onOpenAttachment(message.attachment!),
                            child: Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.darkSurfaceAlt
                                    : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: borderColor),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    message.attachment!.isPdf
                                        ? LucideIcons.fileText
                                        : LucideIcons.image,
                                    size: 16,
                                    color: primaryColor,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          message.attachment!.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          message.attachment!.sizeLabel,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: subtleText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    'View',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: primaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    message.timestamp,
                    style: TextStyle(fontSize: 10.5, color: subtleText),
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

class _ResolvedExperienceSurveyCard extends StatelessWidget {
  const _ResolvedExperienceSurveyCard({
    required this.starRating,
    required this.submitted,
    required this.commentController,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onStarTap,
    required this.onSubmit,
  });

  final int starRating;
  final bool submitted;
  final TextEditingController commentController;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final ValueChanged<int> onStarTap;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    if (submitted) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0A2E2B) : const Color(0xFFD5F5EE),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(LucideIcons.circleCheck, size: 22, color: primaryColor),
            const SizedBox(height: 6),
            const Text(
              'Thank you for your feedback.',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
            Text(
              'Your rating helps us improve Healora Support.',
              style: TextStyle(fontSize: 11.5, color: subtleText),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          const Text(
            'How was your support experience?',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var s = 1; s <= 5; s++)
                IconButton(
                  onPressed: () => onStarTap(s),
                  icon: Icon(
                    s <= starRating
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: s <= starRating
                        ? const Color(0xFFF59E0B)
                        : subtleText,
                    size: 28,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: commentController,
            maxLines: 2,
            style: const TextStyle(fontSize: 12.5),
            decoration: InputDecoration(
              hintText: 'Optional feedback...',
              hintStyle: TextStyle(fontSize: 12, color: subtleText),
              constraints: const BoxConstraints(minHeight: 56),
              contentPadding: const EdgeInsets.all(10),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: starRating > 0 ? onSubmit : null,
              child: const Text('Submit Feedback'),
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineConversationNotice extends StatelessWidget {
  const _OfflineConversationNotice({
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.wifiOff, size: 16, color: Color(0xFFD97706)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              "You're offline. New messages can't be sent right now.",
              style: TextStyle(fontSize: 11.5, color: subtleText),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConversationLoadingSkeleton extends StatelessWidget {
  const _ConversationLoadingSkeleton({
    required this.surfaceColor,
    required this.borderColor,
  });

  final Color surfaceColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final shimmer = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSurfaceAlt
        : const Color(0xFFE9EEF3);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Container(
          height: 120,
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            width: 240,
            height: 64,
            decoration: BoxDecoration(
              color: shimmer,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: 240,
            height: 76,
            decoration: BoxDecoration(
              color: shimmer,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailsErrorView extends StatelessWidget {
  const _DetailsErrorView({
    required this.message,
    required this.borderColor,
    required this.subtleText,
    required this.onRetry,
    required this.onBackTickets,
  });

  final String message;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onRetry;
  final VoidCallback onBackTickets;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.circleAlert,
                size: 26,
                color: AppColors.error,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              "Couldn't load this ticket.",
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onRetry,
                child: const Text('Try Again'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onBackTickets,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: borderColor),
                ),
                child: const Text('Back to My Tickets'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnavailableTicketView extends StatelessWidget {
  const _UnavailableTicketView({
    required this.primaryColor,
    required this.subtleText,
    required this.onBackTickets,
  });

  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onBackTickets;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.ticket, size: 32, color: subtleText),
            const SizedBox(height: 12),
            const Text(
              'This support request is unavailable.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'This ticket may no longer be accessible.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onBackTickets,
                child: const Text('Back to My Tickets'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionExpiredTicketsView extends StatelessWidget {
  const _SessionExpiredTicketsView({
    required this.subtleText,
    required this.onSignIn,
  });

  final Color subtleText;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: const Color(0xFFD97706).withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.lock,
                size: 24,
                color: Color(0xFFD97706),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Your session has expired.',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Your private conversation and unsent drafts were cleared. Please sign in again to continue.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onSignIn,
                child: const Text('Sign In Again'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
