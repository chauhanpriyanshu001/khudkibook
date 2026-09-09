import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' hide AppState;
import 'package:provider/provider.dart';

import 'package:khudkibook/models/subject_model.dart';
import 'package:khudkibook/screens/books/pdf_reader_screen.dart';
import 'package:khudkibook/screens/books/subject_detail_screen.dart';
import 'package:khudkibook/services/ad_service.dart';
import 'package:khudkibook/services/material_service.dart';
import 'package:khudkibook/services/reading_progress_service.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_logo.dart';
import 'package:khudkibook/widgets/custom_drawer.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/skeleton.dart';
import 'package:khudkibook/widgets/ui.dart';

/// Personalised home.
///
/// Principles applied:
/// * **Recognition over recall** — a greeting with the student's name, their
///   branch and semester always visible, and subject covers instead of text.
/// * **Continuity** — "Pick up where you left off" restores the exact page.
/// * **User control** — semester switching is a one-tap chip row, not a
///   buried settings screen.
/// * **Progressive disclosure** — saved subjects and quick actions sit above
///   the full grid so the common path is short.
class HomeTab extends StatefulWidget {
  final String branch;
  final String branchSlug;
  final String semester;
  final String urlPrefix;
  final VoidCallback? onOpenSearch;
  final VoidCallback? onOpenDownloads;

  const HomeTab({
    super.key,
    required this.branch,
    required this.branchSlug,
    required this.semester,
    this.urlPrefix = '',
    this.onOpenSearch,
    this.onOpenDownloads,
  });

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final MaterialService _materialService = MaterialService();
  final ReadingProgressService _progressService = ReadingProgressService();
  final AdService _adService = AdService();

  BannerAd? _bannerAd;
  List<Subject>? _subjects;
  List<String> _availableSemesters = const <String>[];
  List<ReadingProgress> _continueReading = const <ReadingProgress>[];
  late String _semester = widget.semester;
  bool _loading = true;
  String? _error;
  final String _query = '';

  String get _branchSlug =>
      widget.branchSlug.isEmpty ? 'it' : widget.branchSlug;

