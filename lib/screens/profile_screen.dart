import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:furry_trips_test/global/global.dart';
import 'package:furry_trips_test/models/user_models.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final nameTextEditingController = TextEditingController();
  final phoneTextEditingController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  bool isLoading = false;
  bool isUpdating = false;
  bool isUploadingImage = false;
  String? profileImageUrl;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  @override
  void dispose() {
    nameTextEditingController.dispose();
    phoneTextEditingController.dispose();
    super.dispose();
  }

  Future<void> _loadUserProfile() async {
    if (firebaseAuth.currentUser == null) return;

    setState(() {
      isLoading = true;
    });

    try {
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(firebaseAuth.currentUser!.uid)
          .get();

      if (userDoc.exists && mounted) {
        userModelsCurrentInfo = UserModels.fromDocument(userDoc);
        nameTextEditingController.text = userModelsCurrentInfo?.name ?? '';
        phoneTextEditingController.text = userModelsCurrentInfo?.phone ?? '';

        // Load profile image URL
        final data = userDoc.data() as Map<String, dynamic>?;
        profileImageUrl = data?['profileImageUrl'];

        setState(() {});
      }
    } catch (e) {
      print("Error loading user profile: $e");
      if (mounted) {
        Fluttertoast.showToast(
          msg: "Error loading profile: $e",
          backgroundColor: Colors.red,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  Future<void> _updateUserField(String field, String value) async {
    if (firebaseAuth.currentUser == null) return;

    setState(() {
      isUpdating = true;
    });

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(firebaseAuth.currentUser!.uid)
          .update({field: value});

      // Update local user model
      if (field == 'name') {
        userModelsCurrentInfo?.name = value;
      } else if (field == 'phone') {
        userModelsCurrentInfo?.phone = value;
      }

      if (mounted) {
        Fluttertoast.showToast(
          msg: "Paw-file updated successfully! 🐾",
          backgroundColor: const Color(0xFF6F4E37),
          textColor: const Color(0xFFF5E6D3),
        );
      }
    } catch (e) {
      print("Error updating profile: $e");
      if (mounted) {
        Fluttertoast.showToast(
          msg: "Error updating profile: $e",
          backgroundColor: Colors.red,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          isUpdating = false;
        });
      }
    }
  }

  Future<void> showUpdateDialog(
    BuildContext context,
    String field,
    String currentValue,
  ) {
    final controller = field == 'name'
        ? nameTextEditingController
        : phoneTextEditingController;
    controller.text = currentValue;

    return showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFFF5E6D3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(25),
            side: BorderSide(
              color: const Color(0xFF6F4E37).withOpacity(0.3),
              width: 2,
            ),
          ),
          title: Text(
            "Update ${field == 'name' ? 'Pet Parent Name 🐾' : 'Contact Paws 📱'}",
            style: const TextStyle(
              color: Color(0xFF6F4E37),
              fontFamily: 'Georgia',
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: controller,
                  decoration: InputDecoration(
                    labelText: field == 'name'
                        ? 'Pet Parent Name 🐾'
                        : 'Contact Number 📱',
                    labelStyle: const TextStyle(
                      color: Color(0xFF6F4E37),
                      fontFamily: 'Georgia',
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(
                        color: const Color(0xFF6F4E37).withOpacity(0.3),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: const BorderSide(
                        color: Color(0xFF6F4E37),
                        width: 2,
                      ),
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF5E6D3),
                  ),
                  style: const TextStyle(
                    color: Color(0xFF6F4E37),
                    fontFamily: 'Georgia',
                  ),
                  keyboardType: field == 'phone'
                      ? TextInputType.phone
                      : TextInputType.text,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text(
                "Cancel",
                style: TextStyle(
                  color: Color(0xFF6F4E37),
                  fontFamily: 'Georgia',
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                if (controller.text.trim().isNotEmpty) {
                  Navigator.pop(context);
                  _updateUserField(field, controller.text.trim());
                } else {
                  Fluttertoast.showToast(
                    msg:
                        "Please enter a valid ${field == 'name' ? 'pet parent name' : 'contact number'} 🐾",
                    backgroundColor: const Color(0xFFB85C38),
                    textColor: const Color(0xFFF5E6D3),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6F4E37),
                foregroundColor: const Color(0xFFF5E6D3),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                elevation: 4,
              ),
              child: const Text(
                "Update 🐾",
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // Profile Picture Functionality
  Future<void> _selectProfilePicture() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (BuildContext context) {
        return Container(
          padding: const EdgeInsets.all(25),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFF5E6D3), // Cream
                Color(0xFFE8B4A0), // Light peach
              ],
            ),
            borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
            border: Border(top: BorderSide(color: Color(0xFF6F4E37), width: 2)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                "🐾 Choose Your Paw-trait Photo",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF6F4E37),
                  fontFamily: 'Georgia',
                ),
              ),
              const SizedBox(height: 25),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildImageSourceOption(
                    icon: Icons.camera_alt,
                    label: "Camera 📸",
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage(ImageSource.camera);
                    },
                  ),
                  _buildImageSourceOption(
                    icon: Icons.photo_library,
                    label: "Gallery 🖼️",
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage(ImageSource.gallery);
                    },
                  ),
                  if (profileImageUrl != null)
                    _buildImageSourceOption(
                      icon: Icons.delete,
                      label: "Remove 🗑️",
                      onTap: () {
                        Navigator.pop(context);
                        _removeProfilePicture();
                      },
                      color: const Color(
                        0xFFD32F2F,
                      ), // Bright red for better visibility
                    ),
                ],
              ),
              const SizedBox(height: 25),
            ],
          ),
        );
      },
    );
  }

  Widget _buildImageSourceOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? color,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: color != null
                    ? [color.withOpacity(0.8), color]
                    : [
                        const Color(0xFFCFAB8D), // Warm beige
                        const Color(0xFFD29F80), // Peachy brown
                      ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: color ?? const Color(0xFF6F4E37),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: (color ?? const Color(0xFF6F4E37)).withOpacity(0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(
              icon,
              size: 32,
              color: color != null
                  ? const Color(
                      0xFFF5E6D3,
                    ) // Light cream for contrast when color is specified
                  : const Color(0xFF6F4E37), // Coffee brown for default
            ),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: color != null
                  ? color // Use the same color for text when specified
                  : const Color(0xFF6F4E37), // Coffee brown for default
              fontWeight: FontWeight.w600,
              fontFamily: 'Georgia',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (pickedFile != null) {
        await _uploadProfilePicture(File(pickedFile.path));
      }
    } catch (e) {
      print("Error picking image: $e");
      if (mounted) {
        Fluttertoast.showToast(
          msg: "Error selecting image: $e",
          backgroundColor: Colors.red,
        );
      }
    }
  }

  Future<void> _uploadProfilePicture(File imageFile) async {
    if (firebaseAuth.currentUser == null) return;

    setState(() {
      isUploadingImage = true;
    });

    try {
      // Create a unique filename
      String fileName =
          'profile_${firebaseAuth.currentUser!.uid}_${DateTime.now().millisecondsSinceEpoch}.jpg';

      // Upload to Firebase Storage
      Reference storageRef = FirebaseStorage.instance
          .ref()
          .child('profile_pictures')
          .child(fileName);

      UploadTask uploadTask = storageRef.putFile(imageFile);
      TaskSnapshot snapshot = await uploadTask;

      // Get download URL
      String downloadUrl = await snapshot.ref.getDownloadURL();

      // Update user document with new profile image URL
      await FirebaseFirestore.instance
          .collection('users')
          .doc(firebaseAuth.currentUser!.uid)
          .update({'profileImageUrl': downloadUrl});

      // Update local state
      setState(() {
        profileImageUrl = downloadUrl;
      });

      if (mounted) {
        Fluttertoast.showToast(
          msg: "Paw-trait photo updated! 📸🐾",
          backgroundColor: const Color(0xFF6F4E37),
          textColor: const Color(0xFFF5E6D3),
        );
      }
    } catch (e) {
      print("Error uploading profile picture: $e");
      if (mounted) {
        Fluttertoast.showToast(
          msg: "Error uploading image: $e",
          backgroundColor: Colors.red,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          isUploadingImage = false;
        });
      }
    }
  }

  Future<void> _removeProfilePicture() async {
    if (firebaseAuth.currentUser == null || profileImageUrl == null) return;

    setState(() {
      isUploadingImage = true;
    });

    try {
      // Delete from Firebase Storage
      if (profileImageUrl!.contains('firebase')) {
        Reference storageRef = FirebaseStorage.instance.refFromURL(
          profileImageUrl!,
        );
        await storageRef.delete();
      }

      // Remove from user document
      await FirebaseFirestore.instance
          .collection('users')
          .doc(firebaseAuth.currentUser!.uid)
          .update({'profileImageUrl': FieldValue.delete()});

      // Update local state
      setState(() {
        profileImageUrl = null;
      });

      if (mounted) {
        Fluttertoast.showToast(
          msg: "Paw-trait photo removed! 🗑️🐾",
          backgroundColor: const Color(0xFF6F4E37),
          textColor: const Color(0xFFF5E6D3),
        );
      }
    } catch (e) {
      print("Error removing profile picture: $e");
      if (mounted) {
        Fluttertoast.showToast(
          msg: "Error removing image: $e",
          backgroundColor: Colors.red,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          isUploadingImage = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF1F8E9),
        appBar: AppBar(
          title: const Text(
            "Profile",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: const Color(0xFF2E7D32),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: const Center(
          child: CircularProgressIndicator(color: Color(0xFF2E7D32)),
        ),
      );
    }

    if (userModelsCurrentInfo == null) {
      return Scaffold(
        backgroundColor: const Color(0xFFF1F8E9),
        appBar: AppBar(
          title: const Text(
            "Profile",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: const Color(0xFF2E7D32),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 60, color: Colors.red),
              const SizedBox(height: 16),
              const Text(
                "Unable to load profile",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadUserProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E7D32),
                ),
                child: const Text(
                  "Retry",
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF5E6D3), // Warm cream background
        appBar: AppBar(
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFCFAB8D), // Warm beige
                  Color(0xFFD29F80), // Peachy brown
                ],
              ),
            ),
          ),
          backgroundColor: Colors.transparent,
          leading: IconButton(
            onPressed: () {
              Navigator.pop(context);
            },
            icon: const Icon(Icons.arrow_back_ios, color: Color(0xFF6F4E37)),
          ),
          title: const Text(
            "Paw-file 🐾",
            style: TextStyle(
              color: Color(0xFF6F4E37),
              fontWeight: FontWeight.bold,
              fontFamily: 'Georgia',
            ),
          ),
          centerTitle: true,
          elevation: 0,
        ),
        body: isUpdating
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(
                      color: Color(0xFF6F4E37),
                    ), // Coffee brown
                    SizedBox(height: 16),
                    Text(
                      "Updating your paw-file... 🐾",
                      style: TextStyle(
                        color: Color(0xFF6F4E37),
                        fontFamily: 'Georgia',
                      ),
                    ),
                  ],
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const SizedBox(height: 20),
                    // Profile Avatar
                    Stack(
                      children: [
                        Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFFCFAB8D), // Warm beige
                                Color(0xFFD6C0B3), // Light taupe
                              ],
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFF6F4E37),
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF6F4E37).withOpacity(0.3),
                                blurRadius: 15,
                                offset: const Offset(0, 8),
                              ),
                            ],
                            image: profileImageUrl != null
                                ? DecorationImage(
                                    image: NetworkImage(profileImageUrl!),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          child: profileImageUrl == null
                              ? const Icon(
                                  Icons.pets,
                                  color: Color(0xFF6F4E37),
                                  size: 50,
                                )
                              : null,
                        ),
                        if (isUploadingImage)
                          Container(
                            width: 120,
                            height: 120,
                            decoration: BoxDecoration(
                              color: const Color(0xFF6F4E37).withOpacity(0.7),
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: CircularProgressIndicator(
                                color: Color(0xFFF5E6D3),
                                strokeWidth: 3,
                              ),
                            ),
                          ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: isUploadingImage
                                ? null
                                : _selectProfilePicture,
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFFD29F80), // Peachy brown
                                    Color(0xFFB85C38), // Darker peach
                                  ],
                                ),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFFF5E6D3),
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(
                                      0xFF6F4E37,
                                    ).withOpacity(0.3),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.camera_alt,
                                color: Color(0xFFF5E6D3),
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 30),

                    // Profile Information Cards
                    _buildProfileCard(
                      title: "Pet Parent Name 🐾",
                      value: userModelsCurrentInfo!.name ?? "Not set",
                      icon: Icons.pets,
                      onEdit: () => showUpdateDialog(
                        context,
                        'name',
                        userModelsCurrentInfo!.name ?? '',
                      ),
                    ),
                    const SizedBox(height: 16),

                    _buildProfileCard(
                      title: "Contact Paws 📱",
                      value: userModelsCurrentInfo!.phone ?? "Not set",
                      icon: Icons.phone_outlined,
                      onEdit: () => showUpdateDialog(
                        context,
                        'phone',
                        userModelsCurrentInfo!.phone ?? '',
                      ),
                    ),
                    const SizedBox(height: 16),

                    _buildProfileCard(
                      title: "Email Address 📧",
                      value: userModelsCurrentInfo!.email ?? "Not set",
                      icon: Icons.email_outlined,
                      onEdit: null, // Email editing disabled for now
                    ),
                    const SizedBox(height: 16),

                    _buildProfileCard(
                      title: "Account Type 🏷️",
                      value:
                          "${(userModelsCurrentInfo!.role ?? "customer").toUpperCase()} 🐾",
                      icon: Icons.account_circle_outlined,
                      onEdit: null, // Role editing disabled
                    ),

                    const SizedBox(height: 40),

                    // Logout Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _showLogoutDialog,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          "Logout",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildProfileCard({
    required String title,
    required String value,
    required IconData icon,
    VoidCallback? onEdit,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF5E6D3), // Cream
            Color(0xFFE8B4A0), // Light peach
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF6F4E37).withOpacity(0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6F4E37).withOpacity(0.1),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFCFAB8D), // Warm beige
                  Color(0xFFD29F80), // Peachy brown
                ],
              ),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: const Color(0xFF6F4E37).withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Icon(icon, color: const Color(0xFF6F4E37), size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF6F4E37),
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Georgia',
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF6F4E37),
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Georgia',
                  ),
                ),
              ],
            ),
          ),
          if (onEdit != null)
            IconButton(
              onPressed: onEdit,
              icon: const Icon(Icons.edit, color: Color(0xFF6F4E37), size: 22),
            ),
        ],
      ),
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFFF5E6D3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(25),
            side: BorderSide(
              color: const Color(0xFF6F4E37).withOpacity(0.3),
              width: 2,
            ),
          ),
          title: const Text(
            "Say Goodbye? 🐾",
            style: TextStyle(
              color: Color(0xFF6F4E37),
              fontFamily: 'Georgia',
              fontWeight: FontWeight.bold,
            ),
          ),
          content: const Text(
            "Are you sure you want to logout from your furry adventure? 🚗🐕",
            style: TextStyle(color: Color(0xFF6F4E37), fontFamily: 'Georgia'),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text(
                "Stay 🏠",
                style: TextStyle(
                  color: Color(0xFF6F4E37),
                  fontFamily: 'Georgia',
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _logout();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFB85C38),
                foregroundColor: const Color(0xFFF5E6D3),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                elevation: 4,
              ),
              child: const Text(
                "Logout 👋",
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _logout() async {
    try {
      await firebaseAuth.signOut();
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
      }
    } catch (e) {
      print("Error during logout: $e");
      if (mounted) {
        Fluttertoast.showToast(
          msg: "Error logging out: $e",
          backgroundColor: Colors.red,
        );
      }
    }
  }
}
