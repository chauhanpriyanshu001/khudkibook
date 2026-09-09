// ignore_for_file: public_member_api_docs, sort_constructors_first

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:khudkibook/main.dart';
import 'package:khudkibook/models/catalog_models.dart';
import 'package:khudkibook/screens/home/home_screen.dart';
import 'package:khudkibook/services/catalog_service.dart';
import 'package:velocity_x/velocity_x.dart';

class DropDownPage extends StatefulWidget {
  const DropDownPage({super.key});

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

  final CatalogService _catalogService = CatalogService();
  UniversityCatalog? _catalog;
  bool _catalogLoading = true;
  String? _catalogError;

  List<Map<String, String>> get _universities {
    final catalog = _catalog;
    if (catalog == null) return const [];
    return catalog.universityDropdownItems();
  }

  List<Map<String, String>> get _courses {
    final catalog = _catalog;
    if (catalog == null) return const [];
    return catalog.courseDropdownItems(_university);
  }

  List<Map<String, String>> get _branches {
    final catalog = _catalog;
    if (catalog == null) return const [];
    return catalog.branchDropdownItems(
      universityRef: _university,
      courseId: _course,
    );
  }

  List<Map<String, String>> get _semesters {
    final catalog = _catalog;
    if (catalog == null) return const [];
    return catalog.semesterDropdownItems(
      universityRef: _university,
      courseId: _course,
      branchName: _branch,
    );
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

  Future<void> _loadCatalog() async {
    setState(() {
      _catalogLoading = true;
      _catalogError = null;
    });
    try {
      final catalog = await _catalogService.loadCatalog();
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _university ??= catalog.defaultUniversityRef();
        final courses =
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
    if (_step < 2) {
      setState(() => _step++);
      return;
    }
    await _finish();
  }

  void _back() {
    if (_step > 0) setState(() => _step--);
  }

  Future<void> _saveProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'university': _university,
      'course': _course,
      'branch': _branch,
      'branchSlug': _branchSlug,
      'semester': _semester,
    }, SetOptions(merge: true));
  }

  Future<void> _finish() async {
    if (_saving) return;
    _saving = true;
    setState(() {});

    await _saveProfile();

    globalBranch = _branch!;
    globalSemester = _semester!;
    if (_branchSlug != null && _branchSlug!.isNotEmpty) {
      globalBranchSlug = _branchSlug!;
    }

    final urlPrefix = _catalog?.urlPrefixFor(_university, _course) ?? '';

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => HomeScreen(
          branch: _branch!,
          branchSlug: _branchSlug ?? '',
          semester: _semester!,
          urlPrefix: urlPrefix,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = context.primaryColor;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            'Get Started'.text.bold.color(primary).xl2.make(),
            'Step ${_step + 1} of $_totalSteps'
                .text
                .xs
                .color(primary.withValues(alpha: 0.5))
                .make(),
          ],
        ),
        backgroundColor: context.canvasColor,
        elevation: 0.0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StepIndicator(step: _step, total: _totalSteps),
              const SizedBox(height: 24),
              Expanded(
                child: _catalogLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _catalogError != null
                        ? _buildError(context)
                        : AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0.08, 0),
                                  end: Offset.zero,
                                ).animate(animation),
                                child: child,
                              ),
                            ),
                            child: _buildStep(context),
                          ),
              ),
              if (_catalogLoading == false) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (_step > 0)
                      OutlinedButton(
                        onPressed: _saving ? null : _back,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(52, 52),
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Icon(Icons.arrow_back_rounded),
                      ),
                    if (_step > 0) const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 54,
                        child: ElevatedButton(
                          onPressed: _canContinue && !_saving ? _next : null,
                          style: ElevatedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: _saving
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (_step == 2) ...[
                                      const Icon(Icons.rocket_launch_rounded),
                                      const SizedBox(width: 8),
                                    ],
                                    Text(
                                      _step == 2
                                          ? 'Start Learning'
                                          : 'Continue',
                                    ).text.xl.make(),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.cloud_off_rounded,
                size: 42, color: Colors.orange),
          ),
          const SizedBox(height: 16),
          'Could not load the education catalog'
              .text
              .xl2
              .center
              .bold
              .color(context.primaryColor)
              .make(),
          const SizedBox(height: 8),
          'Check your connection and try again.'
              .text
              .center
              .color(context.primaryColor.withValues(alpha: 0.6))
              .make(),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _loadCatalog,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildStep(BuildContext context) {
    switch (_step) {
      case 0:
        return _StepBody(
          key: const ValueKey('step0'),
          icon: Icons.school_rounded,
          title: 'Choose your program',
          subtitle: 'Pick the university and course you are enrolled in.',
          child: Column(
            children: [
              _OnboardingDropdown(
                label: 'University',
                value: _university,
                hint: 'Select University',
                items: _universities,
                onChanged: (v) => setState(() {
                  _university = v;
                  _course = null;
                  _branch = null;
                  _semester = null;
                }),
              ),
              const SizedBox(height: 14),
              _OnboardingDropdown(
                label: 'Course',
                value: _course,
                hint: 'Select Course',
                items: _courses,
                onChanged: (v) => setState(() {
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
          key: const ValueKey('step1'),
          icon: Icons.account_tree_rounded,
          title: 'Choose your branch',
          subtitle: 'Study material will be matched to this branch.',
          child: _OnboardingDropdown(
            label: 'Branch',
            value: _branch,
            hint: 'Select Branch',
            items: _branches,
            onChanged: (v) {
              String? slug;
              for (final e in _branches) {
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
          key: const ValueKey('step2'),
          icon: Icons.format_list_numbered_rounded,
          title: 'Choose your semester',
          subtitle: 'Last step — pick the semester you are studying in.',
          child: _OnboardingDropdown(
            label: 'Semester',
            value: _semester,
            hint: 'Select Semester',
            items: _semesters,
            onChanged: (v) => setState(() => _semester = v),
          ),
        );
    }
  }
}

class _StepIndicator extends StatelessWidget {
  final int step;
  final int total;

  const _StepIndicator({required this.step, required this.total});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(total, (i) {
        final isActive = i == step;
        final isDone = i < step;
        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            height: 6,
            decoration: BoxDecoration(
              color: isActive || isDone
                  ? Colors.orange.shade600
                  : context.isDarkMode
                      ? Colors.white.withValues(alpha: 0.1)
                      : Colors.black.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        );
      }),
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
    final primary = context.primaryColor;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 72,
            height: 72,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.orange.shade400, Colors.deepOrange.shade700],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Icon(icon, color: Colors.white, size: 36),
          ),
          title.text.xl3.bold.color(primary).make(),
          const SizedBox(height: 6),
          subtitle.text.color(primary.withValues(alpha: 0.6)).make(),
          const SizedBox(height: 24),
          child,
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
    final primary = context.primaryColor;
    String? selectedName;
    for (final item in items) {
      if (item['ID'] == value) {
        selectedName = item['NAME'];
        break;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        label.text.sm.bold.color(primary.withValues(alpha: 0.7)).make(),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: primary.withValues(alpha: 0.1)),
          ),
          child: DropdownButtonFormField<String>(
            initialValue: value,
            hint: Text(
              hint,
              style: TextStyle(color: primary.withValues(alpha: 0.5)),
            ),
            isExpanded: true,
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
            decoration: const InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
            ),
            items: items
                .map(
                  (item) => DropdownMenuItem(
                    value: item['ID'],
                    child: Text(
                      item['NAME'] ?? '',
                      style: TextStyle(color: primary),
                    ),
                  ),
                )
                .toList(),
            onChanged: onChanged,
          ),
        ),
        if (selectedName != null && selectedName.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  size: 14, color: Colors.green),
              const SizedBox(width: 6),
              'Selected: $selectedName'
                  .text
                  .xs
                  .color(primary.withValues(alpha: 0.6))
                  .make(),
            ],
          ),
        ],
      ],
    );
  }
}