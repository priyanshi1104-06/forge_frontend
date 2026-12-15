import 'package:flutter/material.dart';
import 'api_service.dart';
import 'theme.dart';

/// Chat with FORGE Coach. The coach knows your profile, recent workouts and PRs.
class CoachScreen extends StatefulWidget {
  const CoachScreen({Key? key}) : super(key: key);

  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends State<CoachScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>>? _messages;
  int? _remaining;
  bool _sending = false;

  static const _starters = [
    'What should I train today?',
    'How do I break my bench plateau?',
    'Rate my last week',
    'Give me a quick high-protein meal',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await ApiService.getCoachMessages();
    if (!mounted) return;
    if (r['success'] == true) {
      setState(() {
        _messages = List<Map<String, dynamic>>.from(
            (r['data']['messages'] as List).map((m) => Map<String, dynamic>.from(m)));
        _remaining = r['data']['remaining_today'];
      });
      _toBottom();
    } else {
      setState(() => _messages = []);
      Forge.snack(context, r['message'] ?? 'Could not load chat');
    }
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _sending) return;
    _input.clear();
    setState(() {
      _sending = true;
      _messages = [...?_messages, {'role': 'user', 'content': text, 'pending': true}];
    });
    _toBottom();
    final r = await ApiService.sendCoachMessage(text);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _messages!.removeLast();
      if (r['success'] == true) {
        _messages!.add(Map<String, dynamic>.from(r['data']['user_message']));
        _messages!.add(Map<String, dynamic>.from(r['data']['reply']));
        _remaining = r['data']['remaining_today'];
      } else {
        _input.text = text; // give the message back so it isn't lost
      }
    });
    if (r['success'] != true) Forge.snack(context, r['message'] ?? 'Coach is unavailable');
    _toBottom();
  }

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Forge.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Forge.border)),
        title: Text('CLEAR CHAT?', style: Forge.display(22)),
        content: Text('This deletes your whole conversation with the coach.', style: Forge.body(14, color: Forge.grey)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('CANCEL', style: Forge.display(16, color: Forge.grey))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('CLEAR', style: Forge.display(16, color: Forge.red))),
        ],
      ),
    );
    if (ok != true) return;
    final ok2 = await ApiService.clearCoachMessages();
    if (!mounted) return;
    if (ok2) {
      setState(() => _messages = []);
    } else {
      Forge.snack(context, 'Could not clear chat');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Forge.bg,
      body: SafeArea(
        child: Column(
          children: [
            ForgeTopBar(
              title: 'COACH',
              trailing: (_messages?.isNotEmpty ?? false)
                  ? IconButton(
                      tooltip: 'Clear chat',
                      icon: const Icon(Icons.delete_outline, color: Forge.grey),
                      onPressed: _sending ? null : _clear,
                    )
                  : null,
            ),
            Expanded(child: _body()),
            _composer(),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_messages == null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          Align(alignment: Alignment.centerLeft, child: Skeleton(height: 60, width: 240, radius: 14)),
          SizedBox(height: 12),
          Align(alignment: Alignment.centerRight, child: Skeleton(height: 40, width: 180, radius: 14)),
          SizedBox(height: 12),
          Align(alignment: Alignment.centerLeft, child: Skeleton(height: 80, width: 260, radius: 14)),
        ],
      );
    }
    if (_messages!.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        children: [
          const Icon(Icons.forum_outlined, color: Forge.grey, size: 40),
          const SizedBox(height: 12),
          Text('ASK YOUR COACH', textAlign: TextAlign.center, style: Forge.display(26)),
          const SizedBox(height: 6),
          Text('It knows your profile, your recent workouts and your PRs.',
              textAlign: TextAlign.center, style: Forge.body(13, color: Forge.grey)),
          const SizedBox(height: 24),
          for (final s in _starters)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ForgeCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                onTap: () => _send(s),
                child: Text(s, style: Forge.body(14)),
              ),
            ),
        ],
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      itemCount: _messages!.length + (_sending ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == _messages!.length) return const _Typing();
        final m = _messages![i];
        return _Bubble(text: '${m['content']}', mine: m['role'] == 'user', faded: m['pending'] == true);
      },
    );
  }

  Widget _composer() {
    final out = _remaining == 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: Forge.border))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_remaining != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6, left: 4),
              child: Text(out ? 'Daily limit reached. Back tomorrow!' : '$_remaining messages left today',
                  style: Forge.body(11, color: out ? Forge.flame : const Color(0xFF666666))),
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  enabled: !out,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 1000,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  style: Forge.body(15),
                  cursorColor: Forge.white,
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Ask anything about your training…',
                    hintStyle: Forge.body(14, color: const Color(0xFF666666)),
                    filled: true,
                    fillColor: Forge.field,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: _sending || out ? null : () => _send(),
                icon: Icon(Icons.arrow_upward_rounded, color: _sending || out ? const Color(0xFF555555) : Colors.black),
                style: IconButton.styleFrom(
                  backgroundColor: _sending || out ? Forge.field : Forge.white,
                  fixedSize: const Size(44, 44),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final String text;
  final bool mine;
  final bool faded;
  const _Bubble({required this.text, required this.mine, this.faded = false});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Opacity(
        opacity: faded ? 0.6 : 1,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: mine ? Forge.white : Forge.card,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(mine ? 16 : 4),
              bottomRight: Radius.circular(mine ? 4 : 16),
            ),
            border: mine ? null : Border.all(color: Forge.border),
          ),
          child: SelectableText(text, style: Forge.body(14.5, color: mine ? Colors.black : Forge.white, height: 1.4)),
        ),
      ),
    );
  }
}

class _Typing extends StatelessWidget {
  const _Typing();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: Skeleton(height: 38, width: 90, radius: 16),
      ),
    );
  }
}
