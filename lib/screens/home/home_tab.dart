import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:khudkibook/models/gtu_notification_event.dart';
import 'package:khudkibook/models/subject_model.dart';
import 'package:khudkibook/screens/books/pdf_reader_screen.dart';
import 'package:khudkibook/screens/books/subject_detail_screen.dart';
import 'package:khudkibook/services/ad_service.dart';
import 'package:khudkibook/services/material_service.dart';
import 'package:khudkibook/services/notification_inbox_service.dart';
import 'package:khudkibook/services/reading_progress_service.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/utils/routes.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/custom_drawer.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/gtu_notice_detail_sheet.dart';
import 'package:khudkibook/widgets/paper_art.dart';
import 'package:khudkibook/widgets/skeleton.dart';
import 'package:khudkibook/widgets/ui.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' hide AppState;

/// The home tab — the screen a student lands on every morning.
///
/// It answers four questions in order, without scrolling:
/// *what am I studying* (hero + branch/semester),
/// *where did I stop* (continue reading),
/// *what should I grab* (quick actions),
/// *what are my subjects* (grid).
class HomeTab extends StatefulWidget {
  final String branch;
  final String branchSlug;
  final String semester;
  final String urlPrefix;
  final VoidCallback? onOpenSearch;
  final VoidCallback? onOpenDownloads;
  final ScrollController? scrollController;

  const HomeTab({
    super.key,
    required this.branch,
    required this.branchSlug,
    required this.semester,
    this.urlPrefix = '',
    this.onOpenSearch,
    this.onOpenDownloads,
    this.scrollController,
  });

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final MaterialService _materialService = MaterialService();
  final ReadingProgressService _progressService = ReadingProgressService();
  final AdService _adService = AdService();
  final AdBannerController _bannerController = AdBannerController();

  List<Subject>? _subjects;
  List<String> _availableSemesters = const <String>[];
  List<ReadingProgress> _continueReading = const <ReadingProgress>[];
  late String _semester = widget.semester;
  bool _loading = true;
  String? _error;

  String get _branchSlug =>
      widget.branchSlug.isEmpty ? 'it' : widget.branchSlug;

