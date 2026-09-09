import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:khudkibook/screens/chat/chat_screen.dart';
import 'package:khudkibook/screens/downloads/downloads_screen.dart';
import 'package:khudkibook/screens/profile/profile_screen.dart';
import 'package:khudkibook/screens/search/search_screen.dart';
import 'package:khudkibook/utils/routes.dart';
import 'package:khudkibook/widgets/app_logo.dart';
import 'package:velocity_x/velocity_x.dart';

class CustomDrawer extends StatelessWidget {
  const CustomDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final initials = user?.displayName?.isNotEmpty == true
        ? user!.displayName![0].toUpperCase()
        : user?.email?.isNotEmpty == true
            ? user!.email![0].toUpperCase()
            : 'K';

    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: context.isDarkMode
                    ? [Colors.orange.shade800, Colors.deepOrange.shade900]
                    : [Colors.orange.shade400, Colors.deepOrange.shade600],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const AppLogo(size: 48),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        'Khudkibook'.text.xl3.bold.color(Colors.white).make(),
                        'GTU Books Hub'.text.sm.color(Colors.white70).make(),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: Colors.white.withValues(alpha: 0.25),
                      child: Text(
                        initials,
                        style: const TextStyle(
                            fontSize: 22,
                            color: Colors.white,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          (user?.displayName ?? 'Khudkibook User')
                              .text
                              .color(Colors.white)
                              .bold
                              .xl2
                              .make(),
                          (user?.email ??
                                  user?.phoneNumber ??
                                  'Sign in to sync your profile')
                              .text
                              .sm
                              .color(Colors.white70)
                              .make(),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _DrawerItem(
            icon: Icons.home_rounded,
            label: 'Home',
            onTap: () => Navigator.popUntil(context, (route) => route.isFirst),
          ),
          _DrawerItem(
            icon: Icons.search_rounded,
            label: 'Search',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SearchScreen()),
              );
            },
          ),
          _DrawerItem(
            icon: Icons.download_rounded,
            label: 'My Downloads',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DownloadsScreen()),
              );
            },
          ),
          _DrawerItem(
            icon: Icons.forum_rounded,
            label: 'Community Chat',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ChatScreen()),
              );
            },
          ),
          _DrawerItem(
            icon: Icons.account_circle_rounded,
            label: 'My Profile',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
          ),
          _DrawerItem(
            icon: Icons.palette_rounded,
            label: 'Change Theme',
            onTap: () {
              Navigator.pop(context);
              Navigator.pushNamed(context, MyRoutes.chgTheme);
            },
          ),
          const Divider(),
          _DrawerItem(
            icon: Icons.help_outline_rounded,
            label: 'Help & Feedback',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
          ),
          if (user == null)
            _DrawerItem(
              icon: Icons.login_rounded,
              label: 'Sign In',
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, MyRoutes.loginRoute);
              },
            ),
        ],
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _DrawerItem({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: context.isDarkMode
              ? Colors.orange.withValues(alpha: 0.12)
              : Colors.orange.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: Colors.orange.shade600, size: 22),
      ),
      title: label.text.lg.color(context.primaryColor).make(),
      onTap: onTap,
    );
  }
}