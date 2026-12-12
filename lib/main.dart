import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';

import 'package:khudkibook/clarity/clarity.dart';
import 'package:khudkibook/firebase_options.dart';
import 'package:khudkibook/pages2/chg_themes.dart';
import 'package:khudkibook/pages2/tm.dart';
import 'package:khudkibook/screens/auth/auth_gate.dart';
import 'package:khudkibook/screens/auth/login_screen.dart';
import 'package:khudkibook/screens/auth/register_screen.dart';
import 'package:khudkibook/screens/home/home_screen.dart';
import 'package:khudkibook/screens/legal/legal_screen.dart';
import 'package:khudkibook/screens/notifications/notifications_screen.dart';
import 'package:khudkibook/services/ad_service.dart';
import 'package:khudkibook/services/catalog_update_service.dart';
import 'package:khudkibook/services/download_controller.dart';
import 'package:khudkibook/services/gtu_notification_service.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:khudkibook/theme/app_theme.dart';
import 'package:khudkibook/utils/navigation.dart';
import 'package:khudkibook/utils/routes.dart';

// Kept for backwards compatibility with AuthGate / DropDownPage. New code
// should read these from `AppState` instead.
String globalBranch = 'Information Technology';
String globalSemester = '1';
String globalBranchSlug = 'it';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  if (!kIsWeb) {
    await GtuNotificationService.instance.initialize();
    FirebaseAuth.instance.authStateChanges().listen((User? user) {
      if (user != null) {
        unawaited(GtuNotificationService.instance.registerToken(user.uid));
      }
    });
  }
  await AdService().initialize();
  await DownloadController.instance.initialize();
  runWithClarity(
    app: const MyApp(),
    projectId: 'zk2jge6kfy',
    debug: kDebugMode,
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  Timer? _catalogTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      GtuNotificationService.instance.flushPendingUrl();
    });
    _checkCatalog();
    _catalogTimer = Timer.periodic(
      CatalogUpdateService.periodicCheckInterval,
      (_) => _checkCatalog(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _catalogTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkCatalog();
  }

  void _checkCatalog() {
    unawaited(CatalogUpdateService.instance.checkAndUpdate());
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
        ChangeNotifierProvider<AppState>(create: (_) => AppState()..load()),
      ],
      child: Consumer<ThemeModel>(
        builder: (BuildContext context, ThemeModel themeModel, Widget? child) {
          return MaterialApp(
            navigatorKey: appNavigatorKey,
            title: 'Khudkibook',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: themeModel.themeMode,
            initialRoute: MyRoutes.authRoute,
            routes: <String, WidgetBuilder>{
              MyRoutes.authRoute: (BuildContext context) => const AuthGate(),
              MyRoutes.loginRoute: (BuildContext context) =>
                  const LoginScreen(),
              MyRoutes.registerRoute: (BuildContext context) =>
                  const RegisterScreen(),
              MyRoutes.chgTheme: (BuildContext context) => const ChgTheme(),
              MyRoutes.homeRoute: (BuildContext context) => const HomeRoute(),
              MyRoutes.homePage: (BuildContext context) => const HomeRoute(),
              MyRoutes.notifications: (BuildContext context) =>
                  const NotificationsScreen(),
              MyRoutes.legal: (BuildContext context) => const LegalScreen(),
            },
          );
        },
      ),
    );
  }
}

/// Builds the app shell from whatever branch/semester we last resolved.
class HomeRoute extends StatelessWidget {
  const HomeRoute({super.key});

  @override
  Widget build(BuildContext context) {
    return HomeScreen(
      branch: globalBranch,
      branchSlug: globalBranchSlug.isEmpty ? 'it' : globalBranchSlug,
      semester: globalSemester.isEmpty ? '1' : globalSemester,
    );
  }
}
