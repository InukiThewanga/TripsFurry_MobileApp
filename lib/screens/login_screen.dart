import 'package:email_validator/email_validator.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
// import 'package:furry_trips_test/auth_methods.dart';
import 'package:furry_trips_test/resources/auth_methods.dart';
// import 'package:furry_trips_test/screens/customer_home.dart';
import 'package:furry_trips_test/screens/driver.dart';
import 'package:furry_trips_test/screens/driver/driver_main_screen.dart';
// import 'package:furry_trips_test/screens/driver_home.dart';
import 'package:furry_trips_test/screens/forgot_password_screen.dart';
import 'package:furry_trips_test/screens/main_page.dart';
import 'package:furry_trips_test/screens/registration_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailTextEditingController = TextEditingController();
  final passwordTextEditingController = TextEditingController();
  bool _passwordVisible = false;
  bool _isLoading = false;

  final _formKey = GlobalKey<FormState>();
  final AuthMethods _authMethods = AuthMethods();

  void _submit() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);

      Map<String, dynamic> result = await _authMethods.loginUser(
        email: emailTextEditingController.text.trim(),
        password: passwordTextEditingController.text.trim(),
      );

      setState(() => _isLoading = false);

      if (result['status'] == "Success") {
        Fluttertoast.showToast(msg: "Welcome back, pet lover! 🐾");

        // Navigate based on role
        if (result['role'] == 'driver') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (c) => const DriverMainScreen()),
          );
        } else {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (c) => const MainPage()),
          );
        }
      } else {
        Fluttertoast.showToast(msg: "Error: ${result['status']}");
      }
    } else {
      Fluttertoast.showToast(msg: "Please fill all fields correctly");
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF4EFEA), // Soft Boho Beige
        body: ListView(
          children: [
            Column(
              children: [
                // Circular Pet Image with soft shadow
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
                      child: const CircleAvatar(
                        radius: 60,
                        backgroundColor: Color(
                          0xFFEAD9C3,
                        ), // Soft border as fallback
                        backgroundImage: NetworkImage(
                          'https://images.unsplash.com/photo-1561037404-61cd46aa615b',
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),
                const Text(
                  'Welcome Pet Lover! 🐾',
                  style: TextStyle(
                    color: Color(0xFF5D3A00), // Boho Deep Brown
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Georgia',
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Login to your furry adventure account',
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
                        const SizedBox(height: 12),
                        _buildTextField(
                          controller: emailTextEditingController,
                          hint: "Email Address",
                          icon: Icons.email_outlined,
                          validator: (text) {
                            if (text == null || text.isEmpty) {
                              return "Email can't be empty";
                            }
                            if (!EmailValidator.validate(text)) {
                              return "Enter a valid email";
                            }
                            return null;
                          },
                        ),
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
                            "Login to Furry Trips 🐕",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 15),
                        TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (c) => ForgotPasswordScreen(),
                              ),
                            );
                          },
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
                            const Text(
                              'Don\'t have an account?',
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
                                    builder: (c) => const RegistrationScreen(),
                                  ),
                                );
                              },
                              child: const Text(
                                'Sign Up',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: Colors.black87,
                                  fontWeight: FontWeight.bold,
                                  decoration: TextDecoration.underline,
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

  // ------------------ Helpers ------------------

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      style: const TextStyle(color: Colors.black),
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
      style: const TextStyle(color: Colors.black),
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
