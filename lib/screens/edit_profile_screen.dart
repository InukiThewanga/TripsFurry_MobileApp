import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:fluttertoast/fluttertoast.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({Key? key}) : super(key: key);

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _bioController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _vehicleModelController = TextEditingController();
  final _vehicleColorController = TextEditingController();
  final _vehicleNumberController = TextEditingController();

  File? _selectedImage;
  String? _currentProfileImageUrl;
  String? _selectedVehicleType;
  String? _userRole;
  bool _isLoading = false;
  bool _isUploading = false;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadCurrentProfile();
  }

  Future<void> _loadCurrentProfile() async {
    setState(() => _isLoading = true);

    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // Try to load from drivers collection first, then fallback to users
        DocumentSnapshot driverDoc = await FirebaseFirestore.instance
            .collection('drivers')
            .doc(user.uid)
            .get();

        Map<String, dynamic>? data;

        if (driverDoc.exists) {
          data = driverDoc.data() as Map<String, dynamic>;
        } else {
          // Fallback to users collection
          DocumentSnapshot userDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get();

          if (userDoc.exists) {
            data = userDoc.data() as Map<String, dynamic>;
          }
        }

        if (data != null) {
          setState(() {
            _nameController.text = data!['name'] ?? '';
            _bioController.text = data['bio'] ?? '';
            _phoneController.text = data['phone'] ?? data['number'] ?? '';
            _emailController.text = user.email ?? '';
            _currentProfileImageUrl = data['profileImageUrl'];
            _userRole = data['role'];

            // Load vehicle information if user is a driver
            if (data['role'] == 'driver') {
              _vehicleModelController.text = data['vehicleModel'] ?? '';
              _vehicleColorController.text = data['vehicleColor'] ?? '';
              _vehicleNumberController.text = data['vehicleNumber'] ?? '';
              _selectedVehicleType = data['vehicleType'];
            }
          });
        }
      }
    } catch (e) {
      print('Error loading profile: $e');
      _showErrorToast('Failed to load profile data');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImage() async {
    try {
      showModalBottomSheet(
        context: context,
        backgroundColor: Color(0xFFFFF5E1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (context) => Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Select Profile Picture',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF825A3D),
                  fontFamily: 'Times New Roman',
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildImageSourceButton(
                    icon: Icons.camera_alt,
                    label: 'Camera',
                    onTap: () => _selectImage(ImageSource.camera),
                  ),
                  _buildImageSourceButton(
                    icon: Icons.photo_library,
                    label: 'Gallery',
                    onTap: () => _selectImage(ImageSource.gallery),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Color(0xFFFFF5E1),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Color(0xFFB77B57).withOpacity(0.3)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0xFF825A3D).withOpacity(0.1),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  '💡 Simulator Tip: Gallery can access Mac Photos & Files!\nYou can also drag images directly into the simulator.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF825A3D),
                    fontWeight: FontWeight.w500,
                    fontFamily: 'Times New Roman',
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      );
    } catch (e) {
      print('Error opening image picker: $e');
      _showTroubleshootingDialog();
    }
  }

  Widget _buildImageSourceButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Color(0xFFB77B57).withOpacity(0.1),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Color(0xFFB77B57)),
          boxShadow: [
            BoxShadow(
              color: Color(0xFF825A3D).withOpacity(0.2),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, size: 40, color: Color(0xFFB77B57)),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                color: Color(0xFF825A3D),
                fontWeight: FontWeight.w600,
                fontFamily: 'Times New Roman',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectImage(ImageSource source) async {
    Navigator.pop(context); // Close bottom sheet

    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (pickedFile != null) {
        setState(() {
          _selectedImage = File(pickedFile.path);
        });
        _showSuccessToast('Image selected successfully!');
      }
    } catch (e) {
      print('Error picking image: $e');
      _showTroubleshootingDialog();
    }
  }

  Future<String?> _uploadProfileImage() async {
    if (_selectedImage == null) return _currentProfileImageUrl;

    setState(() => _isUploading = true);

    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('User not authenticated');

      // Create a unique filename
      String fileName =
          'profile_${user.uid}_${DateTime.now().millisecondsSinceEpoch}.jpg';

      // Upload to Firebase Storage
      Reference storageRef = FirebaseStorage.instance
          .ref()
          .child('profile_images')
          .child(fileName);

      UploadTask uploadTask = storageRef.putFile(_selectedImage!);

      // Show upload progress
      uploadTask.snapshotEvents.listen((TaskSnapshot snapshot) {
        double progress = snapshot.bytesTransferred / snapshot.totalBytes;
        print('Upload progress: ${(progress * 100).toStringAsFixed(2)}%');
      });

      TaskSnapshot snapshot = await uploadTask;
      String downloadUrl = await snapshot.ref.getDownloadURL();

      return downloadUrl;
    } catch (e) {
      print('Error uploading image: $e');
      _showErrorToast('Failed to upload image. Please try again.');
      return null;
    } finally {
      setState(() => _isUploading = false);
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('User not authenticated');

      // Upload image if selected
      String? profileImageUrl = await _uploadProfileImage();

      // Prepare data to save
      Map<String, dynamic> profileData = {
        'name': _nameController.text.trim(),
        'bio': _bioController.text.trim(),
        'phone': _phoneController.text.trim(),
        'number': _phoneController.text
            .trim(), // Also save as 'number' for consistency
        'email': _emailController.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Add vehicle information if user is a driver
      if (_userRole == 'driver') {
        profileData.addAll({
          'vehicleModel': _vehicleModelController.text.trim(),
          'vehicleColor': _vehicleColorController.text.trim(),
          'vehicleNumber': _vehicleNumberController.text.trim(),
          'vehicleType': _selectedVehicleType,
          'role': 'driver', // Ensure role is preserved
        });
      }

      // Add profile image URL if available
      if (profileImageUrl != null) {
        profileData['profileImageUrl'] = profileImageUrl;
      }

      // Save to both collections for consistency
      await Future.wait([
        FirebaseFirestore.instance
            .collection('drivers')
            .doc(user.uid)
            .set(profileData, SetOptions(merge: true)),
        FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set(profileData, SetOptions(merge: true)),
      ]);

      _showSuccessToast('Profile updated successfully!');
      Navigator.pop(context, true); // Return true to indicate success
    } catch (e) {
      print('Error saving profile: $e');
      _showErrorToast('Failed to save profile. Please try again.');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showTroubleshootingDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Color(0xFFFFF5E1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Image Picker Issue',
          style: TextStyle(
            color: Color(0xFF825A3D),
            fontFamily: 'Times New Roman',
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Having trouble accessing camera or gallery?\n\n'
          '1. Make sure app has camera/photo permissions\n'
          '2. Try restarting the app\n'
          '3. Check if device has enough storage\n'
          '4. Try the other option (camera/gallery)',
          style: TextStyle(
            color: Color(0xFF825A3D),
            fontFamily: 'Times New Roman',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'OK',
              style: TextStyle(
                color: Color(0xFFB77B57),
                fontFamily: 'Times New Roman',
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSuccessToast(String message) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_SHORT,
      backgroundColor: Color(0xFFB77B57),
      textColor: Colors.white,
      fontSize: 16.0,
    );
  }

  void _showErrorToast(String message) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_LONG,
      backgroundColor: Color(0xFFC97C5D),
      textColor: Colors.white,
      fontSize: 16.0,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFFFF5E1),
      appBar: AppBar(
        title: Text(
          'Edit Profile',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontFamily: 'Times New Roman',
          ),
        ),
        backgroundColor: Color(0xFFB77B57),
        elevation: 5,
        shadowColor: Color(0xFF825A3D).withOpacity(0.3),
        iconTheme: IconThemeData(color: Colors.white),
        actions: [
          if (_isLoading)
            Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
            )
          else
            TextButton(
              onPressed: _saveProfile,
              child: Text(
                'Save',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  fontFamily: 'Times New Roman',
                ),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFB77B57)),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    // Profile Picture Section
                    _buildProfilePictureSection(),
                    const SizedBox(height: 30),

                    // Form Fields
                    _buildInputField(
                      controller: _nameController,
                      label: 'Full Name',
                      icon: Icons.person,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your full name';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    _buildInputField(
                      controller: _phoneController,
                      label: 'Phone Number',
                      icon: Icons.phone,
                      keyboardType: TextInputType.phone,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your phone number';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    _buildInputField(
                      controller: _emailController,
                      label: 'Email',
                      icon: Icons.email,
                      keyboardType: TextInputType.emailAddress,
                      enabled: false, // Email usually shouldn't be editable
                    ),
                    const SizedBox(height: 16),

                    _buildInputField(
                      controller: _bioController,
                      label: 'Bio',
                      icon: Icons.description,
                      maxLines: 3,
                      hintText:
                          'Tell riders about yourself, your experience, and what makes you a great driver!',
                    ),

                    // Vehicle Information Section (only for drivers)
                    if (_userRole == 'driver') ...[
                      const SizedBox(height: 30),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Color(0xFFFFF5E1),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Color(0xFFB77B57).withOpacity(0.3),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Color(0xFF825A3D).withOpacity(0.1),
                              blurRadius: 10,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.directions_car,
                                  color: Color(0xFFB77B57),
                                  size: 24,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Vehicle Information',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF825A3D),
                                    fontFamily: 'Times New Roman',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            _buildInputField(
                              controller: _vehicleModelController,
                              label: 'Vehicle Model',
                              icon: Icons.car_repair,
                              hintText: 'e.g., Toyota Corolla, Honda Civic',
                              validator: (value) {
                                if (_userRole == 'driver' &&
                                    (value == null || value.trim().isEmpty)) {
                                  return 'Please enter your vehicle model';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            _buildInputField(
                              controller: _vehicleColorController,
                              label: 'Vehicle Color',
                              icon: Icons.color_lens,
                              hintText: 'e.g., White, Black, Red',
                              validator: (value) {
                                if (_userRole == 'driver' &&
                                    (value == null || value.trim().isEmpty)) {
                                  return 'Please enter your vehicle color';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            _buildInputField(
                              controller: _vehicleNumberController,
                              label: 'License Plate',
                              icon: Icons.confirmation_number,
                              hintText: 'e.g., ABC-1234',
                              validator: (value) {
                                if (_userRole == 'driver' &&
                                    (value == null || value.trim().isEmpty)) {
                                  return 'Please enter your license plate number';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            _buildVehicleTypeDropdown(),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 30),

                    // Save Button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _saveProfile,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Color(0xFFB77B57),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          elevation: 5,
                          shadowColor: Color(0xFF825A3D).withOpacity(0.3),
                        ),
                        child: _isLoading
                            ? CircularProgressIndicator(color: Colors.white)
                            : Text(
                                'Save Changes',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  fontFamily: 'Times New Roman',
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

  Widget _buildProfilePictureSection() {
    return Center(
      child: Column(
        children: [
          Stack(
            children: [
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Color(0xFFB77B57), width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0xFF825A3D).withOpacity(0.3),
                      blurRadius: 15,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: _selectedImage != null
                      ? Image.file(
                          _selectedImage!,
                          fit: BoxFit.cover,
                          width: 120,
                          height: 120,
                        )
                      : _currentProfileImageUrl != null
                      ? Image.network(
                          _currentProfileImageUrl!,
                          fit: BoxFit.cover,
                          width: 120,
                          height: 120,
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Center(
                              child: CircularProgressIndicator(
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFFB77B57),
                                ),
                              ),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) {
                            return _buildDefaultAvatar();
                          },
                        )
                      : _buildDefaultAvatar(),
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: GestureDetector(
                  onTap: _pickImage,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Color(0xFFB77B57),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0xFF825A3D).withOpacity(0.3),
                          blurRadius: 8,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: _isUploading
                        ? const Padding(
                            padding: EdgeInsets.all(8),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : const Icon(
                            Icons.camera_alt,
                            color: Colors.white,
                            size: 20,
                          ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Tap camera icon to change photo',
            style: TextStyle(
              color: Color(0xFF825A3D),
              fontSize: 14,
              fontWeight: FontWeight.w500,
              fontFamily: 'Times New Roman',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDefaultAvatar() {
    return Container(
      width: 120,
      height: 120,
      decoration: BoxDecoration(
        color: Color(0xFFFFF5E1),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.person, size: 60, color: Color(0xFFB77B57)),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hintText,
    TextInputType? keyboardType,
    int maxLines = 1,
    bool enabled = true,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      enabled: enabled,
      validator: validator,
      style: TextStyle(
        color: enabled ? Color(0xFF825A3D) : Color(0xFF825A3D).withOpacity(0.5),
        fontFamily: 'Times New Roman',
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        prefixIcon: Icon(icon, color: Color(0xFFB77B57)),
        labelStyle: TextStyle(
          color: Color(0xFF825A3D),
          fontFamily: 'Times New Roman',
        ),
        hintStyle: TextStyle(
          color: Color(0xFF825A3D).withOpacity(0.5),
          fontFamily: 'Times New Roman',
        ),
        filled: true,
        fillColor: enabled ? Colors.white : Color(0xFFFFF5E1),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Color(0xFFB77B57).withOpacity(0.3)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Color(0xFFB77B57).withOpacity(0.3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Color(0xFFB77B57), width: 2),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Color(0xFF825A3D).withOpacity(0.2)),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.red),
        ),
      ),
    );
  }

  Widget _buildVehicleTypeDropdown() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Color(0xFFB77B57).withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF825A3D).withOpacity(0.1),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: DropdownButtonFormField<String>(
        value: _selectedVehicleType,
        decoration: InputDecoration(
          border: InputBorder.none,
          labelText: 'Vehicle Type',
          prefixIcon: Icon(
            Icons.directions_car_filled,
            color: Color(0xFFB77B57),
          ),
          labelStyle: TextStyle(
            color: Color(0xFF825A3D),
            fontFamily: 'Times New Roman',
          ),
        ),
        items: [
          DropdownMenuItem(
            value: 'car',
            child: Row(
              children: [
                Icon(Icons.directions_car, color: Color(0xFFB77B57)),
                SizedBox(width: 8),
                Text(
                  'Car',
                  style: TextStyle(
                    fontFamily: 'Times New Roman',
                    color: Color(0xFF825A3D),
                  ),
                ),
              ],
            ),
          ),
          DropdownMenuItem(
            value: 'bike',
            child: Row(
              children: [
                Icon(Icons.motorcycle, color: Color(0xFFB77B57)),
                SizedBox(width: 8),
                Text(
                  'Motorcycle',
                  style: TextStyle(
                    fontFamily: 'Times New Roman',
                    color: Color(0xFF825A3D),
                  ),
                ),
              ],
            ),
          ),
          DropdownMenuItem(
            value: 'tuk',
            child: Row(
              children: [
                Icon(Icons.local_taxi, color: Color(0xFFB77B57)),
                SizedBox(width: 8),
                Text(
                  'Tuk Tuk',
                  style: TextStyle(
                    fontFamily: 'Times New Roman',
                    color: Color(0xFF825A3D),
                  ),
                ),
              ],
            ),
          ),
        ],
        onChanged: (value) {
          setState(() {
            _selectedVehicleType = value;
          });
        },
        validator: (value) {
          if (_userRole == 'driver' && value == null) {
            return 'Please select your vehicle type';
          }
          return null;
        },
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _vehicleModelController.dispose();
    _vehicleColorController.dispose();
    _vehicleNumberController.dispose();
    super.dispose();
  }
}
