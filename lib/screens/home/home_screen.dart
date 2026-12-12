import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:khudkibook/screens/chat/chat_screen.dart';
import 'package:khudkibook/screens/contributions/contributions_screen.dart';
import 'package:khudkibook/screens/downloads/downloads_screen.dart';
import 'package:khudkibook/screens/home/home_tab.dart';
import 'package:khudkibook/screens/profile/profile_screen.dart';
import 'package:khudkibook/screens/search/search_screen.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/widgets/app_icon.dart';

/// The app shell.
///
/// Before: every destination was buried in a hamburger drawer, so the six
/// things students actually do were 2-3 taps away and invisible.
/// After: a persistent bottom navigation bar exposes them all at once
/// (visibility of system status + recognition over recall), each tab keeps its
/// own scroll position, and the drawer is demoted to genuinely secondary
/// items.
///
/// Tabs are created **lazily**. The previous `IndexedStack` built all five
/// screens on the first frame, which meant the app opened a Firestore chat
/// listener, loaded the entire 12 MB catalog for search and read every
/// preference — all before the user had tapped anything. Now a tab is built
/// the first time it is opened and kept alive afterwards.
///
/// Because the tab widgets are cached as single instances, switching tabs
/// never rebuilds the other tabs' subtrees; `TickerMode` additionally stops
/// any animation in a hidden tab.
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
  String _branch = '';
  String _branchSlug = '';
  String _semester = '';
  String _urlPrefix = '';
  String? _academicKey;

  /// Tabs are instantiated on first visit and kept alive afterwards.
  final List<Widget?> _tabs = List<Widget?>.filled(6, null);

  /// Scroll controllers owned by the shell so tapping the active tab can
  /// return that tab to the top.
  final Map<int, ScrollController> _scrollControllers =
      <int, ScrollController>{};

  void _onDestinationSelected(int next) {
    if (next == _index) {
      final ScrollController? controller = _scrollControllers[next];
      if (controller != null && controller.hasClients) {
        controller.animateTo(
          0,
          duration: AppMotion.slow,
          curve: AppMotion.curve,
        );
      }
      return;
    }
    setState(() {
      _index = next;
      _tab(next);
    });
  }

  void openSearchTab() => _onDestinationSelected(1);
  void openDownloadsTab() => _onDestinationSelected(2);

  ScrollController _controllerFor(int index) =>
      _scrollControllers.putIfAbsent(index, ScrollController.new);

  @override
  void initState() {
    super.initState();
    _branch = widget.branch;
    _branchSlug = widget.branchSlug;
    _semester = widget.semester;
    _urlPrefix = widget.urlPrefix;
    _academicKey = _makeAcademicKey();
    _tab(0);
  }

  String _makeAcademicKey() => '$_branch|$_branchSlug|$_semester|$_urlPrefix';

  Widget _tab(int index) {
    final Widget? existing = _tabs[index];
    if (existing != null) return existing;

    late final Widget created;
    switch (index) {
      case 0:
        created = HomeTab(
          key: ValueKey<String>('home_$_academicKey'),
          branch: _branch,
          branchSlug: _branchSlug,
          semester: _semester,
          urlPrefix: _urlPrefix,
          onOpenSearch: openSearchTab,
          onOpenDownloads: openDownloadsTab,
          scrollController: _controllerFor(0),
        );
        break;
      case 1:
        created = SearchScreen(
          embedded: true,
          scrollController: _controllerFor(1),
        );
        break;
      case 2:
        created = DownloadsScreen(
          embedded: true,
          scrollController: _controllerFor(2),
        );
        break;
      case 3:
        created = ChatScreen(
          key: ValueKey<String>('chat_$_academicKey'),
          embedded: true,
          branch: _branch,
          branchSlug: _branchSlug,
          semester: _semester,
        );
        break;
      case 4:
        created = ContributionsScreen(
          embedded: true,
          scrollController: _controllerFor(4),
        );
        break;
      default:
        created = ProfileScreen(
          embedded: true,
          scrollController: _controllerFor(5),
          onOpenContributions: () => _onDestinationSelected(4),
        );
        break;
    }
    _tabs[index] = created;
    return created;
  }

  @override
  void dispose() {
    for (final ScrollController c in _scrollControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = context.watch<AppState>();
    final String branch =
        state.branch.isNotEmpty ? state.branch : widget.branch;
    final String branchSlug =
        state.branchSlug.isNotEmpty ? state.branchSlug : widget.branchSlug;
    final String semester =
        state.semester.isNotEmpty ? state.semester : widget.semester;
    final String urlPrefix =
        state.urlPrefix.isNotEmpty ? state.urlPrefix : widget.urlPrefix;

    if (_academicKey != '$branch|$branchSlug|$semester|$urlPrefix') {
      _branch = branch;
      _branchSlug = branchSlug;
      _semester = semester;
      _urlPrefix = urlPrefix;
      _academicKey = _makeAcademicKey();
      _tabs[0] = null;
      _tabs[3] = null;
      _tab(0);
      if (_index == 3) _tab(3);
    }

    final List<Widget> children = <Widget>[
      for (int i = 0; i < _tabs.length; i++)
        TickerMode(
          enabled: i == _index,
          child: _tabs[i] ?? const SizedBox.shrink(),
        ),
    ];

    final double width = MediaQuery.sizeOf(context).width;
    final bool compactLabels = width < 420;
    final double navFontSize = width < 360
        ? 9
        : compactLabels
            ? 10
            : 11;
    final ThemeData theme = Theme.of(context);
    final NavigationBarThemeData navTheme = theme.navigationBarTheme;
    final WidgetStateProperty<TextStyle?> navLabelStyle =
        WidgetStateProperty.resolveWith<TextStyle?>((Set<WidgetState> states) {
      final TextStyle base = navTheme.labelTextStyle?.resolve(states) ??
          theme.textTheme.labelSmall!;
      return base.copyWith(fontSize: navFontSize, letterSpacing: 0);
    });

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: _index, children: children),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border(
            top: BorderSide(
              color: Theme.of(context).dividerColor,
              width: 0.5,
            ),
          ),
        ),
        child: Theme(
          data: theme.copyWith(
            navigationBarTheme:
                navTheme.copyWith(labelTextStyle: navLabelStyle),
          ),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _onDestinationSelected,
            animationDuration: AppMotion.base,
            destinations: <NavigationDestination>[
              const NavigationDestination(
                icon: AppIcon(Icons.home_outlined),
                selectedIcon: AppIcon(Icons.home_rounded),
                label: 'Home',
                tooltip: 'Your subjects',
              ),
              const NavigationDestination(
                icon: AppIcon(Icons.search_outlined),
                selectedIcon: AppIcon(Icons.search_rounded),
                label: 'Search',
                tooltip: 'Search all materials',
              ),
              const NavigationDestination(
                icon: AppIcon(Icons.download_outlined),
                selectedIcon: AppIcon(Icons.download_rounded),
                label: 'Library',
                tooltip: 'Offline library',
              ),
              NavigationDestination(
                icon: const AppIcon(Icons.forum_outlined),
                selectedIcon: const AppIcon(Icons.forum_rounded),
                label: compactLabels ? 'Chat' : 'Community',
                tooltip: 'Student chat',
              ),
              NavigationDestination(
                icon: const AppIcon(Icons.upload_file_outlined),
                selectedIcon: const AppIcon(Icons.upload_file_rounded),
                label: compactLabels ? 'Upload' : 'Contribute',
                tooltip: 'Share material, earn badges',
              ),
              const NavigationDestination(
                icon: AppIcon(Icons.person_outline_rounded),
                selectedIcon: AppIcon(Icons.person_rounded),
                label: 'You',
                tooltip: 'Your profile',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
