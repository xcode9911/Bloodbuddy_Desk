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
  List<Map<String, dynamic>> _filteredContacts = [];
  Map<String, dynamic>? _selected;
  List<Map<String, dynamic>> _messages = [];
  final _messageController = TextEditingController();
  final _searchController = TextEditingController();
  StreamSubscription<SocketEvent>? _socketSub;

  @override
  void initState() {
    super.initState();
    _loadContacts();
    _socketSub = SocketService.instance.events.listen((event) {
      if (event.name == 'newMessage') {
        _loadContacts();
        if (_selected != null) {
          _loadMessages('${_selected!['id'] ?? _selected!['userId']}');
        }
      }
    });
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    _messageController.dispose();
    _searchController.dispose();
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
          _filter();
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

  void _filter() {
    final q = _searchController.text.trim().toLowerCase();
    setState(() {
      _filteredContacts = q.isEmpty
          ? _contacts
          : _contacts.where((c) {
              final name = (c['fullName'] ?? c['name'] ?? '').toString().toLowerCase();
              final role = (c['role'] ?? '').toString().toLowerCase();
              return name.contains(q) || role.contains(q);
            }).toList();
    });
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

  String _formatTime(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final dt = DateTime.tryParse(raw);
    if (dt == null) return '';
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildContactList(bool isWide) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16, isWide ? 16 : 0, 16, 12),
          child: TextField(
            controller: _searchController,
            onChanged: (_) => _filter(),
            decoration: InputDecoration(
              hintText: 'Search contacts...',
              filled: true,
              fillColor: AppColors.cardBackground,
              prefixIcon: Icon(Icons.search_rounded, size: 20, color: AppColors.textSecondary),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
              : _filteredContacts.isEmpty
                  ? Center(
                      child: Text(
                        _searchController.text.isNotEmpty ? 'No contacts found' : 'No contacts yet',
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: _filteredContacts.length,
                      itemBuilder: (context, index) {
                        final c = _filteredContacts[index];
                        final id = '${c['id'] ?? c['userId']}';
                        final selected =
                            '${_selected?['id'] ?? _selected?['userId']}' == id;
                        final name = c['fullName'] ?? c['name'] ?? 'Contact';
                        final role = c['role']?.toString() ?? 'User';

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                setState(() => _selected = c);
                                _loadMessages(id);
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppColors.primary.withValues(alpha: 0.08)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: (selected
                                                ? AppColors.primary
                                                : AppColors.textSecondary)
                                            .withValues(alpha: 0.12),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Center(
                                        child: Text(
                                          name.isNotEmpty
                                              ? name[0].toUpperCase()
                                              : '?',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                            color: selected
                                                ? AppColors.primary
                                                : AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            role,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: selected
                                                  ? AppColors.primary
                                                      .withValues(alpha: 0.8)
                                                  : AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildChatPane(bool isWide) {
    final name = _selected!['fullName'] ?? 'Contact';
    final role = _selected!['role']?.toString() ?? '';
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            border: Border(
              bottom: BorderSide(color: AppColors.background.withValues(alpha: 0.5)),
            ),
          ),
          child: Row(
            children: [
              if (!isWide)
                IconButton(
                  onPressed: () => setState(() => _selected = null),
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                  color: AppColors.textPrimary,
                  style: IconButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(36, 36),
                  ),
                ),
              if (!isWide) const SizedBox(width: 4),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (role.isNotEmpty)
                      Text(
                        role,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary.withValues(alpha: 0.8),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _messages.isEmpty
              ? const Center(
                  child: Text(
                    'No messages yet',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final m = _messages[index];
                    final isMine = '${m['senderId']}' == widget.userId;
                    final time = _formatTime(
                      m['createdAt']?.toString() ?? m['timestamp']?.toString(),
                    );
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: isMine
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.start,
                        children: [
                          Container(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.of(context).size.width * 0.55,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: isMine
                                  ? AppColors.primary
                                  : const Color(0xFF3E2C2C),
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(16),
                                topRight: const Radius.circular(16),
                                bottomLeft: isMine
                                    ? const Radius.circular(16)
                                    : const Radius.circular(2),
                                bottomRight: isMine
                                    ? const Radius.circular(2)
                                    : const Radius.circular(16),
                              ),
                            ),
                            child: Text(
                              m['message'] ?? m['content'] ?? '',
                              style: TextStyle(
                                fontSize: 14,
                                color:
                                    isMine ? Colors.white : AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (time.isNotEmpty)
                            Padding(
                              padding:
                                  const EdgeInsets.only(top: 2, left: 4, right: 4),
                              child: Text(
                                time,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textSecondary
                                      .withValues(alpha: 0.7),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            border: Border(
              top: BorderSide(color: AppColors.background.withValues(alpha: 0.5)),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _messageController,
                  decoration: InputDecoration(
                    hintText: 'Type a message...',
                    filled: true,
                    fillColor: AppColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    isDense: true,
                  ),
                  onSubmitted: (_) => _send(),
                  textInputAction: TextInputAction.send,
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 42,
                height: 42,
                child: ElevatedButton(
                  onPressed: _send,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Icon(Icons.send_rounded, size: 18),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 750;

        if (isWide) {
          return Padding(
            padding: const EdgeInsets.all(28),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.background),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 280,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.chat_rounded,
                                    color: AppColors.primary, size: 18),
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'Chats',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(child: _buildContactList(isWide)),
                      ],
                    ),
                  ),
                  Container(
                    width: 1,
                    color: AppColors.background,
                  ),
                  Expanded(
                    child: _selected == null
                        ? const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.chat_bubble_outline_rounded,
                                    size: 48, color: AppColors.textSecondary),
                                SizedBox(height: 12),
                                Text(
                                  'Select a contact to start chatting',
                                  style: TextStyle(
                                      color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          )
                        : _buildChatPane(isWide),
                  ),
                ],
              ),
            ),
          );
        } else {
          return Padding(
            padding: const EdgeInsets.all(28),
            child: _selected == null
                ? _buildContactList(isWide)
                : _buildChatPane(isWide),
          );
        }
      },
    );
  }
}
