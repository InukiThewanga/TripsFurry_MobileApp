import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fluttertoast/fluttertoast.dart';

class TripStatusUpdater {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // Trip Status Constants
  static const String STATUS_ACCEPTED = 'accepted';
  static const String STATUS_ARRIVING = 'arriving';
  static const String STATUS_ARRIVED = 'arrived';
  static const String STATUS_STARTED = 'started';
  static const String STATUS_COMPLETED = 'completed';
  static const String STATUS_CANCELLED = 'cancelled';

  static Future<bool> updateTripStatus({
    required String tripId,
    required String status,
    String? customMessage,
    Map<String, dynamic>? additionalData,
  }) async {
    try {
      User? user = _auth.currentUser;
      if (user == null) {
        _showErrorToast('Driver not authenticated');
        return false;
      }

      // Get driver info
      DocumentSnapshot driverDoc = await _firestore
          .collection('drivers')
          .doc(user.uid)
          .get();

      String driverName = 'Driver';
      if (driverDoc.exists) {
        driverName = driverDoc.get('name') ?? 'Driver';
      }

      // Update trip status
      Map<String, dynamic> updateData = {
        'status': status,
        'lastUpdated': FieldValue.serverTimestamp(),
        'driverId': user.uid,
        'driverName': driverName,
      };

      if (additionalData != null) {
        updateData.addAll(additionalData);
      }

      await _firestore.collection('trips').doc(tripId).update(updateData);

      // Send status update message to chat
      await _sendStatusUpdateMessage(
        tripId: tripId,
        status: status,
        driverName: driverName,
        customMessage: customMessage,
      );

      // Send push notification to customer (if you have push notification setup)
      await _sendPushNotificationToCustomer(tripId, status, driverName);

      _showSuccessToast(_getStatusUpdateMessage(status));
      return true;
    } catch (e) {
      print('Error updating trip status: $e');
      _showErrorToast('Failed to update trip status');
      return false;
    }
  }

  static Future<void> _sendStatusUpdateMessage({
    required String tripId,
    required String status,
    required String driverName,
    String? customMessage,
  }) async {
    try {
      String message = customMessage ?? _getStatusMessage(status);

      await _firestore
          .collection('trips')
          .doc(tripId)
          .collection('messages')
          .add({
            'senderId': _auth.currentUser?.uid,
            'senderName': driverName,
            'senderType': 'driver',
            'message': message,
            'timestamp': FieldValue.serverTimestamp(),
            'isRead': false,
            'isStatusUpdate': true,
            'status': status,
          });
    } catch (e) {
      print('Error sending status update message: $e');
    }
  }

  static Future<void> _sendPushNotificationToCustomer(
    String tripId,
    String status,
    String driverName,
  ) async {
    try {
      // Get trip data to find customer ID
      DocumentSnapshot tripDoc = await _firestore
          .collection('trips')
          .doc(tripId)
          .get();

      if (!tripDoc.exists) return;

      String customerId = tripDoc.get('customerId') ?? '';
      if (customerId.isEmpty) return;

      // Create notification record
      await _firestore.collection('notifications').add({
        'userId': customerId,
        'userType': 'customer',
        'title': 'Trip Update',
        'body': '${driverName}: ${_getStatusMessage(status)}',
        'type': 'trip_status',
        'tripId': tripId,
        'status': status,
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
      });

      // Here you would integrate with your push notification service
      // (Firebase Cloud Messaging, OneSignal, etc.)
    } catch (e) {
      print('Error sending push notification: $e');
    }
  }

  static String _getStatusMessage(String status) {
    switch (status) {
      case STATUS_ACCEPTED:
        return '🚗 Trip accepted! I\'m preparing to come to you.';
      case STATUS_ARRIVING:
        return '🛣️ I\'m on my way to pick you up!';
      case STATUS_ARRIVED:
        return '📍 I\'ve arrived at the pickup location.';
      case STATUS_STARTED:
        return '🐾 Trip started! We\'re on our way to the destination.';
      case STATUS_COMPLETED:
        return '✅ Trip completed successfully! Thank you for choosing our service.';
      case STATUS_CANCELLED:
        return '❌ Trip has been cancelled.';
      default:
        return '📱 Trip status updated.';
    }
  }

