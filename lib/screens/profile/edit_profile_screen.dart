import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:khudkibook/models/catalog_models.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/services/auth_service.dart';
import 'package:khudkibook/services/catalog_service.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/ui.dart';

/// Lets a student fix their username and update their university, course,
/// branch and semester — the same fields the onboarding flow collects, with
/// the catalog kept in sync so the new subject grid matches.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final AuthService _authService = AuthService();
  final CatalogService _catalogService = CatalogService();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _usernameController = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  String? _catalogError;
  UniversityCatalog? _catalog;

  String? _university;
  String? _course;
  String? _branch;
  String? _branchSlug;
  String? _semester;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    UserProfile? profile;
    UniversityCatalog? catalog;
    String? error;

    try {
      profile = await _authService.getCurrentUserProfile();
    } catch (_) {
      error = 'Could not load your profile. Please try again.';
    }
    if (error == null) {
      try {
        catalog = await _catalogService.loadCatalog();
      } catch (_) {
        error = 'Study fields are unavailable right now — you can still '
            'update your username.';
      }
    }

    if (!mounted) return;
    setState(() {
      _catalog = catalog;
      _catalogError = error;
      _loading = false;

      if (profile != null) {
        _usernameController.text = profile.username;
        _university = _restoreUniversity(catalog, profile.university);
        _course =
            _restoreCourse(catalog, _university, profile.course);
        _branch = _restoreBranch(catalog, _university, _course, profile.branch);
        _branchSlug = profile.branchSlug.isNotEmpty
            ? profile.branchSlug
            : catalog?.branchSlugByName(_branch);
        _semester = _restoreSemester(
          catalog,
          _university,
          _course,
          _branch,
          profile.semester,
        );
      }
    });
  }

  String? _restoreUniversity(UniversityCatalog? catalog, String stored) {
    if (catalog == null || stored.isEmpty) return null;
    for (final item in catalog.universityDropdownItems()) {
      if (item['ID'] == stored) return item['ID'];
    }
    return null;
  }

  String? _restoreCourse(
    UniversityCatalog? catalog,
    String? university,
    String stored,
  ) {
    if (catalog == null || stored.isEmpty) return null;
    for (final domain in catalog.domainsFor(university)) {
      if (domain.id == stored ||
          domain.name.toLowerCase() == stored.toLowerCase()) {
        return domain.id;
      }
    }
    return null;
  }

  String? _restoreBranch(
    UniversityCatalog? catalog,
    String? university,
    String? course,
    String stored,
  ) {
    if (catalog == null || stored.isEmpty) return null;
    final domain = catalog.domainByRef(university, course);
    for (final branch in domain?.branches ?? const <CatalogBranch>[]) {
      if (branch.cleanName == stored) return branch.cleanName;
    }
    return null;
  }

  String? _restoreSemester(
    UniversityCatalog? catalog,
    String? university,
    String? course,
    String? branch,
    String stored,
  ) {
    if (catalog == null || branch == null || branch.isEmpty || stored.isEmpty) {
      return null;
    }
    for (final item in catalog.semesterDropdownItems(
      universityRef: university,
      courseId: course,
      branchName: branch,
    )) {
      if (item['ID'] == stored || item['NAME'] == stored) return item['ID'];
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    final String? error = await _authService.updateProfile(
      username: _usernameController.text,
      university: _university,
      course: _course,
      branch: _branch,
      branchSlug: _branchSlug,
      semester: _semester,
    );

    if (!mounted) return;

    if (error != null) {
      setState(() => _saving = false);
      showAppSnack(
        context,
        error,
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
      return;
    }

    final AppState appState = context.read<AppState>();
    appState.hydrateProfile(
      displayName: _usernameController.text,
      branch: _branch ?? '',
      branchSlug: _branchSlug ?? '',
      semester: _semester ?? '',
      urlPrefix: _catalog?.urlPrefixFor(_university, _course) ?? '',
    );
    if (_semester != null && _semester!.isNotEmpty) {
      appState.setSemester(_semester!);
    }

    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _catalog == null && _catalogError != null
              ? _ErrorView(
                  message: _catalogError!,
                  onRetry: () {
                    setState(() {
                      _loading = true;
                      _catalogError = null;
                    });
                    _load();
                  },
                )
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      AppSpacing.xxl,
                    ),
                    children: <Widget>[
                      Text(
                        'Make it yours',
                        style: context.tt.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Your name and programme show up across the app and '
                        'decide which subject grid you land on.',
                        style: context.tt.bodySmall!.copyWith(
                          color: context.muted,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        controller: _usernameController,
                        textInputAction: TextInputAction.done,
                        decoration: const InputDecoration(
                          labelText: 'Username',
                          hintText: 'How classmates will see you',
                          prefixIcon: AppIcon(
                            Icons.person_rounded,
                            size: 22,
                          ),
                        ),
                        validator: (String? value) {
                          final String name = value?.trim() ?? '';
                          if (name.isEmpty) return 'Enter a username';
                          if (name.length < 3) return 'Username too short';
                          return null;
                        },
                      ),
                      if (_catalog != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.xl),
                        Text(
                          'Your programme',
                          style: context.tt.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _ProfileDropdown(
                          label: 'University',
                          value: _university,
                          hint: 'Select university',
                          items: _catalog!.universityDropdownItems(),
                          onChanged: (String? v) => setState(() {
                            _university = v;
                            _course = null;
                            _branch = null;
                            _branchSlug = null;
                            _semester = null;
                          }),
                        ),
                        _ProfileDropdown(
                          label: 'Course',
                          value: _course,
                          hint: 'Select course',
                          items: _catalog!.courseDropdownItems(_university),
                          onChanged: (String? v) => setState(() {
                            _course = v;
                            _branch = null;
                            _branchSlug = null;
                            _semester = null;
                          }),
                        ),
                        _ProfileDropdown(
                          label: 'Branch',
                          value: _branch,
                          hint: 'Select branch',
                          items: _catalog!.branchDropdownItems(
                            universityRef: _university,
                            courseId: _course,
                          ),
                          onChanged: (String? v) => setState(() {
                            _branch = v;
                            _branchSlug = _catalog?.branchSlugByName(v);
                            _semester = null;
                          }),
                        ),
                        _ProfileDropdown(
                          label: 'Semester',
                          value: _semester,
                          hint: 'Select semester',
                          items: _catalog!.semesterDropdownItems(
                            universityRef: _university,
                            courseId: _course,
                            branchName: _branch,
                          ),
                          onChanged: (String? v) =>
                              setState(() => _semester = v),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      SizedBox(
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: _saving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : const AppIcon(Icons.save_rounded, size: 20),
                          label: const Text('Save changes'),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}

class _ProfileDropdown extends StatelessWidget {
  final String label;
  final String? value;
  final String hint;
  final List<Map<String, String>> items;
  final ValueChanged<String?> onChanged;

  const _ProfileDropdown({
    required this.label,
    required this.value,
    required this.hint,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = context.cs;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        hint: Text(
          hint,
          style: TextStyle(color: context.muted),
        ),
        isExpanded: true,
        icon: const AppIcon(Icons.keyboard_arrow_down_rounded, size: 20),
        decoration: InputDecoration(
          labelText: label,
          floatingLabelBehavior: FloatingLabelBehavior.always,
          prefixIcon: const AppIcon(Icons.school_rounded, size: 20),
        ),
        style: TextStyle(color: cs.onSurface, fontSize: 16),
        items: items
            .map((item) => DropdownMenuItem(
                  value: item['ID'],
                  child: Text(
                    item['NAME'] ?? item['ID'] ?? '',
                    overflow: TextOverflow.ellipsis,
                  ),
                ))
            .toList(),
        onChanged: items.isEmpty ? null : onChanged,
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AppIcon(Icons.cloud_off_rounded, size: 44, color: context.muted),
            const SizedBox(height: AppSpacing.lg),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const AppIcon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}