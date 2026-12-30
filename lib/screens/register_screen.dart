import 'login_screen.dart' show LoginScreen;
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {

  final formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final studentIdController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmController = TextEditingController();

  bool hidePassword = true;
  bool hideConfirmPassword = true;

  static const plum = Color(0xFF43243F);
  static const berry = Color(0xFF803E63);
  static const ivory = Color(0xFFFBF8F5);
  static const blush = Color(0xFFF4E7ED);

  @override
  void dispose() {
    nameController.dispose();
    studentIdController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmController.dispose();
    super.dispose();
  }

  bool busy = false;
  String? sentTo;

  Future<Map<String, dynamic>> request(String action, Map<String,String> fields) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.postUrl(Uri.https('lablend.wasmer.app', '/', {'action': action}));
      req.followRedirects = false;
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(fields));
      final response = await req.close().timeout(const Duration(seconds: 30));
      final result = jsonDecode(await response.transform(utf8.decoder).join()
          .timeout(const Duration(seconds: 10))) as Map<String,dynamic>;
      if (response.statusCode >= 400 || !result.containsKey('message')) {
        throw StateError(result['message'] ?? 'Registration service unavailable.');
      }
      return result;
    } finally {
      client.close(force: true);
    }
  }

  Future<String?> prompt(String title, String label, int digits) {
    String entry = '';
    return showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: TextField(
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: digits,
          decoration: InputDecoration(labelText: label),
          onChanged: (value) => entry = value,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialog, entry), child: const Text('Continue')),
        ],
      ),
    );
  }

  Future<void> register({bool resend = false}) async {
    if (busy || !formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final email = emailController.text.trim().toLowerCase();
    final fields = {
      'email': email, 'name': nameController.text.trim(),
      'student_id': studentIdController.text.trim(), 'password': passwordController.text,
    };
    setState(() => busy = true);
    try {
      if (sentTo != email || resend) {
        final challenge = await request('challenge', {'email':email});
        if (!mounted) return;
        final answer = await prompt('Quick check', "${challenge['question']} = ?", 2);
        if (!mounted || answer == null) return;
        await request('send_code', {
          'email':email, 'answer':answer, 'proof':challenge['proof'], 'until':challenge['until'],
        });
        if (!mounted) return;
        setState(() => sentTo = email);
      }
      final code = await prompt('Check $email (including spam)', '6-digit code · valid 10 min', 6);
      if (!mounted || code == null) return;
      await request('register', {...fields,'code':code});
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder:(_)=>LoginScreen(registered:email)), (route)=>route.isFirst);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error is StateError ? error.message : 'Connection failed. Please try again.'),
      ));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  InputDecoration fieldDesign(
      String label,
      IconData icon, {
        Widget? suffix,
      }) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(
        color: Color(0xFF695B65),
      ),

      prefixIcon: Icon(
        icon,
        color: berry,
      ),

      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white,
      errorMaxLines: 3,

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: Color(0xFFAA95A3),
        ),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: berry,
          width: 2,
        ),
      ),
    );
  }

  Widget buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),

      decoration: BoxDecoration(
        color: plum,
        borderRadius: BorderRadius.circular(24),
      ),

      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          Icon(
            Icons.person_add_alt_1_outlined,
            color: blush,
            size: 38,
          ),

          SizedBox(height: 16),

          Text(
            'Create your account',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),

          SizedBox(height: 8),

          Text(
            'Join LabLend to reserve equipment and manage your loans.',
            style: TextStyle(
              fontSize: 15,
              color: blush,
              height: 1.4,
            ),
          ),

        ],
      ),
    );
  }

  Widget buildStudentDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [

        const Text(
          'Student information',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: plum,
          ),
        ),

        const SizedBox(height: 16),

        TextFormField(
          controller: nameController,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,

          decoration: fieldDesign(
            'Full name',
            Icons.person_outline,
          ),

          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Please enter your full name';
            }

            if (value.trim().length < 2) {
              return 'Please enter a valid name';
            }

            return null;
          },
        ),

        const SizedBox(height: 16),

        TextFormField(
          controller: studentIdController,
          textInputAction: TextInputAction.next,

          decoration: fieldDesign(
            'University student ID',
            Icons.badge_outlined,
          ),

          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Please enter your student ID';
            }

            return null;
          },
        ),

        const SizedBox(height: 16),

        TextFormField(
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autocorrect: false,

          decoration: fieldDesign(
            'Email address',
            Icons.email_outlined,
          ),

          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Please enter your email';
            }

            final emailPattern = RegExp(
              r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
            );

            if (!emailPattern.hasMatch(value.trim())) {
              return 'Please enter a valid email address';
            }

            return null;
          },
        ),

      ],
    );
  }

  Widget buildPasswordSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [

        const Text(
          'Account security',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: plum,
          ),
        ),

        const SizedBox(height: 16),

        TextFormField(
          controller: passwordController,
          obscureText: hidePassword,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,

          decoration: fieldDesign(
            'Password',
            Icons.lock_outline,

            suffix: IconButton(
              tooltip: hidePassword
                  ? 'Show password'
                  : 'Hide password',

              icon: Icon(
                hidePassword
                    ? Icons.visibility
                    : Icons.visibility_off,
                color: berry,
              ),

              onPressed: () {
                setState(() {
                  hidePassword = !hidePassword;
                });
              },
            ),
          ),

          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter a password';
            }

            if (value.length < 12) {
              return 'Use at least 12 characters';
            }

            return null;
          },
        ),

        const SizedBox(height: 16),

        TextFormField(
          controller: confirmController,
          obscureText: hideConfirmPassword,
          autocorrect: false,
          enableSuggestions: false,

          decoration: fieldDesign(
            'Confirm password',
            Icons.lock_reset_outlined,

            suffix: IconButton(
              tooltip: hideConfirmPassword
                  ? 'Show password'
                  : 'Hide password',

              icon: Icon(
                hideConfirmPassword
                    ? Icons.visibility
                    : Icons.visibility_off,
                color: berry,
              ),

              onPressed: () {
                setState(() {
                  hideConfirmPassword = !hideConfirmPassword;
                });
              },
            ),
          ),

          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please confirm your password';
            }

            if (value != passwordController.text) {
              return 'Passwords do not match';
            }

            return null;
          },
        ),

      ],
    );
  }

  Widget buildVerificationNotice() {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: blush,
        borderRadius: BorderRadius.circular(16),
      ),

      child: const Row(
        children: [

          Icon(
            Icons.mark_email_read_outlined,
            color: berry,
            size: 27,
          ),

          SizedBox(width: 12),

          Expanded(
            child: Text(
              'Your email must be verified before your account can be created.',
              style: TextStyle(
                color: plum,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ),

        ],
      ),
    );
  }

  Widget buildRegisterButton() {
    return ElevatedButton(
      onPressed: busy ? null : () => register(),

      style: ElevatedButton.styleFrom(
        backgroundColor: berry,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 54),
        elevation: 0,

        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),

      child: Text(
        busy ? 'Please wait…' : sentTo == null ? 'Continue to verification' : 'Continue registration',
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ivory,

      appBar: AppBar(
        backgroundColor: ivory,
        foregroundColor: plum,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        elevation: 0,

        title: const Text(
          'LabLend',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 500,
            ),

            child: Form(
              key: formKey,

              child: ListView(
                padding: const EdgeInsets.all(20),

                keyboardDismissBehavior:
                ScrollViewKeyboardDismissBehavior.onDrag,

                children: [

                  buildHeader(),

                  const SizedBox(height: 25),

                  buildStudentDetails(),

                  const SizedBox(height: 25),

                  buildPasswordSection(),

                  const SizedBox(height: 22),

                  buildVerificationNotice(),

                  const SizedBox(height: 20),

                  buildRegisterButton(),
                  if (sentTo != null)
                    TextButton(
                      onPressed: busy ? null : () => register(resend: true),
                      child: const Text('Request another code after 60 seconds'),
                    ),

                  const SizedBox(height: 12),

                  TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },

                    child: const Text(
                      'Back to previous screen',
                      style: TextStyle(
                        color: berry,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}