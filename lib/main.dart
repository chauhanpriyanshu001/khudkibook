import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';

import 'package:khudkibook/firebase_options.dart';
import 'package:khudkibook/pages2/chg_themes.dart';
import 'package:khudkibook/pages2/tm.dart';
import 'package:khudkibook/screens/auth/auth_gate.dart';
import 'package:khudkibook/screens/auth/login_screen.dart';
import 'package:khudkibook/screens/auth/register_screen.dart';
import 'package:khudkibook/screens/home/home_screen.dart';
import 'package:khudkibook/services/ad_service.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:khudkibook/theme/app_theme.dart';
import 'package:khudkibook/utils/routes.dart';

// Kept for backwards compatibility with AuthGate / DropDownPage. New code
// should read these from `AppState` instead.
String globalBranch = 'Information Technology';
String globalSemester = '1';
String globalBranchSlug = 'it';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } else {
    await Firebase.initializeApp();
  }
  await AdService().initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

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
            title: 'Khudkibook',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: themeModel.isDark ? ThemeMode.dark : ThemeMode.light,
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
