import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '/screens/chat_screen.dart';
import '/utils/trip_status_updater.dart';

class CustomerCommunicationWidget extends StatefulWidget {
  final String tripId;
  final Map<String, dynamic> tripData;

  const CustomerCommunicationWidget({
    Key? key,
    required this.tripId,
    required this.tripData,
  }) : super(key: key);

  @override
  State<CustomerCommunicationWidget> createState() =>
      _CustomerCommunicationWidgetState();
}

class _CustomerCommunicationWidgetState
    extends State<CustomerCommunicationWidget> {
  int _unreadMessages = 0;

  @override
  void initState() {
    super.initState();
    _listenForUnreadMessages();
  }

  void _listenForUnreadMessages() {
    FirebaseFirestore.instance
        .collection('trips')
        .doc(widget.tripId)
        .collection('messages')
        .where('senderId', isNotEqualTo: FirebaseAuth.instance.currentUser?.uid)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .listen((snapshot) {
          if (mounted) {
            setState(() {
              _unreadMessages = snapshot.docs.length;
            });
          }
        });
  }

  void _openChat() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          tripId: widget.tripId,
          customerId: widget.tripData['customerId'] ?? '',
          customerName: widget.tripData['customerName'] ?? 'Customer',
        ),
      ),
    );
  }

  void _showErrorMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    String customerName = widget.tripData['customerName'] ?? 'Customer';
    String customerPhone = widget.tripData['customerPhone'] ?? '';
    String status = widget.tripData['status'] ?? 'pending';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      margin: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            decoration: const BoxDecoration(
              color: Color(0xFF2E7D32),
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.person, color: Colors.white, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        customerName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (customerPhone.isNotEmpty)
                        Text(
                          customerPhone,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _getStatusDisplayText(status),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Communication Buttons
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pet Parent Communication 🐾',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2E7D32),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    // Chat Button
                    Expanded(
                      child: _buildCommunicationButton(
                        onTap: _openChat,
                        icon: Icons.chat,
                        label: 'Chat',
                        badgeCount: _unreadMessages,
                        color: const Color(0xFF2196F3),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Trip Status Update Section
          if (status != TripStatusUpdater.STATUS_COMPLETED &&
              status != TripStatusUpdater.STATUS_CANCELLED)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: TripStatusUpdateWidget(
                tripId: widget.tripId,
                currentStatus: status,
                onStatusUpdated: () {
                  // Refresh the parent widget or handle status update
                  if (mounted) {
                    setState(() {
                      // This will trigger a rebuild
                    });
                  }
                },
              ),
            ),

          // Quick Actions
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Quick Actions',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2E7D32),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildQuickActionChip(
                      'Send Location',
                      Icons.location_on,
                      () => _sendQuickUpdate(
                        '📍 I\'m sharing my current location with you',
                      ),
                    ),
                    _buildQuickActionChip(
                      'Traffic Update',
                      Icons.traffic,
                      () => _sendQuickUpdate(
                        '🚦 There\'s some traffic, I might be a few minutes late',
                      ),
                    ),
                    _buildQuickActionChip(
                      'Pet Ready?',
                      Icons.pets,
                      () => _sendQuickUpdate(
                        '🐾 Is your pet ready for the trip?',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommunicationButton({
    required VoidCallback onTap,
    required IconData icon,
    required String label,
    required Color color,
    int badgeCount = 0,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        child: Column(
          children: [
            Stack(
              children: [
                Icon(icon, color: color, size: 28),
                if (badgeCount > 0)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 20,
                        minHeight: 20,
                      ),
                      child: Text(
                        badgeCount > 99 ? '99+' : badgeCount.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionChip(
    String label,
    IconData icon,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF2E7D32).withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF2E7D32).withOpacity(0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: const Color(0xFF2E7D32)),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF2E7D32),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendQuickUpdate(String message) async {
    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      // Get driver name
      DocumentSnapshot driverDoc = await FirebaseFirestore.instance
          .collection('drivers')
          .doc(user.uid)
          .get();

      String driverName = 'Driver';
      if (driverDoc.exists) {
        driverName = driverDoc.get('name') ?? 'Driver';
      }

      // Send message
      await FirebaseFirestore.instance
          .collection('trips')
          .doc(widget.tripId)
          .collection('messages')
          .add({
            'senderId': user.uid,
            'senderName': driverName,
            'senderType': 'driver',
            'message': message,
            'timestamp': FieldValue.serverTimestamp(),
            'isRead': false,
            'isQuickMessage': true,
          });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Message sent to customer'),
          backgroundColor: const Color(0xFF4CAF50),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      print('Error sending quick update: $e');
      _showErrorMessage('Oops! Message failed to send 😿');
    }
  }

  String _getStatusDisplayText(String status) {
    switch (status) {
      case 'pending':
        return 'Pending';
      case 'driver_assigned':
        return 'Assigned';
      case TripStatusUpdater.STATUS_ACCEPTED:
        return 'Accepted';
      case TripStatusUpdater.STATUS_ARRIVING:
        return 'Arriving';
      case TripStatusUpdater.STATUS_ARRIVED:
        return 'Arrived';
      case TripStatusUpdater.STATUS_STARTED:
        return 'In Progress';
      case TripStatusUpdater.STATUS_COMPLETED:
        return 'Completed';
      case TripStatusUpdater.STATUS_CANCELLED:
        return 'Cancelled';
      default:
        return status.toUpperCase();
    }
  }
}
