import 'session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'register_screen.dart';

// Application colors
const plum = Color(0xFF43243F);
const berry = Color(0xFF803E63);
const ivory = Color(0xFFFBF8F5);
const blush = Color(0xFFF4E7ED);
const muted = Color(0xFF695B65);

// Shared page design
class LabPage extends StatelessWidget {
  final List<Widget> children;

  const LabPage({
    super.key,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.fromSeed(
      seedColor: berry,
    ).copyWith(
      primary: berry,
      onPrimary: Colors.white,
      surface: ivory,
      onSurface: plum,
    );

    return Theme(
      data: ThemeData(
        colorScheme: colors,
        scaffoldBackgroundColor: ivory,

        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: berry,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 52),

            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),

            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      ),

      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
        ),

        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 500,
                ),

                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    20, 20, 20, 28,
                  ),

                  keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,

                  children: children,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Display a temporary message
void showNotice(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.of(context);

  messenger.hideCurrentSnackBar();

  messenger.showSnackBar(
    SnackBar(
      backgroundColor: plum,

      content: Text(
        message,
        style: const TextStyle(
          color: Colors.white,
        ),
      ),

      behavior: SnackBarBehavior.floating,
    ),
  );
}

// Registration link used by welcome and login screens
class AccountLink extends StatelessWidget {
  const AccountLink({super.key});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const RegisterScreen(),
          ),
        );
      },

      child: const Text(
        'New to LabLend? Create an account',
        textAlign: TextAlign.center,

        style: TextStyle(
          color: berry,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  final String? registered;
  const LoginScreen({super.key,this.registered});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {

  final formKey = GlobalKey<FormState>();

  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool hidePassword = true;
  @override
  void initState(){
    super.initState();
    emailController.text=widget.registered ?? '';
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  // Check the email format
  String? checkEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Enter your email address.';
    }

    final emailPattern = RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    );

    if (!emailPattern.hasMatch(email)) {
      return 'Enter an address like student@example.com.';
    }

    return null;
  }

  // Check the password field
  String? checkPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Enter your password.';
    }

    return null;
  }

  bool busy = false;

  Future<void> signIn() async {
    if (busy || !formKey.currentState!.validate()) return;
    final email=emailController.text.trim().toLowerCase();
    final password=passwordController.text;
    setState(()=>busy=true);
    try {
      final challenge=await api('challenge',{'email':email});
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      String entry='';
      final answer=await showDialog<String>(context:context,builder:(dialog)=>AlertDialog(
        title:const Text('Quick check'),
        content:TextField(autofocus:true,keyboardType:TextInputType.number,
          inputFormatters:[FilteringTextInputFormatter.digitsOnly],maxLength:2,
          decoration:InputDecoration(labelText:"${challenge['question']} = ?"),
          onChanged:(v)=>entry=v),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(dialog),child:const Text('Cancel')),
          FilledButton(onPressed:()=>Navigator.pop(dialog,entry),child:const Text('Sign in')),
        ],
      ));
      if (!mounted || answer==null) return;
      final result=await api('login',{'email':email,'password':password,'answer':answer,
        'proof':challenge['proof'],'until':challenge['until']});
      if (!mounted) return;
      await vault.write(key:'session',value:result['token'] as String);
      if (!mounted) return;
      Navigator.of(context).popUntil((route)=>route.isFirst);
      signedIn.value++;
    } catch(e) {
      if(mounted) showNotice(context,e is StateError ? e.message : 'Could not sign in. Check your connection.');
    } finally {
      if(mounted) setState(()=>busy=false);
    }
  }

  // Shared design for input fields
  InputDecoration fieldStyle(
      String label,
      IconData icon, {
        Widget? action,
      }) {
    return InputDecoration(
      labelText: label,

      labelStyle: const TextStyle(
        color: muted,
      ),

      prefixIcon: Icon(
        icon,
        color: berry,
      ),

      suffixIcon: action,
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

  // Login introduction
  Widget buildHeader() {
    return Container(
      padding: const EdgeInsets.all(22),

      decoration: BoxDecoration(
        color: plum,
        borderRadius: BorderRadius.circular(24),
      ),

      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(
            Icons.inventory_2_outlined,
            size: 35,
            color: blush,
          ),

          SizedBox(height: 18),

          Text(
            'Welcome back',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),

          SizedBox(height: 6),

          Text(
            'Sign in to manage your lab equipment and loans.',

            style: TextStyle(
              color: blush,
              fontSize: 15,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildEmailField() {
    return TextFormField(
      controller: emailController,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autocorrect: false,

      decoration: fieldStyle(
        'Email address',
        Icons.mail_outline,
      ),

      validator: checkEmail,
    );
  }

  Widget buildPasswordField() {
    return TextFormField(
      controller: passwordController,
      obscureText: hidePassword,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: TextInputAction.done,

      onFieldSubmitted: (_) => signIn(),

      decoration: fieldStyle(
        'Password',
        Icons.lock_outline,

        action: IconButton(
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

      validator: checkPassword,
    );
  }

  Widget buildForgotPassword() {
    return Align(
      alignment: Alignment.centerRight,

      child: TextButton(
        onPressed: () {
          showNotice(
            context,
            'Password recovery is not connected yet.',
          );
        },

        child: const Text(
          'Forgot password?',

          style: TextStyle(
            color: berry,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget buildLoginForm() {
    return Form(
      key: formKey,

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          buildEmailField(),

          const SizedBox(height: 18),

          buildPasswordField(),

          buildForgotPassword(),

          const SizedBox(height: 12),

          FilledButton(
            onPressed: busy ? null : signIn,

            child: Text(
              busy ? 'Signing in…' : 'Sign In',
            ),
          ),

          const SizedBox(height: 8),

          const AccountLink(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LabPage(
      children: [
        const Row(
          children: [
            BackButton(
              color: plum,
            ),

            Text(
              'LabLend',

              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: plum,
              ),
            ),
          ],
        ),

        const SizedBox(height: 22),

        buildHeader(),

        const SizedBox(height: 28),

        if(widget.registered!=null) const Padding(padding:EdgeInsets.only(bottom:16),
          child:Text('Student account created. Sign in with your LabLend password.',style:TextStyle(color:berry))),
        buildLoginForm(),
      ],
    );
  }
}