  @override
  void initState() {
    super.initState();
    _bannerController.load();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final AppState state = context.read<AppState>();
      state.hydrateProfile(
        branch: widget.branch,
        branchSlug: widget.branchSlug,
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
    _bannerController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await _materialService.ensureCatalog();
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
          await _progressService.recent(limit: 6);
      if (!mounted) return;
      setState(() {
        _subjects = subjects;
        _availableSemesters = semesters;
        _continueReading = progress;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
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
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => SubjectDetailScreen(
              subject: subject,
              semesterSubjects: _subjects ?? const <Subject>[],
              availableSemesters: _availableSemesters,
            ),
          ),
        )
        .then((_) => _refreshProgress());
  }

  Future<void> _refreshProgress() async {
    final List<ReadingProgress> progress =
        await _progressService.recent(limit: 6);
    if (!mounted) return;
    setState(() => _continueReading = progress);
  }

  int get _bookCount => (_subjects ?? const <Subject>[])
      .fold<int>(0, (int sum, Subject s) => sum + s.books.length);

  int get _paperCount => (_subjects ?? const <Subject>[])
      .fold<int>(0, (int sum, Subject s) => sum + s.papers.length);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const CustomDrawer(),
      backgroundColor: context.canvas,
      body: RefreshIndicator(
        onRefresh: _load,
        color: context.cs.primary,
        child: CustomScrollView(
          controller: widget.scrollController,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: <Widget>[
            HomeHeroAppBar(
              branch: widget.branch,
              semester: _semester,
              subjectCount: (_subjects ?? const <Subject>[]).length,
              bookCount: _bookCount,
              paperCount: _paperCount,
              name: context.watch<AppState>().firstName,
              onOpenDownloads: widget.onOpenDownloads,
            ),
            SliverToBoxAdapter(
              child: _SearchEntry(onTap: widget.onOpenSearch),
            ),
            SliverToBoxAdapter(child: _NoticeUpdates()),
            if (_availableSemesters.length > 1)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: SemesterSelector(
                    semesters: _availableSemesters,
                    selected: _semester,
                    onSelected: _onSemesterSelected,
                  ),
                ),
              ),
            if (_continueReading.isNotEmpty)
              SliverToBoxAdapter(
                child: _ContinueReadingRail(
                  items: _continueReading,
                  onOpen: (ReadingProgress p) {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PdfReaderRoute(p: p),
                      ),
                    );
                  },
                ),
              ),
            _buildSavedRail(),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xxl,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: SectionHeader(
                  title: 'Your subjects',
                  subtitle: _semester.isEmpty
                      ? null
                      : 'Semester $_semester · ${widget.branch}',
                  actionLabel: _subjects?.isEmpty ?? true ? null : 'Refresh',
                  onAction: _subjects?.isEmpty ?? true ? null : _load,
                ),
              ),
            ),
            _buildSubjectSlivers(),
            _buildBanner(),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxl)),
          ],
        ),
      ),
    );
  }

  /// Banner ad, rendered inline at the end of the feed.
  ///
  /// The ad is mounted only once it has loaded, and it keeps a stable key so
  /// the underlying platform view is created once instead of being rebuilt
  /// (which Android rejects with *"Trying to create an already created
  /// platform view"*).
  Widget _buildBanner() {
    return SliverToBoxAdapter(
      child: ValueListenableBuilder<BannerAd?>(
        valueListenable: _bannerController.ad,
        builder: (BuildContext context, BannerAd? ad, Widget? child) {
          if (ad == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              0,
            ),
            child: SizedBox(
              height: 54,
              child: Center(
                child: AdWidget(ad: ad, key: const ValueKey<String>('home-banner')),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSavedRail() {
    final AppState state = context.watch<AppState>();
    final List<SavedSubject> saved = state.saved;
    if (saved.isEmpty) return const SliverToBoxAdapter();
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: SectionHeader(
                title: 'Saved subjects',
                subtitle: 'Pinned for quick access',
              ),
            ),
            SizedBox(
              height: 96,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: AppSpacing.page,
                itemCount: saved.length,
                separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
                itemBuilder: (BuildContext context, int index) {
                  final SavedSubject item = saved[index];
                  return _SavedCard(
                    subject: item,
                    onTap: () => _openSavedSubject(item),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openSavedSubject(SavedSubject saved) {
    final List<Subject> subjects = _subjects ?? const <Subject>[];
    final Subject? match = subjects.cast<Subject?>().firstWhere(
          (Subject? s) => s?.name == saved.name,
          orElse: () => null,
        );
    if (match != null) {
      _openSubject(match);
      return;
    }
    _materialService
        .getSubjects(
          branchSlug: saved.branchName.isEmpty ? _branchSlug : _branchSlug,
          semester: saved.semester,
          branchName: saved.branchName,
        )
        .then((List<Subject> found) {
      if (!mounted || found.isEmpty) return;
      final Subject? hit = found.cast<Subject?>().firstWhere(
            (Subject? s) => s?.name == saved.name,
            orElse: () => null,
          );
      if (hit != null) _openSubject(hit);
    });
  }

  Widget _buildSubjectSlivers() {
    if (_loading) {
      return const SliverToBoxAdapter(child: SkeletonSubjectGrid());
    }
    if (_error != null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: AppErrorState(
            message: _error!,
            onRetry: _load,
          ),
        ),
      );
    }
    final List<Subject> subjects = _subjects ?? const <Subject>[];
    if (subjects.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: AppEmptyState(
            icon: Icons.auto_stories_rounded,
            title: 'Nothing published yet',
            subtitle:
                'The university has not uploaded material for this branch and '
                'semester. Try another semester or branch.',
            actionLabel: 'Try another semester',
            actionIcon: Icons.swap_horiz_rounded,
            onAction: () {
              if (_availableSemesters.length > 1) {
                final int next = _availableSemesters.indexOf(_semester) + 1;
                _onSemesterSelected(
                  _availableSemesters[next % _availableSemesters.length],
                );
              }
            },
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: AppSpacing.md,
          crossAxisSpacing: AppSpacing.md,
          mainAxisExtent: 236,
        ),
        delegate: SliverChildBuilderDelegate(
          (BuildContext context, int index) {
            final Subject subject = subjects[index];
            return RepaintBoundary(
              child: AppEntrance(
                index: index,
                child: _SubjectCard(
                  subject: subject,
                  onTap: () => _openSubject(subject),
                ),
              ),
            );
          },
          childCount: subjects.length,
        ),
      ),
    );
  }
}

/// Small helper so the continue-reading rail can open a saved PDF without
/// duplicating the route construction.
class PdfReaderRoute extends StatelessWidget {
  final ReadingProgress p;

  const PdfReaderRoute({super.key, required this.p});

  @override
  Widget build(BuildContext context) {
    return PdfReaderScreen(
      title: p.title,
      filePath: p.filePath,
      initialPage: p.page,
    );
  }
}

// ---------------------------------------------------------------------------
// Hero
// ---------------------------------------------------------------------------

class HomeHeroAppBar extends StatelessWidget {
  final String branch;
  final String semester;
  final int subjectCount;
  final int bookCount;
  final int paperCount;
  final String name;
  final VoidCallback? onOpenDownloads;

  static const double expandedHeight = 268;

  const HomeHeroAppBar({
    super.key,
    required this.branch,
    required this.semester,
    required this.subjectCount,
    required this.bookCount,
    required this.paperCount,
    this.name = '',
    this.onOpenDownloads,
  });

  static String greeting() {
    final int hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    if (hour < 21) return 'Good evening';
    return 'Studying late';
  }

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      expandedHeight: expandedHeight,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: context.canvas,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Colors.white,
      leading: Builder(
        builder: (BuildContext context) => IconButton(
          icon: const AppIcon(Icons.segment_rounded),
          tooltip: 'Menu',
          onPressed: () => Scaffold.of(context).openDrawer(),
        ),
      ),
      actions: <Widget>[
        IconButton(
          icon: const AppIcon(Icons.notifications_none_rounded),
          tooltip: 'Notifications',
          onPressed: () =>
              Navigator.of(context).pushNamed(MyRoutes.notifications),
        ),
        IconButton(
          icon: const AppIcon(Icons.bookmarks_outlined),
          tooltip: 'Saved library',
          onPressed: onOpenDownloads,
        ),
        const SizedBox(width: 4),
      ],
      flexibleSpace: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double collapsed = kToolbarHeight + MediaQuery.paddingOf(context).top;
          final double t = ((expandedHeight - constraints.maxHeight) /
                  (collapsed == 0 ? 1 : collapsed))
              .clamp(0.0, 1.0);

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // The clay panel that scrolls away.
              Opacity(
                opacity: 1 - (t * 0.9).clamp(0.0, 1.0),
                child: HomeHeroPanel(
                  branch: branch,
                  semester: semester,
                  subjectCount: subjectCount,
                  bookCount: bookCount,
                  paperCount: paperCount,
                  name: name,
                ),
              ),
              // Compact bar that fades in as the hero collapses.
              Opacity(
                opacity: t,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: SizedBox(
                    height: kToolbarHeight,
                    child: Row(
                      children: <Widget>[
                        const SizedBox(width: 56),
                        Expanded(
                          child: Text(
                            'Khudkibook',
                            style: context.tt.titleLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 104),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class HomeHeroPanel extends StatelessWidget {
  final String branch;
  final String semester;
  final int subjectCount;
  final int bookCount;
  final int paperCount;
  final String name;

  const HomeHeroPanel({
    super.key,
    required this.branch,
    required this.semester,
    required this.subjectCount,
    required this.bookCount,
    required this.paperCount,
    required this.name,
  });

  @override
  Widget build(BuildContext context) {
    final List<Color> gradient = context.brandGradient;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(
        bottom: Radius.circular(AppRadius.xl),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradient,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Soft light bloom behind the artwork.
            Positioned(
              right: -40,
              top: -30,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.10),
                ),
              ),
            ),
            Positioned(
              left: -60,
              bottom: -70,
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            // The hero content is anchored to the bottom of the panel and
            // keeps its natural height. The flexible space shrinks while the
            // app bar collapses, so the content is laid out with an unbounded
            // height and clipped by the panel instead of being squeezed into
            // a box that is too small for it.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: 0,
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final double titleWidth = (constraints.maxWidth -
                          AppSpacing.xl -
                          AppSpacing.lg -
                          128 -
                          AppSpacing.md)
                      .clamp(0.0, constraints.maxWidth)
                      .toDouble();
                  return UnconstrainedBox(
                    alignment: Alignment.bottomLeft,
                    constrainedAxis: Axis.horizontal,
                    clipBehavior: Clip.hardEdge,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.xl,
                        0,
                        AppSpacing.lg,
                        AppSpacing.xl,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            name.isEmpty
                                ? HomeHeroAppBar.greeting()
                                : '${HomeHeroAppBar.greeting()}, $name',
                            style: context.tt.bodyMedium!.copyWith(
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          SizedBox(
                            width: titleWidth,
                            child: Text(
                              branch,
                              style: context.tt.displaySmall!.copyWith(
                                color: Colors.white,
                                height: 1.05,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            children: <Widget>[
                              AppPill(
                                label: 'Semester $semester',
                                icon: Icons.school_outlined,
                                color: Colors.white,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Flexible(
                                child: AppPill(
                                  label: '$subjectCount subjects',
                                  icon: Icons.menu_book_outlined,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          HomeHeroStats(
                            subjectCount: subjectCount,
                            bookCount: bookCount,
                            paperCount: paperCount,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const Positioned(
              right: AppSpacing.lg,
              top: 40,
              child: FloatingArt(
                intensity: 0.9,
                child: PaperStackArt(
                  size: 128,
                  colors: <Color>[
                    Color(0xFFFFF6EE),
                    Color(0xFFF6DFC9),
                    Color(0xFFE9C3A2),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HomeHeroStats extends StatelessWidget {
  final int subjectCount;
  final int bookCount;
  final int paperCount;

  const HomeHeroStats({
    super.key,
    required this.subjectCount,
    required this.bookCount,
    required this.paperCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: AppRadius.all(AppRadius.lg),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: <Widget>[
          _stat(context, '$subjectCount', 'Subjects'),
          _divider(),
          _stat(context, '$bookCount', 'Books'),
          _divider(),
          _stat(context, '$paperCount', 'Papers'),
        ],
      ),
    );
  }

  Widget _stat(BuildContext context, String value, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            style: context.tt.titleLarge!.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: context.tt.labelSmall!.copyWith(
              color: Colors.white.withValues(alpha: 0.75),
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(
        width: 1,
        height: 30,
        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        color: Colors.white.withValues(alpha: 0.2),
      );
}

// ---------------------------------------------------------------------------
// Search entry
// ---------------------------------------------------------------------------

class _NoticeUpdates extends StatelessWidget {
  final NotificationInboxService _service = NotificationInboxService();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<GtuNotificationEvent>>(
      stream: _service.watch(limit: 3),
      builder: (
        BuildContext context,
        AsyncSnapshot<List<GtuNotificationEvent>> snapshot,
      ) {
        final List<GtuNotificationEvent> events = snapshot.data ?? const <GtuNotificationEvent>[];
        if (events.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: SectionHeader(
                title: 'Latest notices',
                subtitle: 'GTU updates at a glance',
                actionLabel: 'View all',
                onAction: () =>
                    Navigator.of(context).pushNamed(MyRoutes.notifications),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Column(
                children: <Widget>[
                  for (final GtuNotificationEvent event in events)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: AppCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        onTap: () => showGtuNoticeDetails(context, event),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: context.cs.primary.withValues(alpha: 0.12),
                              ),
                              child: AppIcon(
                                Icons.campaign_outlined,
                                size: 17,
                                color: context.cs.primary,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    event.title.isEmpty
                                        ? 'GTU update'
                                        : event.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.tt.titleSmall,
                                  ),
                                  if (event.body.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 4),
                                    Text(
                                      event.body,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.tt.bodySmall!.copyWith(
                                        color: context.muted,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            AppIcon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: context.muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SearchEntry extends StatelessWidget {
  final VoidCallback? onTap;

  const _SearchEntry({this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        0,
      ),
      child: Semantics(
        button: true,
        label: 'Search books, papers and syllabus',
        child: Material(
          color: context.cs.surface,
          borderRadius: AppRadius.all(AppRadius.md),
          child: InkWell(
            borderRadius: AppRadius.all(AppRadius.md),
            onTap: onTap,
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              decoration: BoxDecoration(
                borderRadius: AppRadius.all(AppRadius.md),
                border: Border.all(color: context.outlineSoft),
                boxShadow: context.shadow1,
              ),
              child: Row(
                children: <Widget>[
                  AppIcon(Icons.search_rounded, color: context.cs.primary),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      'Search subjects, books, papers…',
                      style: context.tt.bodyMedium!.copyWith(
                        color: context.muted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: context.surfaceAlt,
                      borderRadius: AppRadius.all(AppRadius.pill),
                    ),
                    child: AppIcon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: context.muted,
                    ),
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

// ---------------------------------------------------------------------------
// Continue reading
// ---------------------------------------------------------------------------

class _ContinueReadingRail extends StatelessWidget {
  final List<ReadingProgress> items;
  final ValueChanged<ReadingProgress> onOpen;

  const _ContinueReadingRail({
    required this.items,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: SectionHeader(
              title: 'Pick up where you left off',
              subtitle: 'Your offline reading, resumed in one tap',
            ),
          ),
          SizedBox(
            height: 150,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: AppSpacing.page,
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
              itemBuilder: (BuildContext context, int index) {
                final ReadingProgress item = items[index];
                return RepaintBoundary(
                  child: AppEntrance(
                    index: index,
                    child: _ContinueCard(
                      progress: item,
                      onTap: () => onOpen(item),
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
}

class _ContinueCard extends StatelessWidget {
  final ReadingProgress progress;
  final VoidCallback onTap;

  const _ContinueCard({required this.progress, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final double fraction = progress.fraction;
    return SizedBox(
      width: 250,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.md),
        radius: AppRadius.lg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                GradientCover(
                  seed: progress.title,
                  icon: Icons.picture_as_pdf_rounded,
                  size: 38,
                  radius: AppRadius.sm,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    progress.title,
                    style: context.tt.titleSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Row(
              children: <Widget>[
                Expanded(
                  child: ClipRRect(
                    borderRadius: AppRadius.all(AppRadius.pill),
                    child: LinearProgressIndicator(
                      value: fraction,
                      minHeight: 6,
                      backgroundColor: context.surfaceAlt,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${progress.percent}%',
                  style: context.tt.labelSmall!.copyWith(
                    color: context.cs.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Page ${progress.page} of ${progress.totalPages}',
              style: context.tt.labelSmall!.copyWith(color: context.muted),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Saved subjects
// ---------------------------------------------------------------------------

class _SavedCard extends StatelessWidget {
  final SavedSubject subject;
  final VoidCallback onTap;

  const _SavedCard({required this.subject, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 196,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        radius: AppRadius.md,
        child: Row(
          children: <Widget>[
            GradientCover(
              seed: subject.name,
              size: 40,
              radius: AppRadius.sm,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    subject.name,
                    style: context.tt.labelMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Sem ${subject.semester}',
                    style: context.tt.labelSmall!.copyWith(color: context.muted),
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

// ---------------------------------------------------------------------------
// Subject card
// ---------------------------------------------------------------------------

class _SubjectCard extends StatelessWidget {
  final Subject subject;
  final VoidCallback onTap;

  const _SubjectCard({required this.subject, required this.onTap});

  int get _itemCount =>
      subject.books.length +
      subject.gujaratiBooks.length +
      subject.papers.length +
      (subject.hasSyllabus ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final List<Color> gradient = AppColors.coverGradientFor(subject.name);
    final String? artwork = _meaningfulArtwork(subject.imageUrl);

    return Semantics(
      button: true,
      label: '${subject.name}, $_itemCount materials',
      child: AppCard(
        onTap: onTap,
        padding: EdgeInsets.zero,
        radius: AppRadius.lg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              height: 116,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  if (artwork != null)
                    CachedNetworkImage(
                      imageUrl: artwork,
                      fit: BoxFit.cover,
                      fadeInDuration: AppMotion.base,
                      placeholder: (_, __) => _CoverGradient(gradient: gradient),
                      errorWidget: (_, __, ___) =>
                          _CoverGradient(gradient: gradient),
                    )
                  else
                    _CoverGradient(gradient: gradient),
                  // Scrim so the overlay pill always reads.
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          Color(0x00000000),
                          Color(0x59000000),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: AppSpacing.sm,
                    top: AppSpacing.sm,
                    child: AppPill(
                      label: 'Sem ${subject.semester}',
                      color: Colors.black.withValues(alpha: 0.55),
                      filled: true,
                    ),
                  ),
                  if (subject.hasPapers)
                    Positioned(
                      right: AppSpacing.sm,
                      top: AppSpacing.sm,
                      child: AppPill(
                        label: '${subject.papers.length}',
                        icon: Icons.edit_note_rounded,
                        color: Colors.white,
                        filled: true,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      subject.name,
                      style: context.tt.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Spacer(),
                    Row(
                      children: <Widget>[
                        AppIcon(
                          Icons.layers_rounded,
                          size: 14,
                          color: context.muted,
                        ),
                        const SizedBox(width: AppSpacing.xs + 1),
                        Expanded(
                          child: Text(
                            '$_itemCount items',
                            style: context.tt.labelSmall!.copyWith(
                              color: context.muted,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (subject.code.isNotEmpty)
                          Text(
                            subject.code,
                            style: context.tt.labelSmall!.copyWith(
                              color: context.muted,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoverGradient extends StatelessWidget {
  final List<Color> gradient;

  const _CoverGradient({required this.gradient});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradient,
        ),
      ),
      child: Center(
        child: AppIcon(
          Icons.auto_stories_rounded,
          size: 34,
          color: Colors.white.withValues(alpha: 0.9),
        ),
      ),
    );
  }
}

/// The catalog reuses one placeholder artwork for ~98% of subjects, so using
/// it as the card cover made every subject look identical. Only genuinely
/// subject-specific artwork is used now; everything else gets a deterministic
/// gradient keyed to the subject name.
String? _meaningfulArtwork(String url) {
  if (url.isEmpty) return null;
  final String lower = url.toLowerCase();
  if (lower.contains('bg.webp') || lower.contains('na.webp')) return null;
  return url;
}
