import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../config/api_config.dart';

class SocketEvent {
  const SocketEvent({required this.name, this.data});

  final String name;
  final dynamic data;
}

class SocketService {
  SocketService._();
  static final SocketService instance = SocketService._();

  io.Socket? _socket;
  final _controller = StreamController<SocketEvent>.broadcast();
  String? _userId;
  bool _connecting = false;

  Stream<SocketEvent> get events => _controller.stream;
  bool get isConnected => _socket?.connected ?? false;

  static const orgEvents = [
    'newBookingRequest',
    'bookingApproved',
    'bookingRejected',
    'newDonationOffer',
    'donationStatusUpdated',
    'newNotification',
    'paymentReceived',
    'inventoryUpdated',
    'newMessage',
    'newCampaign',
  ];

  void connect(String userId) {
    if (userId.isEmpty) return;
    _userId = userId;
    _connect();
  }

  void _connect() {
    if (_userId == null || _userId!.isEmpty || _connecting) return;

    disconnect(keepUserId: true);
    _connecting = true;

    _socket = io.io(
      ApiConfig.baseUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .enableForceNew()
          .enableReconnection()
          .setReconnectionAttempts(10)
          .setReconnectionDelay(2000)
          .build(),
    );

    for (final event in orgEvents) {
      _socket!.on(event, (data) {
        _controller.add(SocketEvent(name: event, data: data));
      });
    }

    _socket!.onConnect((_) {
      _connecting = false;
      _socket?.emit('join', _userId);
    });

    _socket!.onReconnect((_) {
      _socket?.emit('join', _userId);
    });

    _socket!.onConnectError((_) {
      _connecting = false;
    });

    _socket!.onDisconnect((_) {
      _connecting = false;
    });

    _socket!.connect();
  }

  void disconnect({bool keepUserId = false}) {
    _socket?.dispose();
    _socket = null;
    _connecting = false;
    if (!keepUserId) _userId = null;
  }

  void emitPrivateMessage({
    required String receiverId,
    required String message,
    required String senderId,
    required String senderName,
  }) {
    _socket?.emit('privateMessage', {
      'receiverId': receiverId,
      'message': message,
      'senderId': senderId,
      'senderName': senderName,
    });
  }
}
