import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '/widgets/chat_bottom_sheet.dart';

class FloatingChatButton extends StatefulWidget {
  final String tripId;
  final Map<String, dynamic> chatData;
  final bool isDriver;

  const FloatingChatButton({
    Key? key,
    required this.tripId,
    required this.chatData,
    required this.isDriver,
  }) : super(key: key);

  @override
  State<FloatingChatButton> createState() => _FloatingChatButtonState();
}

class _FloatingChatButtonState extends State<FloatingChatButton>
    with TickerProviderStateMixin {
  int _unreadCount = 0;
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _listenForUnreadMessages();
  }

  void _setupAnimations() {
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.elasticOut),
    );
  }

  void _listenForUnreadMessages() {
    FirebaseFirestore.instance
        .collection('trip_chats')
        .doc(widget.tripId)
        .collection('messages')
        .where('senderId', isNotEqualTo: FirebaseAuth.instance.currentUser?.uid)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .listen((snapshot) {
          if (mounted) {
            final newCount = snapshot.docs.length;
            if (newCount > _unreadCount) {
              _animationController.forward().then((_) {
                _animationController.reverse();
              });
            }
            setState(() {
              _unreadCount = newCount;
            });
          }
        });
  }

  void _openChat() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ChatBottomSheet(
        tripId: widget.tripId,
        chatData: widget.chatData,
        isDriver: widget.isDriver,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: Container(
            width: 65,
            height: 65,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        const Color(
                          0xFFD4A574,
                        ), // Warm golden brown (primary in dark)
                        const Color(0xFF8D6E63), // Warm brown accent
                      ]
                    : [
                        const Color(0xFFD4A574), // Warm golden brown
                        const Color(0xFFA52A2A), // Deep burgundy
                      ],
              ),
              borderRadius: BorderRadius.circular(35),
              boxShadow: [
                BoxShadow(
                  color: Theme.of(context).primaryColor.withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
                BoxShadow(
                  color: Theme.of(context).primaryColor.withOpacity(0.2),
                  blurRadius: 8,
                  offset: const Offset(-2, -2),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(35),
                onTap: _openChat,
                child: Stack(
                  children: [
                    // Chat icon with pet paw accent
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.pets, // Paw print icon for pet theme
                            color: isDark
                                ? const Color(0xFF1A1611)
                                : const Color(0xFFFFF5E1),
                            size: 18,
                          ),
                          const SizedBox(height: 2),
                          Icon(
                            Icons.chat_bubble_outline,
                            color: isDark
                                ? const Color(0xFF1A1611)
                                : const Color(0xFFFFF5E1),
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                    // Unread message badge
                    if (_unreadCount > 0)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF44336),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFFFF5E1),
                              width: 2,
                            ),
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 22,
                            minHeight: 22,
                          ),
                          child: Text(
                            _unreadCount > 99 ? '99+' : _unreadCount.toString(),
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
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }
}
