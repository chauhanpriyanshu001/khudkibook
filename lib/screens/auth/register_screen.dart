import 'package:flutter/material.dart';
import 'package:khudkibook/services/auth_service.dart';
import 'package:khudkibook/utils/routes.dart';
import 'package:khudkibook/widgets/app_logo.dart';
import 'package:velocity_x/velocity_x.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _submitting = false;
  final AuthService _authService = AuthService();

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) return;

    _submitting = true;
    setState(() {});

    final error = await _authService.register(
      email: _emailController.text.trim(),
      password: _passwordController.text,
      username: _usernameController.text.trim(),
    );

    if (!mounted) return;

    if (error != null) {
      _submitting = false;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(child: Text(error)),
            ],
          ),
          backgroundColor: Colors.red.shade600,
        ),
      );
      return;
    }

    _submitting = false;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white),
            SizedBox(width: 10),
            Expanded(
              child: Text('Account created! Please verify your email.'),
            ),
          ],
        ),
        backgroundColor: Colors.green,
      ),
    );
    Navigator.pushNamedAndRemoveUntil(
      context,
      MyRoutes.authRoute,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = context.primaryColor;
    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Hero(
                  tag: 'hello',
                  child: AppLogo(size: 96),
                ),
                const SizedBox(height: 20),
                'Create your account'
                    .text
                    .xl3
                    .bold
                    .center
                    .color(primary)
                    .make(),
                const SizedBox(height: 6),
                'Join thousands of students sharing GTU study material'
                    .text
                    .sm
                    .center
                    .color(primary.withValues(alpha: 0.6))
                    .make(),
                const SizedBox(height: 32),
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      _AuthField(
                        controller: _usernameController,
                        icon: Icons.person_rounded,
                        label: 'Username',
                        textInputAction: TextInputAction.next,
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Enter a username';
                          if (v.length < 3) return 'Username too short';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      _AuthField(
                        controller: _emailController,
                        icon: Icons.mail_rounded,
                        label: 'Email',
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Enter your email';
                          if (!v.contains('@')) return 'Enter a valid email';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      _AuthField(
                        controller: _passwordController,
                        icon: Icons.lock_rounded,
                        label: 'Password',
                        obscure: _obscurePassword,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                            color: primary.withValues(alpha: 0.5),
                          ),
                          onPressed: () =>
                              setState(() => _obscurePassword = !_obscurePassword),
                        ),
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _register(),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Enter a password';
                          if (v.length < 6) return 'Password must be 6+ characters';
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          onPressed: _submitting ? null : _register,
                          style: ElevatedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: _submitting
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.person_add_alt_1_rounded),
                                    const SizedBox(width: 8),
                                    'Create Account'.text.xl.make(),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    'Already have an account?'
                        .text
                        .color(primary.withValues(alpha: 0.6))
                        .make(),
                    TextButton(
                      onPressed: _submitting
                          ? null
                          : () =>
                              Navigator.pushReplacementNamed(context, '/login'),
                      child: 'Sign In'.text.bold.color(primary).make(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthField extends StatelessWidget {
  final TextEditingController controller;
  final IconData icon;
  final String label;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onSubmitted;
  final bool obscure;
  final Widget? suffixIcon;

  const _AuthField({
    required this.controller,
    required this.icon,
    required this.label,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.onSubmitted,
    this.obscure = false,
    this.suffixIcon,
  });

  @override
  Widget build(BuildContext context) {
    final primary = context.primaryColor;
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onFieldSubmitted: onSubmitted,
      style: TextStyle(color: primary, fontSize: 16),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: primary.withValues(alpha: 0.7)),
        prefixIcon: Icon(icon, color: primary.withValues(alpha: 0.6)),
        suffixIcon: suffixIcon,
        filled: true,
      ),
      validator: validator,
    );
  }
}