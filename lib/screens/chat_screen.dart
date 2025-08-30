import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fluttertoast/fluttertoast.dart';

class ChatScreen extends StatefulWidget {
  final String tripId;
  final String customerId;
  final String customerName;

  const ChatScreen({
    Key? key,
    required this.tripId,
    required this.customerId,
    required this.customerName,
  }) : super(key: key);

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? _driverName;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDriverInfo();
    _markMessagesAsRead();
  }

  Future<void> _loadDriverInfo() async {
    try {
      User? user = _auth.currentUser;
      if (user != null) {
        DocumentSnapshot driverDoc = await _firestore
            .collection('drivers')
            .doc(user.uid)
            .get();

        if (driverDoc.exists) {
          setState(() {
            _driverName = driverDoc.get('name') ?? 'Driver';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      print('Error loading driver info: $e');
      setState(() {
        _driverName = 'Driver';
        _isLoading = false;
      });
    }
  }

  Future<void> _markMessagesAsRead() async {
    try {
      await _firestore
          .collection('trip_chats')
          .doc(widget.tripId)
          .collection('messages')
          .where('senderId', isNotEqualTo: _auth.currentUser?.uid)
          .where('isRead', isEqualTo: false)
          .get()
          .then((querySnapshot) {
            for (DocumentSnapshot doc in querySnapshot.docs) {
              doc.reference.update({'isRead': true});
            }
          });
    } catch (e) {
      print('Error marking messages as read: $e');
    }
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;

    try {
      String messageText = _messageController.text.trim();
      _messageController.clear();

      await _firestore
          .collection('trip_chats')
          .doc(widget.tripId)
          .collection('messages')
          .add({
            'senderId': _auth.currentUser?.uid,
            'senderName': _driverName ?? 'Driver',
            'senderType': 'driver',
            'message': messageText,
            'timestamp': FieldValue.serverTimestamp(),
            'isRead': false,
          });

      // Scroll to bottom after sending
      Future.delayed(const Duration(milliseconds: 100), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (e) {
      print('Error sending message: $e');
      _showErrorToast('Failed to send message');
    }
  }

  Future<void> _sendQuickMessage(String message) async {
    try {
      await _firestore
          .collection('trip_chats')
          .doc(widget.tripId)
          .collection('messages')
          .add({
            'senderId': _auth.currentUser?.uid,
            'senderName': _driverName ?? 'Driver',
            'senderType': 'driver',
            'message': message,
            'timestamp': FieldValue.serverTimestamp(),
            'isRead': false,
            'isQuickMessage': true,
          });
    } catch (e) {
      print('Error sending quick message: $e');
      _showErrorToast('Failed to send message');
    }
  }

  void _showQuickMessageOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Quick Messages',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2E7D32),
              ),
            ),
            const SizedBox(height: 16),
            _buildQuickMessageTile(
              '🚗 I\'m on my way!',
              'I\'m on my way to pick you up!',
            ),
            _buildQuickMessageTile(
              '📍 I\'ve arrived',
              'I\'ve arrived at the pickup location',
            ),
            _buildQuickMessageTile(
              '🛣️ Traffic delay',
              'There\'s some traffic, I might be a few minutes late',
            ),
            _buildQuickMessageTile(
              '🐾 Pet ready?',
              'Is your pet ready for the trip?',
            ),
            _buildQuickMessageTile(
              '✅ Trip completed',
              'Trip completed successfully! Thank you!',
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickMessageTile(String title, String message) {
    return ListTile(
      leading: Text(title.split(' ')[0], style: const TextStyle(fontSize: 20)),
      title: Text(
        title.substring(title.indexOf(' ') + 1),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      onTap: () {
        Navigator.pop(context);
        _sendQuickMessage(message);
      },
    );
  }

  void _showErrorToast(String message) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_SHORT,
      backgroundColor: Colors.red,
      textColor: Colors.white,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF1F8E9),
        appBar: AppBar(
          title: const Text('Loading...'),
          backgroundColor: const Color(0xFF2E7D32),
          foregroundColor: Colors.white,
        ),
        body: const Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF2E7D32)),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF1F8E9),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.customerName,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            const Text(
              'Pet Parent Chat 🐾',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF2E7D32),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            onPressed: _showQuickMessageOptions,
            icon: const Icon(Icons.message),
            tooltip: 'Quick Messages',
          ),
        ],
      ),
      body: Column(
        children: [
          // Messages List
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firestore
                  .collection('trip_chats')
                  .doc(widget.tripId)
                  .collection('messages')
                  .orderBy('timestamp', descending: false)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('Error loading messages'));
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFF2E7D32),
                      ),
                    ),
                  );
                }

                final messages = snapshot.data?.docs ?? [];

                if (messages.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat_outlined,
                          size: 64,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No messages yet',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Start a conversation with ${widget.customerName}',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                // Auto-scroll to bottom when new messages arrive
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scrollController.hasClients) {
                    _scrollController.animateTo(
                      _scrollController.position.maxScrollExtent,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    );
                  }
                });

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final messageData =
                        messages[index].data() as Map<String, dynamic>;
                    final isFromDriver = messageData['senderType'] == 'driver';
                    final timestamp = messageData['timestamp'] as Timestamp?;
                    final isQuickMessage =
                        messageData['isQuickMessage'] ?? false;

                    return _buildMessageBubble(
                      message: messageData['message'] ?? '',
                      isFromDriver: isFromDriver,
                      senderName: messageData['senderName'] ?? 'Unknown',
                      timestamp: timestamp,
                      isQuickMessage: isQuickMessage,
                    );
                  },
                );
              },
            ),
          ),

          // Message Input
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: InputDecoration(
                      hintText: 'Type a message...',
                      hintStyle: TextStyle(color: Colors.grey.shade500),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25),
                        borderSide: const BorderSide(
                          color: Color(0xFF2E7D32),
                          width: 2,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    maxLines: null,
                    textCapitalization: TextCapitalization.sentences,
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFF2E7D32),
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    onPressed: _sendMessage,
                    icon: const Icon(Icons.send, color: Colors.white),
                    padding: const EdgeInsets.all(12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble({
    required String message,
    required bool isFromDriver,
    required String senderName,
    Timestamp? timestamp,
    bool isQuickMessage = false,
  }) {
    final time = timestamp?.toDate();
    final timeString = time != null
        ? '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}'
        : '';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: isFromDriver
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          if (!isFromDriver) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: const Color(0xFF81C784),
              child: Text(
                widget.customerName.isNotEmpty
                    ? widget.customerName[0].toUpperCase()
                    : 'C',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              decoration: BoxDecoration(
                color: isFromDriver ? const Color(0xFF2E7D32) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: !isFromDriver
                    ? Border.all(color: Colors.grey.shade200)
                    : null,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isQuickMessage)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isFromDriver
                            ? Colors.white.withOpacity(0.2)
                            : const Color(0xFF2E7D32).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Quick Message',
                        style: TextStyle(
                          fontSize: 10,
                          color: isFromDriver
                              ? Colors.white70
                              : const Color(0xFF2E7D32),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (isQuickMessage) const SizedBox(height: 4),
                  Text(
                    message,
                    style: TextStyle(
                      color: isFromDriver ? Colors.white : Colors.black87,
                      fontSize: 15,
                    ),
                  ),
                  if (timeString.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      timeString,
                      style: TextStyle(
                        color: isFromDriver
                            ? Colors.white70
                            : Colors.grey.shade500,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (isFromDriver) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 16,
              backgroundColor: const Color(0xFF2E7D32),
              child: const Icon(Icons.drive_eta, color: Colors.white, size: 16),
            ),
          ],
        ],
      ),
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}
