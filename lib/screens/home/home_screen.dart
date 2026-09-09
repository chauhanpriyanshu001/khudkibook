import 'package:flutter/material.dart';

import 'package:khudkibook/screens/chat/chat_screen.dart';
import 'package:khudkibook/screens/downloads/downloads_screen.dart';
import 'package:khudkibook/screens/home/home_tab.dart';
import 'package:khudkibook/screens/profile/profile_screen.dart';
import 'package:khudkibook/screens/search/search_screen.dart';
import 'package:khudkibook/theme/app_dimens.dart';

/// The app shell.
///
/// Before: every destination was buried in a hamburger drawer, so the five
/// things students actually do were 2-3 taps away and invisible.
/// After: a persistent bottom navigation bar exposes them all at once
/// (visibility of system status + recognition over recall), each tab keeps its
/// own scroll position and navigation stack via [IndexedStack], and the drawer
/// is demoted to genuinely secondary items.
///
/// The constructor is unchanged so `AuthGate`, `DropDownPage` and `HomeRoute`
/// keep working without edits.
class HomeScreen extends StatefulWidget {
  final String branch;
  final String branchSlug;
  final String semester;
  final String urlPrefix;

  const HomeScreen({
    super.key,
    required this.branch,
    this.branchSlug = '',
    required this.semester,
    this.urlPrefix = '',
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  /// Tapping the active tab again scrolls it back to the top — a small
  /// convention users already expect from other apps.
  final List<GlobalKey<NavigatorState>> _keys = List.generate(
    5,
    (_) => GlobalKey<NavigatorState>(),
  );

  void _onDestinationSelected(int next) {
    if (next == _index) {
      _keys[next].currentState?.popUntil((route) => route.isFirst);
      return;
    }
    setState(() => _index = next);
  }

  void openSearchTab() => _onDestinationSelected(1);
  void openDownloadsTab() => _onDestinationSelected(2);

  @override
  Widget build(BuildContext context) {
    final List<Widget> tabs = <Widget>[
      HomeTab(
        branch: widget.branch,
        branchSlug: widget.branchSlug,
        semester: widget.semester,
        urlPrefix: widget.urlPrefix,
        onOpenSearch: openSearchTab,
        onOpenDownloads: openDownloadsTab,
      ),
      const SearchScreen(embedded: true),
      const DownloadsScreen(embedded: true),
      const ChatScreen(),
      const ProfileScreen(embedded: true),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: _index, children: tabs),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _onDestinationSelected,
        animationDuration: AppMotion.base,
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
            tooltip: 'Your subjects',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search_rounded),
            label: 'Search',
            tooltip: 'Search all materials',
          ),
          NavigationDestination(
            icon: Icon(Icons.download_outlined),
            selectedIcon: Icon(Icons.download_rounded),
            label: 'Library',
            tooltip: 'Offline library',
          ),
          NavigationDestination(
            icon: Icon(Icons.forum_outlined),
            selectedIcon: Icon(Icons.forum_rounded),
            label: 'Community',
            tooltip: 'Student chat',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'You',
            tooltip: 'Your profile',
          ),
        ],
      ),
    );
  }
}