  static String _getStatusUpdateMessage(String status) {
    switch (status) {
      case STATUS_ACCEPTED:
        return 'Trip accepted';
      case STATUS_ARRIVING:
        return 'Status updated: Arriving';
      case STATUS_ARRIVED:
        return 'Status updated: Arrived';
      case STATUS_STARTED:
        return 'Trip started';
      case STATUS_COMPLETED:
        return 'Trip completed';
      case STATUS_CANCELLED:
        return 'Trip cancelled';
      default:
        return 'Status updated';
    }
  }

  static void _showSuccessToast(String message) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_SHORT,
      backgroundColor: const Color(0xFF4CAF50),
      textColor: Colors.white,
    );
  }

  static void _showErrorToast(String message) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_LONG,
      backgroundColor: Colors.red,
      textColor: Colors.white,
    );
  }
}

// Widget for easy status updating in the driver interface
class TripStatusUpdateWidget extends StatelessWidget {
  final String tripId;
  final String currentStatus;
  final VoidCallback? onStatusUpdated;

  const TripStatusUpdateWidget({
    Key? key,
    required this.tripId,
    required this.currentStatus,
    this.onStatusUpdated,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.update, color: const Color(0xFF2E7D32), size: 20),
              const SizedBox(width: 8),
              const Text(
                'Update Trip Status',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2E7D32),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildStatusButtons(context),
        ],
      ),
    );
  }

  Widget _buildStatusButtons(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _getAvailableStatusButtons(context),
    );
  }

  List<Widget> _getAvailableStatusButtons(BuildContext context) {
    List<Widget> buttons = [];

    switch (currentStatus) {
      case 'pending':
      case 'driver_assigned':
        buttons.add(
          _buildStatusButton(
            context,
            'Accept Trip',
            TripStatusUpdater.STATUS_ACCEPTED,
            Icons.check_circle,
            const Color(0xFF4CAF50),
          ),
        );
        break;

      case TripStatusUpdater.STATUS_ACCEPTED:
        buttons.add(
          _buildStatusButton(
            context,
            'On My Way',
            TripStatusUpdater.STATUS_ARRIVING,
            Icons.directions_car,
            const Color(0xFF2196F3),
          ),
        );
        break;

      case TripStatusUpdater.STATUS_ARRIVING:
        buttons.add(
          _buildStatusButton(
            context,
            'I\'ve Arrived',
            TripStatusUpdater.STATUS_ARRIVED,
            Icons.location_on,
            const Color(0xFFFF9800),
          ),
        );
        break;

      case TripStatusUpdater.STATUS_ARRIVED:
        buttons.add(
          _buildStatusButton(
            context,
            'Start Trip',
            TripStatusUpdater.STATUS_STARTED,
            Icons.play_arrow,
            const Color(0xFF9C27B0),
          ),
        );
        break;

      case TripStatusUpdater.STATUS_STARTED:
        buttons.add(
          _buildStatusButton(
            context,
            'Complete Trip',
            TripStatusUpdater.STATUS_COMPLETED,
            Icons.flag,
            const Color(0xFF4CAF50),
          ),
        );
        break;
    }

    // Always show cancel option (except if already completed)
    if (currentStatus != TripStatusUpdater.STATUS_COMPLETED &&
        currentStatus != TripStatusUpdater.STATUS_CANCELLED) {
      buttons.add(
        _buildStatusButton(
          context,
          'Cancel',
          TripStatusUpdater.STATUS_CANCELLED,
          Icons.cancel,
          Colors.red,
        ),
      );
    }

    return buttons;
  }

  Widget _buildStatusButton(
    BuildContext context,
    String label,
    String status,
    IconData icon,
    Color color,
  ) {
    return ElevatedButton.icon(
      onPressed: () => _updateStatus(context, status),
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }

  Future<void> _updateStatus(BuildContext context, String status) async {
    // Show confirmation for cancel action
    if (status == TripStatusUpdater.STATUS_CANCELLED) {
      bool? confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Cancel Trip'),
          content: const Text('Are you sure you want to cancel this trip?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text(
                'Yes, Cancel',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        ),
      );

      if (confirm != true) return;
    }

    bool success = await TripStatusUpdater.updateTripStatus(
      tripId: tripId,
      status: status,
    );

    if (success && onStatusUpdated != null) {
      onStatusUpdated!();
    }
  }
}