  @override
  void initState() {
    super.initState();
    _initBannerAd();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final AppState state = context.read<AppState>();
      state.hydrateProfile(
        branch: widget.branch,
        branchSlug: _branchSlug,
        semester: widget.semester,
        urlPrefix: widget.urlPrefix,
      );
      if (state.semester.isNotEmpty && state.semester != _semester) {
        setState(() => _semester = state.semester);
        _load();
      }
    });
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  void _initBannerAd() {
    try {
      _bannerAd = _adService.createBannerAd()..load();
    } catch (e) {
      debugPrint('Banner load error: $e');
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<Subject> subjects = await _materialService.getSubjects(
        branchSlug: _branchSlug,
        semester: _semester,
        branchName: widget.branch,
        urlPrefix: widget.urlPrefix,
      );
      final List<String> semesters =
          await _materialService.getAvailableSemesters(
        _branchSlug,
        urlPrefix: widget.urlPrefix,
      );
      final List<ReadingProgress> progress =
          await _progressService.recent(limit: 5);
      if (!mounted) return;
      setState(() {
        _subjects = subjects;
        _availableSemesters = semesters;
        _continueReading = progress;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _onSemesterSelected(String semester) async {
    if (semester == _semester) return;
    setState(() => _semester = semester);
    await context.read<AppState>().setSemester(semester);
    await _load();
  }

  void _openSubject(Subject subject) {
    _adService.showInterstitialAd();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SubjectDetailScreen(
          subject: subject,
          semesterSubjects: _subjects ?? const <Subject>[],
          availableSemesters: _availableSemesters,
          onSemesterSelected: _onSemesterSelected,
        ),
      ),
    );
  }

  List<Subject> get _visibleSubjects {
    final List<Subject> all = _subjects ?? const <Subject>[];
    if (_query.trim().isEmpty) return all;
    final String q = _query.trim().toLowerCase();
    return all
        .where((s) =>
            s.name.toLowerCase().contains(q) ||
            s.code.toLowerCase().contains(q))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = context.watch<AppState>();

    return Scaffold(
      drawer: const CustomDrawer(),
      body: SafeArea(
        top: false,
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: <Widget>[
              _buildAppBar(state),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.lg,
                  ),
                  child: _SearchEntry(onTap: widget.onOpenSearch),
                ),
              ),
              if (_availableSemesters.length > 1)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                    child: SemesterSelector(
                      semesters: _availableSemesters,
                      selected: _semester,
                      onSelected: _onSemesterSelected,
                    ),
                  ),
                ),
              if (_continueReading.isNotEmpty)
                SliverToBoxAdapter(child: _buildContinueReading()),
              if (state.saved.isNotEmpty)
                SliverToBoxAdapter(child: _buildSaved(state)),
              SliverToBoxAdapter(child: _buildQuickActions()),
              ..._buildSubjectSlivers(),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.xxl),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _bannerAd == null
          ? null
          : SizedBox(
              height: 52,
              child: Center(child: AdWidget(ad: _bannerAd!)),
            ),
    );
  }

  // ------------------------------------------------------------------ header
  Widget _buildAppBar(AppState state) {
    final String hour = _greeting();
    return SliverAppBar(
      pinned: true,
      expandedHeight: 148,
      backgroundColor: context.cs.surface,
      surfaceTintColor: Colors.transparent,
      leading: Builder(
        builder: (BuildContext context) => IconButton(
          icon: const Icon(Icons.menu_rounded),
          tooltip: 'More',
          onPressed: () => Scaffold.of(context).openDrawer(),
        ),
      ),
      actions: <Widget>[
        IconButton(
          icon: const Icon(Icons.download_outlined),
          tooltip: 'Offline library',
          onPressed: widget.onOpenDownloads,
        ),
        const SizedBox(width: AppSpacing.xs),
      ],
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.only(
          left: AppSpacing.lg,
          bottom: AppSpacing.md,
          right: AppSpacing.lg,
        ),
        title: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool collapsed = constraints.maxHeight < 70;
            if (collapsed) {
              return Row(
                children: <Widget>[
                  const AppLogo(size: 26),
                  const SizedBox(width: AppSpacing.sm),
                  Text('Khudkibook', style: context.tt.titleMedium),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                Text(
                  '$hour, ${state.firstName}',
                  style: context.tt.bodyMedium!.copyWith(color: context.muted),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  widget.branch.isEmpty ? 'Your studies' : widget.branch,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: <Widget>[
                    AppPill(label: 'Semester $_semester'),
                    const SizedBox(width: AppSpacing.sm),
                    if (_subjects != null)
                      AppPill(
                        label: '${_subjects!.length} subjects',
                        color: AppColors.info,
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static String _greeting() {
    final int h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    if (h < 21) return 'Good evening';
    return 'Studying late';
  }

  // -------------------------------------------------------- continue reading
  Widget _buildContinueReading() {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: AppSpacing.page,
            child: SectionHeader(
              title: 'Pick up where you left off',
              subtitle: 'Your reading is saved automatically',
              actionLabel: 'Library',
              onAction: widget.onOpenDownloads,
            ),
          ),
          SizedBox(
            height: 132,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: AppSpacing.page,
              itemCount: _continueReading.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(width: AppSpacing.md),
              itemBuilder: (BuildContext context, int index) {
                final ReadingProgress item = _continueReading[index];
                return SizedBox(
                  width: 250,
                  child: AppCard(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => PdfReaderScreen(
                          title: item.title,
                          filePath: item.filePath,
                          initialPage: item.page,
                        ),
                      ),
                    ).then((_) => _load()),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            GradientCover(
                              seed: item.title,
                              icon: Icons.menu_book_rounded,
                              size: 40,
                              radius: AppRadius.sm,
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: context.tt.titleSmall,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        ClipRRect(
                          borderRadius: AppRadius.all(AppRadius.pill),
                          child: LinearProgressIndicator(
                            value: item.fraction,
                            minHeight: 6,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          item.totalPages > 0
                              ? 'Page ${item.page} of ${item.totalPages}  ·  ${item.percent}%'
                              : 'Page ${item.page}',
                          style: context.tt.labelSmall!
                              .copyWith(color: context.muted),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ saved
  Widget _buildSaved(AppState state) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: AppSpacing.page,
            child: SectionHeader(
              title: 'Saved subjects',
              subtitle: 'Pinned by you for quick access',
            ),
          ),
          SizedBox(
            height: 96,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: AppSpacing.page,
              itemCount: state.saved.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(width: AppSpacing.md),
              itemBuilder: (BuildContext context, int index) {
                final SavedSubject saved = state.saved[index];
                return SizedBox(
                  width: 200,
                  child: AppCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    onTap: () => _openSavedSubject(saved),
                    child: Row(
                      children: <Widget>[
                        GradientCover(
                          seed: saved.name,
                          size: 44,
                          radius: AppRadius.sm,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Text(
                                saved.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: context.tt.labelMedium,
                              ),
                              Text(
                                'Sem ${saved.semester}',
                                style: context.tt.labelSmall!
                                    .copyWith(color: context.muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _openSavedSubject(SavedSubject saved) {
    final Subject? match = (_subjects ?? const <Subject>[])
        .cast<Subject?>()
        .firstWhere((s) => s?.id == saved.id, orElse: () => null);
    if (match != null) {
      _openSubject(match);
      return;
    }
    // The saved subject belongs to a different semester — switch to it first.
    if (saved.semester.isNotEmpty && saved.semester != _semester) {
      _onSemesterSelected(saved.semester);
      showAppSnack(
        context,
        'Switched to semester ${saved.semester}',
        icon: Icons.swap_horiz_rounded,
      );
    }
  }

  // --------------------------------------------------------- quick actions
  Widget _buildQuickActions() {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: AppSpacing.page,
            child: SectionHeader(title: 'Jump to'),
          ),
          SizedBox(
            height: 88,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: AppSpacing.page,
              children: <Widget>[
                _QuickAction(
                  icon: Icons.assignment_rounded,
                  label: 'Syllabus',
                  color: AppColors.typeSyllabus,
                  onTap: () => _openFirstSubjectTab(1),
                ),
                const SizedBox(width: AppSpacing.md),
                _QuickAction(
                  icon: Icons.edit_note_rounded,
                  label: 'Papers',
                  color: AppColors.typePaper,
                  onTap: () => _openFirstSubjectTab(2),
                ),
                const SizedBox(width: AppSpacing.md),
                _QuickAction(
                  icon: Icons.download_rounded,
                  label: 'Offline',
                  color: AppColors.info,
                  onTap: widget.onOpenDownloads,
                ),
                const SizedBox(width: AppSpacing.md),
                _QuickAction(
                  icon: Icons.search_rounded,
                  label: 'Search all',
                  color: AppColors.typeNotes,
                  onTap: widget.onOpenSearch,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openFirstSubjectTab(int tab) {
    final List<Subject> subjects = _subjects ?? const <Subject>[];
    if (subjects.isEmpty) {
      showAppSnack(context, 'Nothing here yet for this semester.');
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SubjectDetailScreen(
          subject: subjects.first,
          semesterSubjects: subjects,
          availableSemesters: _availableSemesters,
          onSemesterSelected: _onSemesterSelected,
          initialTab: tab,
        ),
      ),
    );
  }

  // --------------------------------------------------------------- subjects
  List<Widget> _buildSubjectSlivers() {
    if (_loading) {
      return <Widget>[
        const SliverToBoxAdapter(child: SkeletonSubjectGrid()),
      ];
    }
    if (_error != null) {
      return <Widget>[
        SliverToBoxAdapter(
          child: AppErrorState(message: _error!, onRetry: _load),
        ),
      ];
    }

    final List<Subject> subjects = _visibleSubjects;
    if (subjects.isEmpty) {
      return <Widget>[
        SliverToBoxAdapter(
          child: AppEmptyState(
            icon: Icons.menu_book_outlined,
            title: 'Nothing for this semester yet',
            subtitle:
                'We could not find materials for ${widget.branch} · Sem $_semester. '
                'Try a different semester, or search everything.',
            actionLabel: 'Refresh',
            onAction: _load,
            secondaryLabel: 'Search all materials',
            onSecondary: widget.onOpenSearch,
          ),
        ),
      ];
    }

    return <Widget>[
      SliverPadding(
        padding: AppSpacing.page,
        sliver: SliverToBoxAdapter(
          child: SectionHeader(
            title: 'Your subjects',
            subtitle: '${subjects.length} in semester $_semester',
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: AppSpacing.md,
            crossAxisSpacing: AppSpacing.md,
            childAspectRatio: 0.78,
          ),
          delegate: SliverChildBuilderDelegate(
            (BuildContext context, int index) {
              final Subject subject = subjects[index];
              return RepaintBoundary(
                child: _SubjectCard(
                  subject: subject,
                  onTap: () => _openSubject(subject),
                ),
              );
            },
            childCount: subjects.length,
          ),
        ),
      ),
    ];
  }
}

class _SearchEntry extends StatelessWidget {
  final VoidCallback? onTap;

  const _SearchEntry({this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Search books, papers and syllabus',
      child: Material(
        color: context.surfaceAlt,
        borderRadius: AppRadius.all(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.all(AppRadius.md),
          child: Container(
            height: AppTouch.minTarget,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            decoration: BoxDecoration(
              borderRadius: AppRadius.all(AppRadius.md),
              border: Border.all(color: context.outlineSoft),
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.search_rounded, size: 20, color: context.muted),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'Search books, papers, syllabus…',
                    style: context.tt.bodyMedium!
                        .copyWith(color: context.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: AppRadius.all(AppRadius.sm),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.tt.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  final Subject subject;
  final VoidCallback onTap;

  const _SubjectCard({required this.subject, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final int count = subject.books.length +
        subject.gujaratiBooks.length +
        subject.papers.length +
        (subject.hasSyllabus ? 1 : 0);

    return Semantics(
      button: true,
      label: '${subject.name}, $count materials',
      child: AppCard(
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  if (subject.imageUrl.isNotEmpty)
                    CachedNetworkImage(
                      imageUrl: subject.imageUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, __) =>
                          GradientCover(seed: subject.name, radius: 0),
                      errorWidget: (_, __, ___) =>
                          GradientCover(seed: subject.name, radius: 0),
                    )
                  else
                    GradientCover(seed: subject.name, radius: 0),
                  Positioned(
                    left: AppSpacing.sm,
                    top: AppSpacing.sm,
                    child: AppPill(
                      label: 'Sem ${subject.semester}',
                      color: Colors.black54,
                      filled: true,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    subject.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.layers_outlined,
                        size: 13,
                        color: context.muted,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          subject.code.isNotEmpty
                              ? '${subject.code} · $count items'
                              : '$count items',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tt.labelSmall!
                              .copyWith(color: context.muted),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
