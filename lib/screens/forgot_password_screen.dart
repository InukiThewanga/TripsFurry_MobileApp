import 'package:email_validator/email_validator.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
// import 'package:furry_cab/Screens/login_screen.dart';
// import 'package:furry_cab/global/global.dart';
import 'package:furry_trips_test/global/global.dart';
import 'package:furry_trips_test/screens/login_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final emailTextEditingController = TextEditingController();
  final bool _passwordVisible = false;
  final _formKey = GlobalKey<FormState>();

  void _submit() {
    firebaseAuth
        .sendPasswordResetEmail(email: emailTextEditingController.text.trim())
        .then((value) {
          Fluttertoast.showToast(
            msg:
                "We've sent you a paw-some email to recover your password! 🐾 Please check your inbox.",
          );
        })
        .onError((error, stackTrace) {
          Fluttertoast.showToast(
            msg: "Oops! Something went wrong 😿\n${error.toString()}",
          );
        });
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
                        backgroundColor: Color(0xFFEAD9C3), // Soft border
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),
                const Text(
                  'Forgot Password? 🐾',
                  style: TextStyle(
                    color: Color(0xFF5D3A00), // Boho Deep Brown
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Georgia',
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'No worries! We\'ll help you get back to your pet adventures',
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
                            "Reset Password link",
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
                            const Text(
                              'Already have an account',
                              style: TextStyle(
                                color: Colors.brown,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(width: 5),
                            GestureDetector(
                              onTap: () {
                                // TODO: Navigate to Registration Screen
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (c) => LoginScreen(),
                                  ),
                                );
                              },
                              child: const Text(
                                'Login',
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
}

Widget _buildTextField({
  required TextEditingController controller,
  required String hint,
  required IconData icon,
  String? Function(String?)? validator,
}) {
  return TextFormField(
    controller: controller,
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
