import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:furry_trips_test/resources/auth_methods.dart';
import 'package:furry_trips_test/screens/login_screen.dart';
import 'package:intl_phone_field/intl_phone_field.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final nameTextEditingController = TextEditingController();
  final emailTextEditingController = TextEditingController();
  final phoneTextEditingController = TextEditingController();
  final passwordTextEditingController = TextEditingController();
  final confirmPasswordTextEditingController = TextEditingController();
  final vehicleModelController = TextEditingController();
  final vehicleColorController = TextEditingController();
  final vehicleNumberController = TextEditingController();

  bool _passwordVisible = false;
  String? _selectedRole = 'customer';
  String? _selectedVehicleType; // Will store 'car', 'bike', or 'tuk'

  final _formKey = GlobalKey<FormState>();
  final AuthMethods _authMethods = AuthMethods();

  void _submit() async {
    if (_formKey.currentState!.validate()) {
      if (passwordTextEditingController.text !=
          confirmPasswordTextEditingController.text) {
        Fluttertoast.showToast(msg: "Passwords do not match");
        return;
      }

      // Additional validation for drivers
      if (_selectedRole == 'driver' &&
          (vehicleModelController.text.isEmpty ||
              vehicleColorController.text.isEmpty ||
              vehicleNumberController.text.isEmpty ||
              _selectedVehicleType == null)) {
        Fluttertoast.showToast(msg: "Please fill all vehicle details");
        return;
      }

      String res = await _authMethods.signUpUser(
        email: emailTextEditingController.text.trim(),
        password: passwordTextEditingController.text.trim(),
        name: nameTextEditingController.text.trim(),
        number: phoneTextEditingController.text.trim(),
        role: _selectedRole!,
        vehicleModel: _selectedRole == 'driver'
            ? vehicleModelController.text.trim()
            : null,
        vehicleColor: _selectedRole == 'driver'
            ? vehicleColorController.text.trim()
            : null,
        vehicleNumber: _selectedRole == 'driver'
            ? vehicleNumberController.text.trim()
            : null,
        vehicleType: _selectedRole == 'driver' ? _selectedVehicleType : null,
      );

      if (res == "Success") {
        await Fluttertoast.showToast(msg: "Welcome to Furry Trips! 🐕");
        Navigator.push(
          context,
          MaterialPageRoute(builder: (c) => LoginScreen()),
        );
      } else {
        Fluttertoast.showToast(msg: "Error occurred: $res");
      }
    } else {
      Fluttertoast.showToast(msg: "Not all fields are valid");
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: const Color(0xFFF4EFEA),
        body: ListView(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 40),
                  child: Center(
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.brown.withOpacity(0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: CircleAvatar(
                        radius: 60,
                        backgroundColor: const Color(0xFFEAD9C3),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),
                Text(
                  'Welcome Pet Lover! 🐾',
                  style: TextStyle(
                    color: const Color(0xFF5D3A00),
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Georgia',
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Create your furry adventure account',
                  style: TextStyle(
                    color: Colors.brown[400],
                    fontSize: 16,
                    fontStyle: FontStyle.italic,
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 30, 20, 0),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        _buildTextField(
                          controller: nameTextEditingController,
                          hint: "Full Name",
                          icon: Icons.person_outline,
                          validator: (text) {
                            if (text == null || text.isEmpty) {
                              return "Name can't be empty";
                            }
                            if (text.length < 2) {
                              return "Enter a valid name";
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildTextField(
                          controller: emailTextEditingController,
                          hint: "Email Address",
                          icon: Icons.email_outlined,
                          validator: (text) {
                            if (text == null || text.isEmpty) {
                              return "Email can't be empty";
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        IntlPhoneField(
                          decoration: InputDecoration(
                            hintText: "Phone Number",
                            filled: true,
                            fillColor: const Color(0xFFE8DCC4),
                            prefixIcon: const Icon(
                              Icons.call,
                              color: Colors.brown,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(30),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          initialCountryCode: 'SL',
                          onChanged: (text) {
                            phoneTextEditingController.text =
                                text.completeNumber;
                          },
                        ),
                        const SizedBox(height: 12),
                        // Role Selection Dropdown
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8DCC4),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: DropdownButtonFormField<String>(
                            value: _selectedRole,
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              prefixIcon: const Icon(
                                Icons.person_outline,
                                color: Colors.brown,
                              ),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'customer',
                                child: Text('Customer'),
                              ),
                              DropdownMenuItem(
                                value: 'driver',
                                child: Text('Driver'),
                              ),
                            ],
                            onChanged: (value) {
                              setState(() {
                                _selectedRole = value;
                              });
                            },
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please select a role';
                              }
                              return null;
                            },
                          ),
                        ),

                        // Vehicle Information (only for drivers)
                        if (_selectedRole == 'driver') ...[
                          const SizedBox(height: 20),
                          Text(
                            'Vehicle Information',
                            style: TextStyle(
                              color: Colors.brown[800],
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildTextField(
                            controller: vehicleModelController,
                            hint: "Vehicle Model (e.g. Toyota Corolla)",
                            icon: Icons.directions_car,
                            validator: (text) {
                              if (_selectedRole == 'driver' && text!.isEmpty) {
                                return "Model is required";
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          _buildTextField(
                            controller: vehicleColorController,
                            hint: "Vehicle Color",
                            icon: Icons.color_lens,
                            validator: (text) {
                              if (_selectedRole == 'driver' && text!.isEmpty) {
                                return "Color is required";
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          _buildTextField(
                            controller: vehicleNumberController,
                            hint: "License Plate Number",
                            icon: Icons.confirmation_number,
                            validator: (text) {
                              if (_selectedRole == 'driver' && text!.isEmpty) {
                                return "Plate number is required";
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8DCC4),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: DropdownButtonFormField<String>(
                              value: _selectedVehicleType,
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                hintText: "Select Vehicle Type",
                                prefixIcon: const Icon(
                                  Icons.directions_car_filled,
                                  color: Colors.brown,
                                ),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'car',
                                  child: Text('Car'),
                                ),
                                DropdownMenuItem(
                                  value: 'bike',
                                  child: Text('Bike'),
                                ),
                                DropdownMenuItem(
                                  value: 'tuk',
                                  child: Text('Tuk Tuk'),
                                ),
                              ],
                              onChanged: (value) {
                                setState(() {
                                  _selectedVehicleType = value;
                                });
                              },
                              validator: (value) {
                                if (_selectedRole == 'driver' &&
                                    value == null) {
                                  return 'Please select vehicle type';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],

                        const SizedBox(height: 12),
                        _buildPasswordField(
                          controller: passwordTextEditingController,
                          hint: "Password",
                          visible: _passwordVisible,
                          toggle: () {
                            setState(() {
                              _passwordVisible = !_passwordVisible;
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildPasswordField(
                          controller: confirmPasswordTextEditingController,
                          hint: "Confirm Password",
                          visible: _passwordVisible,
                          toggle: () {
                            setState(() {
                              _passwordVisible = !_passwordVisible;
                            });
                          },
                          validator: (text) {
                            if (text != passwordTextEditingController.text) {
                              return "Passwords do not match";
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 25),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: const Color(0xFFB46B3F),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                            minimumSize: const Size(double.infinity, 50),
                          ),
                          onPressed: _submit,
                          child: const Text(
                            "Join Furry Trips 🐾",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 15),
                        TextButton(
                          onPressed: () {},
                          child: Text(
                            "Forgot Password?",
                            style: TextStyle(
                              color: Colors.brown[600],
                              fontStyle: FontStyle.italic,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Have an account?',
                              style: TextStyle(
                                color: Colors.brown,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(width: 5),
                            GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (c) => const LoginScreen(),
                                  ),
                                );
                              },
                              child: Text(
                                'Sign In',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      inputFormatters: [LengthLimitingTextInputFormatter(50)],
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.brown),
        filled: true,
        fillColor: const Color(0xFFE8DCC4),
        prefixIcon: Icon(icon, color: Colors.brown),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide.none,
        ),
      ),
      validator: validator,
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String hint,
    required bool visible,
    required VoidCallback toggle,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: !visible,
      inputFormatters: [LengthLimitingTextInputFormatter(50)],
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.brown),
        filled: true,
        fillColor: const Color(0xFFE8DCC4),
        prefixIcon: const Icon(Icons.lock, color: Colors.brown),
        suffixIcon: IconButton(
          icon: Icon(
            visible ? Icons.visibility : Icons.visibility_off,
            color: Colors.brown,
          ),
          onPressed: toggle,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide.none,
        ),
      ),
      validator:
          validator ??
          (text) {
            if (text == null || text.isEmpty) {
              return "Password can't be empty";
            }
            if (text.length < 6) {
              return "Password must be at least 6 characters";
            }
            return null;
          },
    );
  }
}
