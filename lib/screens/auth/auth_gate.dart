import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:khudkibook/dropdown.dart';
import 'package:khudkibook/main.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/screens/auth/login_screen.dart';
import 'package:khudkibook/screens/home/home_screen.dart';
import 'package:khudkibook/services/auth_service.dart';
import 'package:khudkibook/services/catalog_service.dart';
import 'package:khudkibook/widgets/app_logo.dart';
import 'package:velocity_x/velocity_x.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final AuthService _authService = AuthService();

  Future<_ResolvedAuth?> _resolveAuth() async {
    final profile = await _authService.getCurrentUserProfile();
    if (profile == null) return null;
    var slug = profile.branchSlug;
    var urlPrefix = '';
    try {
      final catalog = await CatalogService().loadCatalog();
      urlPrefix = catalog.urlPrefixFor(profile.university, profile.course);
      if (slug.isEmpty && profile.branch.isNotEmpty) {
        slug = catalog.branchSlugByName(profile.branch) ?? '';
      }
    } catch (_) {
      // Fall back to the diploma site defaults below.
    }
    return _ResolvedAuth(
      profile: profile,
      branchSlug: slug,
      urlPrefix: urlPrefix,
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _SplashScreen();
        }
        if (snapshot.hasData) {
          return FutureBuilder<_ResolvedAuth?>(
            future: _resolveAuth(),
            builder: (context, profileSnapshot) {
              if (profileSnapshot.connectionState == ConnectionState.waiting) {
                return const _SplashScreen();
              }
              final auth = profileSnapshot.data;
              if (auth == null) return const DropDownPage();
              final profile = auth.profile;
              if (profile.branch.isNotEmpty &&
                  profile.semester.isNotEmpty) {
                globalBranch = profile.branch;
                globalSemester = profile.semester;
                final slug =
                    auth.branchSlug.isNotEmpty
                        ? auth.branchSlug
                        : 'it';
                globalBranchSlug = slug;
                return HomeScreen(
                  branch: profile.branch,
                  branchSlug: slug,
                  semester: profile.semester,
                  urlPrefix: auth.urlPrefix,
                );
              }
              return const DropDownPage();
            },
          );
        }
        return const LoginScreen();
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const AppLogo(size: 80),
            const SizedBox(height: 24),
            'Khudkibook'.text.xl3.bold.color(context.primaryColor).make(),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

class _ResolvedAuth {
  final UserProfile profile;
  final String branchSlug;
  final String urlPrefix;

  const _ResolvedAuth({
    required this.profile,
    required this.branchSlug,
    this.urlPrefix = '',
  });
}