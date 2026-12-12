import 'package:flutter/material.dart';

import 'package:khudkibook/screens/legal/legal_screen.dart';
import 'package:khudkibook/services/auth_service.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/utils/routes.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/app_logo.dart';
import 'package:khudkibook/widgets/paper_art.dart';
import 'package:khudkibook/widgets/ui.dart';

/// Sign in.
///
/// The old screen was a column of centred text on a flat canvas. It is now a
/// single card that sits on a brand-tinted canvas, with the product promise
/// ("every GTU paper, offline") stated before the form so a first-time user
/// knows what they are signing in for.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final AuthService _authService = AuthService();

  bool _obscurePassword = true;
  bool _submitting = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _submitting = true);

    final String? error = await _authService.login(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );

    if (!mounted) return;

    if (error != null) {
      setState(() => _submitting = false);
      showAppSnack(
        context,
        error,
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
      return;
    }

    setState(() => _submitting = false);
    Navigator.of(context).pushNamedAndRemoveUntil(
      MyRoutes.authRoute,
      (Route<dynamic> route) => false,
    );
  }

  Future<void> _resetPassword() async {
    final String email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      showAppSnack(
        context,
        'Enter your email first',
        icon: Icons.info_outline_rounded,
      );
      return;
    }
    try {
      await _authService.resetPassword(email);
      if (!mounted) return;
      showAppSnack(
        context,
        'Password reset email sent',
        icon: Icons.check_circle_outline_rounded,
        accent: AppColors.success,
      );
    } catch (e) {
      if (!mounted) return;
      showAppSnack(
        context,
        e.toString(),
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const _BrandPanel(),
                  const SizedBox(height: AppSpacing.xl),
                  AppCard(
                    elevated: true,
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            'Sign in',
                            style: context.tt.titleLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Use the email you registered with.',
                            style: context.tt.bodySmall!
                                .copyWith(color: context.muted),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autocorrect: false,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: AppIcon(Icons.mail_rounded),
                            ),
                            validator: (String? v) {
                              if (v == null || v.isEmpty) {
                                return 'Enter your email';
                              }
                              if (!v.contains('@')) {
                                return 'Enter a valid email';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _login(),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const AppIcon(Icons.lock_rounded),
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                icon: AppIcon(
                                  _obscurePassword
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded,
                                  color: context.muted,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                            ),
                            validator: (String? v) {
                              if (v == null || v.isEmpty) {
                                return 'Enter your password';
                              }
                              return null;
                            },
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _resetPassword,
                              child: const Text('Forgot password?'),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          _PrimaryButton(
                            label: 'Sign in',
                            busy: _submitting,
                            icon: Icons.login_rounded,
                            onPressed: _login,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        "Don't have an account?",
                        style: context.tt.bodyMedium!
                            .copyWith(color: context.muted),
                      ),
                      TextButton(
                        onPressed: _submitting
                            ? null
                            : () => Navigator.pushReplacementNamed(
                                  context,
                                  '/register',
                                ),
                        child: const Text('Create one'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const LegalConsentLine(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The brand block at the top of the auth screens.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: context.brandGradient,
        ),
        borderRadius: AppRadius.all(AppRadius.xl),
        boxShadow: context.shadow2,
      ),
      child: Stack(
        children: <Widget>[
          const Positioned(
            right: -12,
            bottom: -18,
            child: FloatingArt(
              intensity: 0.7,
              child: PaperStackArt(
                size: 132,
                colors: <Color>[
                  Color(0xFFFFF6EE),
                  Color(0xFFF6DFC9),
                  Color(0xFFE9C3A2),
                ],
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const AppLogo(size: 64, float: false),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Welcome back',
                style: context.tt.displaySmall!.copyWith(color: Colors.white),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Every GTU book, paper and syllabus — ready offline.',
                style: context.tt.bodyMedium!.copyWith(
                  color: Colors.white.withValues(alpha: 0.88),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Filled button with the brand gradient.
class _PrimaryButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool busy;
  final VoidCallback onPressed;

  const _PrimaryButton({
    required this.label,
    required this.icon,
    required this.busy,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: context.ctaGradient,
          ),
          borderRadius: AppRadius.all(AppRadius.md),
          boxShadow: context.shadow1,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: AppRadius.all(AppRadius.md),
            onTap: busy ? null : onPressed,
            child: Center(
              child: busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        AppIcon(icon, color: Colors.white, size: 19),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          label,
                          style: context.tt.titleSmall!
                              .copyWith(color: Colors.white),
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
