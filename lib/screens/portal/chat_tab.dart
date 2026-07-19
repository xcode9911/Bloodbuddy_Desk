import 'dart:async';
import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../../services/socket_service.dart';

class ChatTab extends StatefulWidget {
  const ChatTab({super.key, required this.userId});

  final String userId;

  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _contacts = [];
  Map<String, dynamic>? _selected;
  List<Map<String, dynamic>> _messages = [];
  final _messageController = TextEditingController();
  StreamSubscription<SocketEvent>? _socketSub;

  @override
  void initState() {
    super.initState();
    _loadContacts();
    _socketSub = SocketService.instance.events.listen((event) {
      if (event.name == 'newMessage' && _selected != null) {
        _loadMessages('${_selected!['id'] ?? _selected!['userId']}');
      }
    });
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadContacts() async {
    setState(() => _loading = true);
    try {
      final data = await ApiConfig.getChatContacts();
      final donors = List<Map<String, dynamic>>.from(data['donors'] ?? []);
      final gainers = List<Map<String, dynamic>>.from(data['gainers'] ?? []);
      if (mounted) {
        setState(() {
          _contacts = [...gainers, ...donors];
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMessages(String contactId) async {
    try {
      final messages = await ApiConfig.getChatMessages(contactId);
      if (mounted) setState(() => _messages = messages);
    } catch (_) {}
  }

  Future<void> _send() async {
    if (_selected == null) return;
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    final receiverId = '${_selected!['id'] ?? _selected!['userId']}';
    final senderName = _selected!['fullName']?.toString() ?? 'Organization';

    try {
      await ApiConfig.sendChatMessage(
        receiverId: receiverId,
        message: text,
      );
      SocketService.instance.emitPrivateMessage(
        receiverId: receiverId,
        message: text,
        senderId: widget.userId,
        senderName: senderName,
      );
      _messageController.clear();
      await _loadMessages(receiverId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 280,
          child: _loading
              ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _contacts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final c = _contacts[index];
                    final id = '${c['id'] ?? c['userId']}';
                    final selected =
                        '${_selected?['id'] ?? _selected?['userId']}' == id;
                    return ListTile(
                      selected: selected,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      title: Text(c['fullName'] ?? c['name'] ?? 'Contact'),
                      subtitle: Text(c['role']?.toString() ?? ''),
                      onTap: () {
                        setState(() => _selected = c);
                        _loadMessages(id);
                      },
                    );
                  },
                ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: _selected == null
              ? const Center(child: Text('Select a contact to start chatting'))
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _selected!['fullName'] ?? 'Contact',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final m = _messages[index];
                          final isMine =
                              '${m['senderId']}' == widget.userId;
                          return Align(
                            alignment: isMine
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: isMine
                                    ? AppColors.primary
                                    : AppColors.cardBackground,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                m['message'] ?? m['content'] ?? '',
                                style: TextStyle(
                                  color: isMine
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _messageController,
                              decoration: const InputDecoration(
                                hintText: 'Type a message...',
                                border: OutlineInputBorder(),
                              ),
                              onSubmitted: (_) => _send(),
                            ),
                          ),
                          const SizedBox(width: 10),
                          IconButton(
                            onPressed: _send,
                            icon: const Icon(Icons.send_rounded),
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
