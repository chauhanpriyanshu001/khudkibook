// ignore_for_file: public_member_api_docs, sort_constructors_first

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';

import 'package:khudkibook/main.dart';
import 'package:khudkibook/models/catalog_models.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/screens/home/home_screen.dart';
import 'package:khudkibook/services/catalog_service.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/utils/enrollment.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/app_logo.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/paper_art.dart';

/// First-run onboarding: university & course → branch → semester.
///
/// The flow is deliberately three short steps instead of one long form. Each
/// step shows only what it needs, keeps the progress visible, and the button
/// stays disabled until the choice is actually made — no guessing what
/// "Continue" will do.
class DropDownPage extends StatefulWidget {
  const DropDownPage({super.key, this.initialProfile});

  final UserProfile? initialProfile;

  @override
  State<DropDownPage> createState() => _DropDownPageState();
}

class _DropDownPageState extends State<DropDownPage> {
  static const int _totalSteps = 3;

  int _step = 0;
  String? _university;
  String? _course;
  String? _branch;
  String? _branchSlug;
  String? _semester;
  bool _saving = false;

  final TextEditingController _enrollmentController = TextEditingController();
  String? _enrollmentNumber;
  int? _admissionYear;
  String? _programTypeCode;
  String? _college;
  String? _enrollmentError;

  final CatalogService _catalogService = CatalogService();
  UniversityCatalog? _catalog;
  bool _catalogLoading = true;
  String? _catalogError;

  List<Map<String, String>> get _universities {
    final UniversityCatalog? catalog = _catalog;
    if (catalog == null) return const <Map<String, String>>[];
    return catalog.universityDropdownItems();
  }

  List<Map<String, String>> get _courses {
    final UniversityCatalog? catalog = _catalog;
    if (catalog == null) return const <Map<String, String>>[];
    return catalog.courseDropdownItems(_university);
  }

  List<Map<String, String>> get _branches {
    final UniversityCatalog? catalog = _catalog;
    if (catalog == null) return const <Map<String, String>>[];
    return catalog.branchDropdownItems(
      universityRef: _university,
      courseId: _course,
    );
  }

  List<Map<String, String>> get _semesters {
    final UniversityCatalog? catalog = _catalog;
    if (catalog == null) return const <Map<String, String>>[];
    return catalog.semesterDropdownItems(
      universityRef: _university,
      courseId: _course,
      branchName: _branch,
    );
  }

  bool get _canSkip {
    final UserProfile? initial = widget.initialProfile;
    return initial != null && initial.hasAcademicProfile;
  }

