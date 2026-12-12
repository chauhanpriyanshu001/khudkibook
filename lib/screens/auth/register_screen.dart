import 'package:flutter/material.dart';

import 'package:khudkibook/screens/legal/legal_screen.dart';
import 'package:khudkibook/services/auth_service.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/utils/enrollment.dart';
import 'package:khudkibook/utils/routes.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/app_logo.dart';
import 'package:khudkibook/widgets/paper_art.dart';
import 'package:khudkibook/widgets/ui.dart';

/// Create an account.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _enrollmentController = TextEditingController();
  final AuthService _authService = AuthService();

  bool _obscurePassword = true;
  bool _submitting = false;
  EnrollmentNumber? _enrollment;

  EnrollmentProfile get _enrollmentHint => _enrollment == null
      ? const EnrollmentProfile()
      : applyEnrollment(const EnrollmentProfile(), _enrollment!);

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _enrollmentController.dispose();
    super.dispose();
  }

  void _onEnrollmentChanged(String value) {
    setState(() => _enrollment = EnrollmentNumber.tryParse(value));
  }

  Widget _previewChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: context.surfaceAlt,
        borderRadius: AppRadius.all(AppRadius.sm),
      ),
      child: Text(
        label,
        style: context.tt.labelSmall!.copyWith(color: context.muted),
      ),
    );
  }

  Widget _enrollmentPreview() {
    final EnrollmentProfile hint = _enrollmentHint;
    final ProgramType? type = _enrollment?.programType;
    final bool completed = _enrollment == null
        ? false
        : estimateFromEnrollment(_enrollment!)?.completed ?? false;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.cs.surface,
        borderRadius: AppRadius.all(AppRadius.md),
        border: Border.all(color: context.outlineSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const AppIcon(
                Icons.auto_awesome_rounded,
                size: 15,
                color: AppColors.success,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Matched from public GTU codes',
                style: context.tt.labelSmall!.copyWith(color: AppColors.success),
              ),
            ],
          ),
          if (hint.instituteName != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              hint.instituteName!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.tt.bodySmall,
            ),
          ],
          if (type != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                _previewChip(type.label),
                if (hint.branchName != null)
                  _previewChip(hint.branchName!),
                if (hint.semester != null)
                  _previewChip(
                    completed ? 'Completed' : 'Semester ${hint.semester}',
                  ),
              ],
            ),
          ] else ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Program code not recognised here — you can choose it after signup.',
              style: context.tt.bodySmall!.copyWith(color: context.muted),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _register() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _submitting = true);

    final EnrollmentProfile hint = _enrollmentHint;
    final ProgramType? type = _enrollment?.programType;
    final String? error = await _authService.register(
      email: _emailController.text.trim(),
      password: _passwordController.text,
      username: _usernameController.text.trim(),
      enrollmentNumber: _enrollment?.raw,
      admissionYear: hint.admissionYear,
      programTypeCode: hint.programTypeCode,
      college: hint.instituteName,
      course: type == null ? null : courseIdForProgramType(type),
      branch: hint.branchName,
      semester: hint.semester?.toString(),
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

    showAppSnack(
      context,
      'Account created — verify your email to continue.',
      icon: Icons.check_circle_outline_rounded,
      accent: AppColors.success,
    );
    Navigator.pushNamedAndRemoveUntil(
      context,
      MyRoutes.authRoute,
      (Route<dynamic> route) => false,
    );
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
                            'Create account',
                            style: context.tt.titleLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Free forever. No ads in the reader, ever.',
                            style: context.tt.bodySmall!
                                .copyWith(color: context.muted),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          TextFormField(
                            controller: _usernameController,
                            textInputAction: TextInputAction.next,
                            autocorrect: false,
                            decoration: const InputDecoration(
                              labelText: 'Username',
                              prefixIcon: AppIcon(Icons.person_rounded),
                            ),
                            validator: (String? v) {
                              if (v == null || v.isEmpty) {
                                return 'Enter a username';
                              }
                              if (v.length < 3) return 'Username too short';
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),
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
                              if (!v.contains('@')) return 'Enter a valid email';
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),
                          TextFormField(
                            controller: _enrollmentController,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.next,
                            autocorrect: false,
                            onChanged: _onEnrollmentChanged,
                            decoration: const InputDecoration(
                              labelText: 'Enrollment number (optional)',
                              hintText: '21-663-03-16-001',
                              prefixIcon: AppIcon(Icons.badge_outlined),
                            ),
                          ),
                          if (_enrollment != null) ...<Widget>[
                            const SizedBox(height: AppSpacing.sm),
                            _enrollmentPreview(),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _register(),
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
                                return 'Enter a password';
                              }
                              if (v.length < 6) {
                                return 'Password must be 6+ characters';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          _PrimaryButton(
                            label: 'Create account',
                            busy: _submitting,
                            icon: Icons.person_add_alt_1_rounded,
                            onPressed: _register,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          const LegalConsentLine(
                            prefix: 'By creating an account you agree to our ',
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
                        'Already have an account?',
                        style: context.tt.bodyMedium!
                            .copyWith(color: context.muted),
                      ),
                      TextButton(
                        onPressed: _submitting
                            ? null
                            : () => Navigator.pushReplacementNamed(
                                  context,
                                  '/login',
                                ),
                        child: const Text('Sign in'),
                      ),
                    ],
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
                'Join the club',
                style: context.tt.displaySmall!.copyWith(color: Colors.white),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Thousands of GTU students share material, notes and papers.',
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
            colors: context.brandGradient,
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
