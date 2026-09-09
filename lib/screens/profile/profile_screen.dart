import 'package:avatar_glow/avatar_glow.dart';
import 'package:flutter/material.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/services/auth_service.dart';
import 'package:khudkibook/services/firestore_service.dart';
import 'package:khudkibook/widgets/confirm_bottom_sheet.dart';
import 'package:velocity_x/velocity_x.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthService _authService = AuthService();
  final FirestoreService _firestore = FirestoreService();
  UserProfile? _profile;
  bool _isLoading = true;
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();
  final _feedbackFormKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final profile = await _authService.getCurrentUserProfile();
    if (mounted) {
      setState(() {
        _profile = profile;
        _isLoading = false;
      });
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showConfirmSheet(
      context,
      title: 'Sign out?',
      message: 'Are you sure you want to sign out?',
      confirmLabel: 'Sign Out',
    );
    if (confirmed == true) {
      await _authService.logout();
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
            context, '/auth', (route) => false);
      }
    }
  }

  Future<void> _sendFeedback() async {
    if (!_feedbackFormKey.currentState!.validate()) return;
    await _firestore.submitFeedback(
      _emailController.text.trim(),
      _messageController.text.trim(),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Feedback sent! Thank you.'),
          backgroundColor: Colors.green.shade600,
        ),
      );
      _emailController.clear();
      _messageController.clear();
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final profile = _profile;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: 'My Profile'.text.bold.color(context.primaryColor).xl2.make(),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: profile == null
            ? _buildNotSignedIn(context)
            : _buildProfile(context, profile),
      ),
    );
  }

  Widget _buildNotSignedIn(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: context.isDarkMode
                  ? Colors.orange.withValues(alpha: 0.12)
                  : Colors.orange.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person_off,
                size: 48, color: Colors.orange),
          ),
          const SizedBox(height: 20),
          'Not signed in'.text.xl2.bold.color(context.primaryColor).make(),
          const SizedBox(height: 4),
          'Sign in to access your profile'
              .text
              .color(context.primaryColor.withValues(alpha: 0.6))
              .make(),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () =>
                Navigator.pushReplacementNamed(context, '/login'),
            icon: const Icon(Icons.login),
            label: const Text('Sign In'),
          ),
        ],
      ),
    );
  }

  Widget _buildProfile(BuildContext context, UserProfile profile) {
    return Column(
      children: [
        AvatarGlow(
          glowColor: Colors.orange,
          endRadius: 72,
          child: CircleAvatar(
            radius: 50,
            backgroundColor:
                Colors.orange.withValues(alpha: 0.15),
            child: Text(
              profile.username.isNotEmpty
                  ? profile.username[0].toUpperCase()
                  : '?',
              style: TextStyle(
                  fontSize: 40, color: context.primaryColor),
            ),
          ),
        ),
        const SizedBox(height: 16),
        profile.username.text.xl3.bold.color(context.primaryColor).make(),
        profile.email.text
            .color(context.primaryColor.withValues(alpha: 0.7))
            .make(),
        const SizedBox(height: 20),
        Card(
          child: Column(
            children: [
              _ProfileRow(
                  icon: Icons.business,
                  title: 'University',
                  value: profile.university),
              const Divider(height: 1),
              _ProfileRow(
                  icon: Icons.school,
                  title: 'Course',
                  value: profile.course),
              const Divider(height: 1),
              _ProfileRow(
                  icon: Icons.account_tree,
                  title: 'Branch',
                  value: profile.branch),
              const Divider(height: 1),
              _ProfileRow(
                  icon: Icons.format_list_numbered,
                  title: 'Semester',
                  value: profile.semester),
            ],
          ),
        ),
        if (profile.isAdmin) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.5)),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.verified, color: Colors.amber, size: 20),
                SizedBox(width: 8),
                Text('Admin / Moderator',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _feedbackFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  'Send Feedback'
                      .text
                      .bold
                      .xl2
                      .color(context.primaryColor)
                      .make(),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    style: TextStyle(color: context.primaryColor),
                    decoration: InputDecoration(
                      labelText: 'Email',
                      labelStyle:
                          TextStyle(color: context.primaryColor.withValues(alpha: 0.7)),
                      prefixIcon: Icon(Icons.email_outlined,
                          color: context.primaryColor),
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Enter your email';
                      if (!v.contains('@')) return 'Enter a valid email';
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _messageController,
                    maxLines: 3,
                    style: TextStyle(color: context.primaryColor),
                    decoration: InputDecoration(
                      labelText: 'Your message',
                      labelStyle:
                          TextStyle(color: context.primaryColor.withValues(alpha: 0.7)),
                      prefixIcon: Icon(Icons.message_outlined,
                          color: context.primaryColor),
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Enter your feedback';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _sendFeedback,
                      icon: const Icon(Icons.send),
                      label: const Text('Send Feedback'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _confirmLogout,
            icon: const Icon(Icons.logout),
            label: const Text('Sign Out'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red,
              side: const BorderSide(color: Colors.red),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _ProfileRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _ProfileRow(
      {required this.icon, required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      leading: Icon(icon, color: Colors.orange.shade600, size: 22),
      title: title.text.sm.color(context.primaryColor.withValues(alpha: 0.7)).make(),
      trailing: Text(
        value,
        style: TextStyle(
            fontWeight: FontWeight.w600, color: context.primaryColor),
      ),
    );
  }
}