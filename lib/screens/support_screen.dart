// lib/screens/support_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_colors.dart';
import '../services/smart_bot_engine.dart';

// ─────────────────────────────────────────────────────────────────────────────
// SUPPORT SCREEN
// ─────────────────────────────────────────────────────────────────────────────

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  String _userId = '';
  String _userEmail = '';
  String _userName = '';

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _loadUser();
  }

  Future<void> _loadUser() async {
    final box = await Hive.openBox('userBox');
    final auth = Supabase.instance.client.auth.currentUser;
    setState(() {
      _userId = auth?.id ?? '';
      _userEmail = (box.get('email') ?? auth?.email ?? '') as String;
      _userName = (box.get('name') ?? '') as String;
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: c.pageBg,
      appBar: AppBar(
        backgroundColor: isDark ? c.surface : cs.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Support & Feedback',
            style: TextStyle(fontWeight: FontWeight.bold)),
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          indicatorSize: TabBarIndicatorSize.label,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(icon: Icon(Icons.smart_toy_outlined, size: 18), text: 'AI Chat'),
            Tab(icon: Icon(Icons.star_outline, size: 18), text: 'Feedback'),
            Tab(icon: Icon(Icons.bug_report_outlined, size: 18), text: 'Bug Report'),
            Tab(icon: Icon(Icons.lightbulb_outline, size: 18), text: 'Feature Request'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _AiChatTab(userName: _userName, userEmail: _userEmail, userId: _userId),
          _FormTab(
            type: 'feedback',
            userId: _userId,
            userEmail: _userEmail,
            hasRating: true,
            title: 'Rate Your Experience',
            subtitle: 'How would you rate AccelLearn?',
            hint: 'Share what you love or what could be better...',
            icon: Icons.star_outline,
            accentColor: const Color(0xFFF9A825),
          ),
          _FormTab(
            type: 'bug',
            userId: _userId,
            userEmail: _userEmail,
            hasRating: false,
            title: 'Report a Bug',
            subtitle: 'Describe the issue as clearly as possible',
            hint: 'What happened? What were you doing when it occurred? What device are you using?',
            icon: Icons.bug_report_outlined,
            accentColor: Colors.red,
          ),
          _FormTab(
            type: 'feature',
            userId: _userId,
            userEmail: _userEmail,
            hasRating: false,
            title: 'Request a Feature',
            subtitle: 'Tell us what would make AccelLearn better',
            hint: 'Describe the feature and why it would be useful...',
            icon: Icons.lightbulb_outline,
            accentColor: Colors.teal,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// AI CHAT TAB
// ─────────────────────────────────────────────────────────────────────────────

class _ChatMessage {
  final String text;
  final bool isUser;
  final DateTime time;
  _ChatMessage({required this.text, required this.isUser})
      : time = DateTime.now();
}

class _AiChatTab extends StatefulWidget {
  final String userName;
  final String userEmail;
  final String userId;
  const _AiChatTab({required this.userName, required this.userEmail, required this.userId});

  @override
  State<_AiChatTab> createState() => _AiChatTabState();
}

enum _EscalationStep { none, collectingPhone, collectingMessage, done }

class _AiChatTabState extends State<_AiChatTab> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _isTyping = false;

  final SmartBotEngine _bot = SmartBotEngine();
  _EscalationStep _escalation = _EscalationStep.none;
  String _escalationPhone = '';

  static const _suggestions = [
    'How do I get Premium?',
    'How does Quiz Mode work?',
    'I have a payment issue',
    'How do I reset my password?',
    'Talk to a human',
  ];

  @override
  void initState() {
    super.initState();
    _messages.add(_ChatMessage(
      text: "Hi${widget.userName.isNotEmpty ? ', ${widget.userName.split(' ').first}' : ''}! 👋 "
          "I'm the AccelLearn AI assistant.\n\n"
          "I can help with Premium, payments, Quiz Mode, past questions, account issues, and more.\n\n"
          "What can I help you with?",
      isUser: false,
    ));
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    final msg = text.trim();
    if (msg.isEmpty) return;

    _controller.clear();
    setState(() {
      _messages.add(_ChatMessage(text: msg, isUser: true));
      _isTyping = true;
    });
    _scrollToBottom();

    // Handle escalation flow
    if (_escalation == _EscalationStep.collectingPhone) {
      await _handlePhoneCollection(msg);
      return;
    }
    if (_escalation == _EscalationStep.collectingMessage) {
      await _handleMessageCollection(msg);
      return;
    }

    // Check for "yes" after an escalation offer
    final lastBotMsg = _messages.where((m) => !m.isUser).lastOrNull;
    final wasOfferingEscalation = lastBotMsg?.text.contains('escalate') ?? false;
    if (wasOfferingEscalation && _bot.isAffirmative(msg)) {
      await _startEscalation();
      return;
    }

    // Normal bot response
    final response = _bot.getResponse(msg);
    final delay = 500 + (response.text.length * 5).clamp(0, 1500);
    await Future.delayed(Duration(milliseconds: delay));

    if (!mounted) return;

    if (response.isEscalation) {
      await _startEscalation();
      return;
    }

    setState(() {
      _isTyping = false;
      _messages.add(_ChatMessage(text: response.text, isUser: false));
    });
    _scrollToBottom();
  }

  Future<void> _startEscalation() async {
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;

    _escalation = _EscalationStep.collectingPhone;
    setState(() {
      _isTyping = false;
      _messages.add(_ChatMessage(
        text: "I'll connect you with our support team. 📞\n\n"
            "First, please provide your **phone number** so we can reach you "
            "(or type \"skip\" if you prefer email only).",
        isUser: false,
      ));
    });
    _scrollToBottom();
  }

  Future<void> _handlePhoneCollection(String input) async {
    await Future.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;

    final lower = input.toLowerCase().trim();
    _escalationPhone = (lower == 'skip' || lower == 'no') ? 'Not provided' : input.trim();

    _escalation = _EscalationStep.collectingMessage;
    setState(() {
      _isTyping = false;
      _messages.add(_ChatMessage(
        text: "Got it! ✅\n\n"
            "Now please **describe your issue** in detail. "
            "Include any relevant info (payment reference, error messages, what you were doing, etc.).",
        isUser: false,
      ));
    });
    _scrollToBottom();
  }

  Future<void> _handleMessageCollection(String input) async {
    await Future.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;

    _escalation = _EscalationStep.done;

    // Save to Supabase
    try {
      await Supabase.instance.client.from('support_tickets').insert({
        'user_id': widget.userId.isNotEmpty ? widget.userId : null,
        'type': 'escalation',
        'message': input.trim(),
        'email': widget.userEmail,
        'rating': null,
      });
    } catch (e) {
      debugPrint('Escalation save error: $e');
    }

    // Compose and launch mailto
    final subject = Uri.encodeComponent('AccelLearn Support Escalation');
    final body = Uri.encodeComponent(
      'ESCALATED SUPPORT REQUEST\n'
      '════════════════════════\n\n'
      'User Name: ${widget.userName}\n'
      'User Email: ${widget.userEmail}\n'
      'User ID: ${widget.userId}\n'
      'Phone: $_escalationPhone\n\n'
      'Issue Description:\n$input\n\n'
      'Chat History:\n${_messages.map((m) => "${m.isUser ? "USER" : "BOT"}: ${m.text}").join("\n\n")}\n'
    );
    final mailto = Uri.parse('mailto:accellearnteam@gmail.com?subject=$subject&body=$body');

    try {
      await launchUrl(mailto);
    } catch (e) {
      debugPrint('mailto launch error: $e');
    }

    setState(() {
      _isTyping = false;
      _messages.add(_ChatMessage(
        text: "✅ **Your case has been submitted!**\n\n"
            "📧 A detailed report has been sent to our support team at **accellearnteam@gmail.com**.\n\n"
            "We'll get back to you within **24-48 hours** via:\n"
            "• Email: ${widget.userEmail}\n"
            "${_escalationPhone != 'Not provided' ? '• Phone: $_escalationPhone\n' : ''}\n"
            "Thank you for your patience! 🙏\n\n"
            "Is there anything else I can help with?",
        isUser: false,
      ));
    });

    // Reset escalation state for potential new questions
    _escalation = _EscalationStep.none;
    _escalationPhone = '';
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        // Messages list
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            itemCount: _messages.length + (_isTyping ? 1 : 0),
            itemBuilder: (_, i) {
              if (_isTyping && i == _messages.length) {
                return _TypingIndicator();
              }
              final msg = _messages[i];
              return _MessageBubble(message: msg, cs: cs, c: c, isDark: isDark);
            },
          ),
        ),

        // Quick suggestions (only show early in conversation)
        if (_messages.length <= 2 && _escalation == _EscalationStep.none)
          Container(
            height: 38,
            margin: const EdgeInsets.only(bottom: 8),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _suggestions.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => _send(_suggestions[i]),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: cs.primary.withOpacity(0.09),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: cs.primary.withOpacity(0.25)),
                  ),
                  child: Text(_suggestions[i],
                      style: TextStyle(
                          fontSize: 12,
                          color: cs.primary,
                          fontWeight: FontWeight.w500)),
                ),
              ),
            ),
          ),

        // Input bar
        Container(
          padding: EdgeInsets.fromLTRB(
              12, 10, 12, MediaQuery.of(context).viewInsets.bottom + 12),
          decoration: BoxDecoration(
            color: c.cardBg,
            border: Border(top: BorderSide(color: c.divider)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  style: TextStyle(color: c.textPrimary, fontSize: 14),
                  maxLines: 3,
                  minLines: 1,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _send,
                  decoration: InputDecoration(
                    hintText: _escalation == _EscalationStep.collectingPhone
                        ? 'Enter your phone number...'
                        : _escalation == _EscalationStep.collectingMessage
                            ? 'Describe your issue...'
                            : 'Ask me anything...',
                    hintStyle: TextStyle(color: c.textHint, fontSize: 13),
                    filled: true,
                    fillColor: isDark ? c.surface : Colors.grey.shade50,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: c.divider),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: c.divider),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide:
                          BorderSide(color: cs.primary, width: 1.5),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _isTyping ? null : () => _send(_controller.text),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 44, height: 44,
                  decoration: BoxDecoration(
                    color: _isTyping
                        ? cs.primary.withOpacity(0.4)
                        : cs.primary,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.send_rounded,
                      color: Colors.white, size: 20),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final _ChatMessage message;
  final ColorScheme cs;
  final AppColors c;
  final bool isDark;

  const _MessageBubble({
    required this.message,
    required this.cs,
    required this.c,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            Container(
              width: 30, height: 30,
              decoration: BoxDecoration(
                color: cs.primary.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text('🤖', style: const TextStyle(fontSize: 16)),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isUser
                    ? cs.primary
                    : isDark
                        ? c.cardBg
                        : Colors.grey.shade100,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isUser ? 16 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 16),
                ),
                border: isUser
                    ? null
                    : Border.all(color: c.divider),
              ),
              child: Text(
                message.text,
                style: TextStyle(
                  color: isUser ? Colors.white : c.textPrimary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ),
          ),
          if (isUser) const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class _TypingIndicator extends StatefulWidget {
  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 30, height: 30,
            decoration: BoxDecoration(
              color: cs.primary.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Text('🤖', style: TextStyle(fontSize: 16)),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? c.cardBg : Colors.grey.shade100,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
                bottomRight: Radius.circular(16),
                bottomLeft: Radius.circular(4),
              ),
              border: Border.all(color: c.divider),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(3, (i) {
                return AnimatedBuilder(
                  animation: _ctrl,
                  builder: (_, __) {
                    final offset = (i * 0.3).clamp(0.0, 1.0);
                    final opacity = ((_ctrl.value - offset).abs() < 0.5)
                        ? 1.0
                        : 0.3;
                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      width: 7, height: 7,
                      decoration: BoxDecoration(
                        color: c.textSecondary.withOpacity(opacity),
                        shape: BoxShape.circle,
                      ),
                    );
                  },
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FEEDBACK / BUG / FEATURE FORM TAB
// ─────────────────────────────────────────────────────────────────────────────

class _FormTab extends StatefulWidget {
  final String type;
  final String userId;
  final String userEmail;
  final bool hasRating;
  final String title;
  final String subtitle;
  final String hint;
  final IconData icon;
  final Color accentColor;

  const _FormTab({
    required this.type,
    required this.userId,
    required this.userEmail,
    required this.hasRating,
    required this.title,
    required this.subtitle,
    required this.hint,
    required this.icon,
    required this.accentColor,
  });

  @override
  State<_FormTab> createState() => _FormTabState();
}

class _FormTabState extends State<_FormTab> {
  final _sb = Supabase.instance.client;
  final _messageController = TextEditingController();
  final _emailController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  int _rating = 0;
  bool _submitting = false;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _emailController.text = widget.userEmail;
  }

  @override
  void dispose() {
    _messageController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (widget.hasRating && _rating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please select a star rating'),
            behavior: SnackBarBehavior.floating),
      );
      return;
    }

    setState(() => _submitting = true);

    try {
      await _sb.from('support_tickets').insert({
        'user_id': widget.userId.isNotEmpty ? widget.userId : null,
        'type': widget.type,
        'rating': widget.hasRating ? _rating : null,
        'message': _messageController.text.trim(),
        'email': _emailController.text.trim(),
      });

      setState(() { _submitting = false; _submitted = true; });
    } catch (e) {
      setState(() => _submitting = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed to submit: $e'),
              behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;

    if (_submitted) return _SuccessView(
      accentColor: widget.accentColor,
      type: widget.type,
      onAnother: () => setState(() {
        _submitted = false;
        _messageController.clear();
        _rating = 0;
      }),
    );

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          16, 20, 16, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // Header
            Row(children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: widget.accentColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(widget.icon,
                    color: widget.accentColor, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.title,
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: c.textPrimary)),
                  const SizedBox(height: 2),
                  Text(widget.subtitle,
                      style: TextStyle(
                          fontSize: 13, color: c.textSecondary)),
                ],
              )),
            ]),

            const SizedBox(height: 24),

            // Star rating (feedback only)
            if (widget.hasRating) ...[
              Text('Your Rating',
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: c.textPrimary)),
              const SizedBox(height: 10),
              Row(
                children: List.generate(5, (i) {
                  final star = i + 1;
                  return GestureDetector(
                    onTap: () => setState(() => _rating = star),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 150),
                        child: Icon(
                          star <= _rating
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          key: ValueKey('$star-$_rating'),
                          color: star <= _rating
                              ? const Color(0xFFF9A825)
                              : c.textHint,
                          size: 38,
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 20),
            ],

            // Message
            Text('Message',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: c.textPrimary)),
            const SizedBox(height: 8),
            TextFormField(
              controller: _messageController,
              maxLines: 6,
              style: TextStyle(color: c.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: TextStyle(color: c.textHint, fontSize: 13),
                filled: true,
                fillColor: isDark ? c.cardBg : Colors.grey.shade50,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: c.divider),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: c.divider),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      BorderSide(color: cs.primary, width: 1.5),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.red),
                ),
                contentPadding: const EdgeInsets.all(14),
              ),
              validator: (v) => v == null || v.trim().length < 10
                  ? 'Please write at least 10 characters'
                  : null,
            ),

            const SizedBox(height: 16),

            // Email
            Text('Your Email (for follow-up)',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: c.textPrimary)),
            const SizedBox(height: 8),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              style: TextStyle(color: c.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'your@email.com',
                hintStyle: TextStyle(color: c.textHint, fontSize: 13),
                prefixIcon: Icon(Icons.email_outlined,
                    color: c.textSecondary, size: 20),
                filled: true,
                fillColor: isDark ? c.cardBg : Colors.grey.shade50,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: c.divider),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: c.divider),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      BorderSide(color: cs.primary, width: 1.5),
                ),
                contentPadding: const EdgeInsets.symmetric(
                    vertical: 14, horizontal: 14),
              ),
              validator: (v) =>
                  v != null && v.isNotEmpty && !v.contains('@')
                      ? 'Enter a valid email'
                      : null,
            ),

            const SizedBox(height: 28),

            // Submit
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _submitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.accentColor,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 22, height: 22,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : const Text('Submit',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SUCCESS VIEW
// ─────────────────────────────────────────────────────────────────────────────

class _SuccessView extends StatelessWidget {
  final Color accentColor;
  final String type;
  final VoidCallback onAnother;

  const _SuccessView({
    required this.accentColor,
    required this.type,
    required this.onAnother,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final cs = Theme.of(context).colorScheme;

    final Map<String, String> messages = {
      'feedback': "Thank you for your feedback! 🌟\nYour input helps us make AccelLearn better for everyone.",
      'bug': "Bug report received! 🐛\nOur team will investigate and work on a fix. We may reach out via email if we need more details.",
      'feature': "Feature request submitted! 💡\nWe read every suggestion. If your idea gets implemented, we'll let you know!",
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80, height: 80,
              decoration: BoxDecoration(
                color: accentColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(Icons.check_circle_outline,
                  color: accentColor, size: 44),
            ),
            const SizedBox(height: 20),
            Text('Submitted!',
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: c.textPrimary)),
            const SizedBox(height: 12),
            Text(
              messages[type] ?? 'Thank you for your submission!',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14,
                  color: c.textSecondary,
                  height: 1.6),
            ),
            const SizedBox(height: 32),
            OutlinedButton(
              onPressed: onAnother,
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: cs.primary),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(
                    horizontal: 28, vertical: 12),
              ),
              child: Text('Submit Another',
                  style: TextStyle(
                      color: cs.primary, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}