  bool get _canContinue {
    switch (_step) {
      case 0:
        return _university != null && _course != null;
      case 1:
        return _branch != null && _branchSlug != null;
      case 2:
        return _semester != null;
      default:
        return false;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  @override
  void dispose() {
    _enrollmentController.dispose();
    super.dispose();
  }

  static String? _matchId(List<Map<String, String>> items, String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final wanted = value.trim().toLowerCase();
    for (final Map<String, String> item in items) {
      final String id = item['ID'] ?? '';
      final String name = item['NAME'] ?? '';
      if (id.toLowerCase() == wanted || name.toLowerCase() == wanted) {
        return id;
      }
    }
    return null;
  }

  void _applyEnrollment(String value) {
    final EnrollmentNumber? enrollment = EnrollmentNumber.tryParse(value);
    if (enrollment == null) {
      setState(() =>
          _enrollmentError = 'Enter a valid 12-digit enrollment number.');
      return;
    }
    final ProgramType? type = enrollment.programType;
    if (type == null) {
      setState(() => _enrollmentError =
          'This program code is not recognised yet — choose it manually.');
      return;
    }

    final EnrollmentProfile hint =
        applyEnrollment(const EnrollmentProfile(), enrollment);
    final UniversityCatalog? catalog = _catalog;
    final String university =
        _university ?? catalog?.defaultUniversityRef() ?? 'GTU';
    final String course = courseIdForProgramType(type);
    final List<Map<String, String>> branchItems = catalog == null
        ? const <Map<String, String>>[]
        : catalog.branchDropdownItems(
            universityRef: university,
            courseId: course,
          );
    final String? branch = _matchId(branchItems, hint.branchName);

    setState(() {
      _enrollmentNumber = enrollment.raw;
      _enrollmentController.text = enrollment.formatted;
      _admissionYear = hint.admissionYear;
      _programTypeCode = hint.programTypeCode;
      _college = hint.instituteName;
      _university = university;
      _course = course;
      _branch = branch;
      _branchSlug = branch == null ? null : catalog?.branchSlugByName(branch);
      _semester = hint.semester?.toString();
      _enrollmentError = branch == null
          ? 'Branch not found in the app catalog — choose it below.'
          : null;
    });
  }

  Future<void> _loadCatalog() async {
    setState(() {
      _catalogLoading = true;
      _catalogError = null;
    });
    try {
      final UniversityCatalog catalog = await _catalogService.loadCatalog();
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        final UserProfile? initial = widget.initialProfile;
        if (initial != null) {
          if (initial.enrollmentNumber.isNotEmpty) {
            _enrollmentNumber = initial.enrollmentNumber;
            _enrollmentController.text = initial.enrollmentNumber;
          }
          _admissionYear = initial.admissionYear;
          if (initial.programTypeCode.isNotEmpty) {
            _programTypeCode = initial.programTypeCode;
          }
          if (initial.college.isNotEmpty) _college = initial.college;
          _university ??= _matchId(
                    catalog.universityDropdownItems(),
                    initial.university,
                  ) ??
                  catalog.defaultUniversityRef();
          _course ??= _matchId(
            catalog.courseDropdownItems(_university),
            initial.course,
          );
          _branch ??= _matchId(
            catalog.branchDropdownItems(
              universityRef: _university,
              courseId: _course,
            ),
            initial.branch,
          );
          if (_branch != null) {
            _branchSlug ??= catalog.branchSlugByName(_branch);
          }
          if (initial.semester.isNotEmpty) {
            _semester ??= _matchId(
              catalog.semesterDropdownItems(
                universityRef: _university,
                courseId: _course,
                branchName: _branch,
              ),
              initial.semester,
            );
          }
        }
        _university ??= catalog.defaultUniversityRef();
        final List<Map<String, String>> courses =
            catalog.courseDropdownItems(_university);
        if (courses.length == 1) {
          _course ??= courses.first['ID'];
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _catalogError = e.toString());
    } finally {
      if (mounted) setState(() => _catalogLoading = false);
    }
  }

  Future<void> _next() async {
    if (_step < _totalSteps - 1) {
      setState(() => _step++);
      return;
    }
    await _finish();
  }

  void _back() {
    if (_step > 0) setState(() => _step--);
  }

  Future<void> _saveProfile() async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .set(<String, dynamic>{
      'university': _university,
      'course': _course,
      'branch': _branch,
      'branchSlug': _branchSlug,
      'semester': _semester,
      if (_enrollmentNumber != null && _enrollmentNumber!.isNotEmpty)
        'enrollmentNumber': _enrollmentNumber,
      if (_admissionYear != null) 'admissionYear': _admissionYear,
      if (_programTypeCode != null && _programTypeCode!.isNotEmpty)
        'programTypeCode': _programTypeCode,
      if (_college != null && _college!.isNotEmpty) 'college': _college,
    }, SetOptions(merge: true));
  }

  Future<void> _finish() async {
    if (_saving) return;
    setState(() => _saving = true);

    await _saveProfile();

    _goHome(
      branch: _branch!,
      branchSlug: _branchSlug,
      semester: _semester!,
      urlPrefix: _catalog?.urlPrefixFor(_university, _course) ?? '',
    );
  }

  void _skip() {
    final UserProfile? profile = widget.initialProfile;
    if (profile == null) return;
    _goHome(
      branch: profile.branch,
      branchSlug: profile.branchSlug.isNotEmpty ? profile.branchSlug : 'it',
      semester: profile.semester,
      urlPrefix: _catalog?.urlPrefixFor(profile.university, profile.course) ?? '',
    );
  }

  void _goHome({
    required String branch,
    required String? branchSlug,
    required String semester,
    required String urlPrefix,
  }) {
    globalBranch = branch;
    globalSemester = semester;
    if (branchSlug != null && branchSlug.isNotEmpty) {
      globalBranchSlug = branchSlug;
    }
    if (!mounted) return;
    try {
      context.read<AppState>().hydrateProfile(
            branch: branch,
            branchSlug: branchSlug,
            semester: semester,
            urlPrefix: urlPrefix,
          );
    } catch (_) {
      debugPrint('AppState unavailable while saving profile');
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (BuildContext context) => HomeScreen(
          branch: branch,
          branchSlug: branchSlug ?? '',
          semester: semester,
          urlPrefix: urlPrefix,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.canvas,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _Header(step: _step, total: _totalSteps),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  0,
                ),
                child: _catalogLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _catalogError != null
                        ? AppErrorState(
                            message: 'Could not load the education catalog.\n'
                                'Check your connection and try again.',
                            onRetry: _loadCatalog,
                          )
                        : AnimatedSwitcher(
                            duration: AppMotion.base,
                            switchInCurve: AppMotion.curve,
                            transitionBuilder: (
                              Widget child,
                              Animation<double> animation,
                            ) {
                              return FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0.06, 0),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              );
                            },
                            child: _buildStep(context),
                          ),
              ),
            ),
            if (!_catalogLoading)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.xl,
                ),
                child: Row(
                  children: <Widget>[
                    if (_step > 0) ...<Widget>[
                      _RoundButton(
                        icon: Icons.arrow_back_rounded,
                        onTap: _saving ? null : _back,
                      ),
                      const SizedBox(width: AppSpacing.md),
                    ],
                    if (_canSkip) ...<Widget>[
                      TextButton(
                        onPressed: _saving ? null : _skip,
                        child: const Text('Skip for now'),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                    Expanded(
                      child: _ContinueButton(
                        label: _step == _totalSteps - 1
                            ? 'Start learning'
                            : 'Continue',
                        icon: _step == _totalSteps - 1
                            ? Icons.rocket_launch_rounded
                            : null,
                        enabled: _canContinue && !_saving,
                        busy: _saving,
                        onTap: _next,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep(BuildContext context) {
    switch (_step) {
      case 0:
        return _StepBody(
          key: const ValueKey<String>('step0'),
          icon: Icons.school_rounded,
          title: 'Choose your program',
          subtitle: _canSkip
              ? 'Add your enrollment number to finish faster, or skip for now.'
              : 'Pick the university and course you are enrolled in.',
          child: Column(
            children: <Widget>[
              _EnrollmentQuickFill(
                controller: _enrollmentController,
                error: _enrollmentError,
                onApply: _applyEnrollment,
              ),
              const SizedBox(height: AppSpacing.lg),
              _OnboardingDropdown(
                label: 'University',
                value: _university,
                hint: 'Select university',
                items: _universities,
                onChanged: (String? v) => setState(() {
                  _university = v;
                  _course = null;
                  _branch = null;
                  _semester = null;
                }),
              ),
              const SizedBox(height: AppSpacing.md),
              _OnboardingDropdown(
                label: 'Course',
                value: _course,
                hint: 'Select course',
                items: _courses,
                onChanged: (String? v) => setState(() {
                  _course = v;
                  _branch = null;
                  _semester = null;
                }),
              ),
            ],
          ),
        );
      case 1:
        return _StepBody(
          key: const ValueKey<String>('step1'),
          icon: Icons.account_tree_rounded,
          title: 'Choose your branch',
          subtitle: 'Study material will be matched to this branch.',
          child: _OnboardingDropdown(
            label: 'Branch',
            value: _branch,
            hint: 'Select branch',
            items: _branches,
            onChanged: (String? v) {
              String? slug;
              for (final Map<String, String> e in _branches) {
                if (e['ID'] == v) {
                  slug = e['SLUG'];
                  break;
                }
              }
              setState(() {
                _branch = v;
                _branchSlug = slug;
                _semester = null;
              });
            },
          ),
        );
      default:
        return _StepBody(
          key: const ValueKey<String>('step2'),
          icon: Icons.format_list_numbered_rounded,
          title: 'Choose your semester',
          subtitle: 'Last step — pick the semester you are studying in.',
          child: _OnboardingDropdown(
            label: 'Semester',
            value: _semester,
            hint: 'Select semester',
            items: _semesters,
            onChanged: (String? v) => setState(() => _semester = v),
          ),
        );
    }
  }
}

/// Onboarding header: brand mark, step counter and a progress rail.
class _Header extends StatelessWidget {
  final int step;
  final int total;

  const _Header({required this.step, required this.total});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: context.brandGradient,
        ),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(AppRadius.xl),
          bottomRight: Radius.circular(AppRadius.xl),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const AppLogo(size: 40, float: false),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'Get started',
                      style:
                          context.tt.titleLarge!.copyWith(color: Colors.white),
                    ),
                    Text(
                      'Step ${step + 1} of $total',
                      style: context.tt.labelMedium!.copyWith(
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              const FloatingArt(
                intensity: 0.8,
                child: PaperStackArt(
                  size: 84,
                  colors: <Color>[
                    Color(0xFFFFF6EE),
                    Color(0xFFF6DFC9),
                    Color(0xFFE9C3A2),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: List<Widget>.generate(total, (int i) {
              final bool isActive = i == step;
              final bool isDone = i < step;
              return Expanded(
                child: AnimatedContainer(
                  duration: AppMotion.adaptive(context, AppMotion.base),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: 6,
                  decoration: BoxDecoration(
                    color: isActive || isDone
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.28),
                    borderRadius: AppRadius.all(AppRadius.pill),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _StepBody extends StatelessWidget {
  final Widget child;
  final IconData icon;
  final String title;
  final String subtitle;

  const _StepBody({
    super.key,
    required this.child,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            width: 64,
            height: 64,
            margin: const EdgeInsets.only(bottom: AppSpacing.lg),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  AppColors.brand.withValues(alpha: 0.24),
                  AppColors.brand.withValues(alpha: 0.08),
                ],
              ),
              borderRadius: AppRadius.all(AppRadius.lg),
            ),
            child: AppIcon(icon, color: AppColors.brand, size: 30),
          ),
          Text(title, style: context.tt.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle,
            style: context.tt.bodyMedium!.copyWith(color: context.muted),
          ),
          const SizedBox(height: AppSpacing.xl),
          child,
        ],
      ),
    );
  }
}

class _EnrollmentQuickFill extends StatelessWidget {
  final TextEditingController controller;
  final String? error;
  final ValueChanged<String> onApply;

  const _EnrollmentQuickFill({
    required this.controller,
    required this.error,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.cs.surface,
        borderRadius: AppRadius.all(AppRadius.md),
        border: Border.all(color: context.outlineSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const AppIcon(
                Icons.auto_awesome_rounded,
                size: 16,
                color: AppColors.success,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Have your enrollment number?',
                style: context.tt.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  autocorrect: false,
                  onSubmitted: onApply,
                  decoration: const InputDecoration(
                    labelText: 'Enrollment number',
                    hintText: '21-663-03-16-001',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: 54,
                height: 54,
                child: OutlinedButton(
                  onPressed: () => onApply(controller.text),
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    shape: const CircleBorder(),
                    side: BorderSide(color: context.outlineSoft),
                  ),
                  child: const AppIcon(Icons.arrow_forward_rounded),
                ),
              ),
            ],
          ),
          if (error != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              error!,
              style: context.tt.bodySmall!.copyWith(color: AppColors.danger),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Local decode only — no password, no personal lookup.',
            style: context.tt.labelSmall!.copyWith(color: context.muted),
          ),
        ],
      ),
    );
  }
}

class _OnboardingDropdown extends StatelessWidget {
  final String label;
  final String? value;
  final String hint;
  final List<Map<String, String>> items;
  final ValueChanged<String?> onChanged;

  const _OnboardingDropdown({
    required this.label,
    required this.value,
    required this.hint,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    String? selectedName;
    for (final Map<String, String> item in items) {
      if (item['ID'] == value) {
        selectedName = item['NAME'];
        break;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          label,
          style: context.tt.labelMedium!.copyWith(color: context.muted),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          decoration: BoxDecoration(
            color: context.cs.surface,
            borderRadius: AppRadius.all(AppRadius.md),
            border: Border.all(color: context.outlineSoft),
          ),
          child: DropdownButtonFormField<String>(
            initialValue: value,
            hint: Text(
              hint,
              style: context.tt.bodyMedium!.copyWith(color: context.muted),
            ),
            isExpanded: true,
            icon: const AppIcon(Icons.keyboard_arrow_down_rounded),
            borderRadius: AppRadius.all(AppRadius.md),
            decoration: const InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: EdgeInsets.symmetric(vertical: AppSpacing.md),
            ),
            items: items
                .map(
                  (Map<String, String> item) => DropdownMenuItem<String>(
                    value: item['ID'],
                    child: Text(
                      item['NAME'] ?? '',
                      style: context.tt.bodyMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: onChanged,
          ),
        ),
        if (selectedName != null && selectedName.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              const AppIcon(
                Icons.check_circle_rounded,
                size: 14,
                color: AppColors.success,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Selected: $selectedName',
                style: context.tt.labelSmall!.copyWith(color: context.muted),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _RoundButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 54,
      height: 54,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          shape: const CircleBorder(),
          side: BorderSide(color: context.outlineSoft),
        ),
        child: AppIcon(icon, color: context.cs.onSurface),
      ),
    );
  }
}

class _ContinueButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool enabled;
  final bool busy;
  final VoidCallback onTap;

  const _ContinueButton({
    required this.label,
    required this.icon,
    required this.enabled,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color foreground = enabled ? Colors.white : context.muted;
    return SizedBox(
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: enabled
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: context.ctaGradient,
                )
              : null,
          color: enabled ? null : context.surfaceAlt,
          borderRadius: AppRadius.all(AppRadius.md),
          boxShadow: enabled ? context.shadow1 : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: AppRadius.all(AppRadius.md),
            onTap: enabled && !busy ? onTap : null,
            child: Center(
              child: busy
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: foreground,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (icon != null) ...<Widget>[
                          AppIcon(icon, color: foreground, size: 19),
                          const SizedBox(width: AppSpacing.sm),
                        ],
                        Text(
                          label,
                          style: context.tt.titleSmall!
                              .copyWith(color: foreground),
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
