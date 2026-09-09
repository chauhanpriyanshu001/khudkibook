import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:khudkibook/firebase_options.dart';
import 'package:khudkibook/pages2/tm.dart';
import 'package:khudkibook/screens/auth/auth_gate.dart';
import 'package:khudkibook/screens/auth/login_screen.dart';
import 'package:khudkibook/screens/auth/register_screen.dart';
import 'package:khudkibook/screens/home/home_screen.dart';
import 'package:khudkibook/services/ad_service.dart';
import 'package:khudkibook/widget/theme.dart';
import 'package:provider/provider.dart';
import 'pages2/chg_themes.dart';
import 'utils/routes.dart';

String globalBranch = 'Information Technology';
String globalSemester = '1';
String globalBranchSlug = 'it';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Firebase.apps.isEmpty) {
    if (kIsWeb) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } else {
      await Firebase.initializeApp();
    }
  }

  await AdService().initialize();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ThemeModel(),
      child: Consumer<ThemeModel>(
        builder: (context, themeNotifier, child) {
          return MaterialApp(
            title: 'Khudkibook',
            debugShowCheckedModeBanner: false,
            themeMode: themeNotifier.isDark ? ThemeMode.dark : ThemeMode.light,
            theme: MyTheme.lightTheme(context),
            darkTheme: MyTheme.darkTheme(context),
            initialRoute: MyRoutes.authRoute,
            routes: {
              MyRoutes.authRoute: (context) => const AuthGate(),
              MyRoutes.loginRoute: (context) => const LoginScreen(),
              MyRoutes.registerRoute: (context) => const RegisterScreen(),
              MyRoutes.chgTheme: (context) => const ChgTheme(),
              MyRoutes.homeRoute: (context) => const HomeRoute(),
              MyRoutes.homePage: (context) => const HomeRoute(),
            },
          );
        },
      ),
    );
  }
}

class HomeRoute extends StatelessWidget {
  const HomeRoute({super.key});

  @override
  Widget build(BuildContext context) {
    return HomeScreen(
      branch: globalBranch.isEmpty ? 'Information Technology' : globalBranch,
      branchSlug: globalBranchSlug.isEmpty ? 'it' : globalBranchSlug,
      semester: globalSemester.isEmpty ? '1' : globalSemester,
    );
  }
}
