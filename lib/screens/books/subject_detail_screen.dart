import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:khudkibook/models/book_model.dart';
import 'package:khudkibook/models/contribution.dart';
import 'package:khudkibook/models/subject_model.dart';
import 'package:khudkibook/screens/books/book_detail_screen.dart';
import 'package:khudkibook/services/contributions_repository.dart';
import 'package:khudkibook/services/contributions_service.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/ui.dart';
import 'package:khudkibook/widgets/app_icon.dart';

/// Everything for one subject, grouped by material type.
///
/// Fix in this pass: the cover header and the tab bar were drawn in the same
/// space, so the pills ran straight through the tab labels. The header now
/// reserves the tab bar's height, and the tab bar sits on its own opaque
/// surface so it stays readable over any cover art.
class SubjectDetailScreen extends StatefulWidget {
  final Subject subject;
  final List<Subject> semesterSubjects;
  final List<String> availableSemesters;
  final ValueChanged<String>? onSemesterSelected;
  final int initialTab;
  final ContributionsRepository? contributionsRepository;

  const SubjectDetailScreen({
    super.key,
    required this.subject,
    this.semesterSubjects = const <Subject>[],
    this.availableSemesters = const <String>[],
    this.onSemesterSelected,
    this.initialTab = 0,
    this.contributionsRepository,
  });

  @override
  State<SubjectDetailScreen> createState() => _SubjectDetailScreenState();
}

class _SubjectDetailScreenState extends State<SubjectDetailScreen> {
  static const double _tabBarHeight = 50;

  late Subject _subject = widget.subject;

  late final ContributionsRepository _contributions =
      widget.contributionsRepository ?? ContributionsService();

  List<_MaterialGroup> get _groups {
    final List<_MaterialGroup> groups = <_MaterialGroup>[];
    if (_subject.hasBooks) {
      groups.add(_MaterialGroup(
        label: 'Books',
        type: 'book',
        items: _subject.books,
      ));
    }
    if (_subject.hasSyllabus) {
      groups.add(_MaterialGroup(
        label: 'Syllabus',
        type: 'syllabus',
        items: <SubjectItem>[_subject.syllabus!],
      ));
    }
    if (_subject.hasPapers) {
      groups.add(_MaterialGroup(
        label: 'Papers',
        type: 'paper',
        items: _subject.papers,
      ));
    }
    if (_subject.hasSolutions) {
      groups.add(_MaterialGroup(
        label: 'Solutions',
        type: 'solution',
        items: _subject.solutions,
      ));
    }
    if (_subject.hasGujaratiBooks) {
      groups.add(_MaterialGroup(
        label: 'Gujarati',
        type: 'book',
        items: _subject.gujaratiBooks,
      ));
    }
    if (_subject.code.trim().isNotEmpty) {
      groups.add(const _MaterialGroup(
        label: 'Shared',
        type: 'notes',
        items: <SubjectItem>[],
        isContributions: true,
      ));
    }
    return groups;
  }

  void _openMaterial(SubjectItem item, String type) {
    final BookMaterial material = _subject.toMaterial(item, type);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BookDetailScreen(material: material),
      ),
    );
  }

  Widget _viewFor(_MaterialGroup group) {
    if (group.isContributions) {
      return _ContributionsTab(
        repository: _contributions,
        subjectCode: _subject.code,
        subject: _subject,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: group.items.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (BuildContext context, int index) {
        final SubjectItem item = group.items[index];
        return AppEntrance(
          index: index,
          child: _MaterialTile(
            label: item.label,
            type: group.type,
            onTap: () => _openMaterial(item, group.type),
          ),
        );
      },
    );
  }

  Future<void> _toggleSaved() async {
    final AppState state = context.read<AppState>();
    final bool saved = await state.toggleSaved(
      SavedSubject(
        id: _subject.id,
        name: _subject.name,
        code: _subject.code,
        semester: _subject.semester,
        branchName: _subject.branchName,
        imageUrl: _subject.imageUrl,
      ),
    );
    if (!mounted) return;
    showAppSnack(
      context,
      saved ? 'Pinned to your home screen' : 'Removed from saved',
      icon: saved ? Icons.bookmark_added_rounded : Icons.bookmark_remove_rounded,
    );
  }

  Future<void> _pickSubject() async {
    if (widget.semesterSubjects.length < 2) return;
    final Subject? picked = await showModalBottomSheet<Subject>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text('Switch subject', style: context.tt.titleMedium),
              ),
              ...widget.semesterSubjects.map(
                (Subject s) => ListTile(
                  leading: GradientCover(
                    seed: s.name,
                    size: 40,
                    radius: AppRadius.sm,
                  ),
                  title: Text(s.name, style: context.tt.titleSmall),
                  subtitle: s.code.isEmpty ? null : Text(s.code),
                  trailing: s.id == _subject.id
                      ? AppIcon(Icons.check_circle_rounded,
                          color: context.cs.primary)
                      : null,
                  onTap: () => Navigator.pop(context, s),
                ),
              ),
            ],
          ),
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _subject = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<_MaterialGroup> groups = _groups;
    final AppState state = context.watch<AppState>();
    final bool isSaved = state.isSaved(_subject.id);

    if (groups.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(_subject.name)),
        body: AppEmptyState(
          icon: Icons.inbox_rounded,
          title: 'No materials for this subject yet',
          subtitle:
              'Nothing has been published for ${_subject.name}. Try another '
              'subject from this semester.',
          actionLabel: widget.semesterSubjects.length > 1
              ? 'Choose another subject'
              : null,
          actionIcon: Icons.swap_horiz_rounded,
          onAction:
              widget.semesterSubjects.length > 1 ? _pickSubject : null,
        ),
      );
    }

    final int initialIndex =
        widget.initialTab < groups.length ? widget.initialTab : 0;

    return DefaultTabController(
      length: groups.length,
      initialIndex: initialIndex,
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (BuildContext context, bool innerScrolled) {
            return <Widget>[
              SliverAppBar(
                pinned: true,
                // Cover art + the space the tab bar occupies, so the two never
                // land on top of each other.
                expandedHeight: 248 + _tabBarHeight,
                foregroundColor: Colors.white,
                backgroundColor: context.cs.surface,
                surfaceTintColor: Colors.transparent,
                title: AnimatedOpacity(
                  duration: AppMotion.fast,
                  opacity: innerScrolled ? 1 : 0,
                  child: Text(
                    _subject.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.titleMedium,
                  ),
                ),
                actions: <Widget>[
                  IconButton(
                    tooltip: isSaved ? 'Unpin subject' : 'Pin to home',
                    icon: AnimatedSwitcher(
                      duration: AppMotion.fast,
                      transitionBuilder: (Widget c, Animation<double> a) =>
                          ScaleTransition(scale: a, child: c),
                      child: AppIcon(
                        isSaved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        key: ValueKey<bool>(isSaved),
                      ),
                    ),
                    onPressed: _toggleSaved,
                  ),
                  if (widget.semesterSubjects.length > 1)
                    IconButton(
                      tooltip: 'Switch subject',
                      icon: const AppIcon(Icons.swap_horizontal_circle_rounded),
                      onPressed: _pickSubject,
                    ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: _SubjectHeader(
                    subject: _subject,
                    bottomInset: _tabBarHeight + AppSpacing.lg,
                  ),
                ),
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(_tabBarHeight),
                  child: Container(
                    height: _tabBarHeight,
                    width: double.infinity,
                    color: context.cs.surface,
                    child: TabBar(
                      isScrollable: groups.length > 3,
                      tabAlignment: groups.length > 3
                          ? TabAlignment.start
                          : TabAlignment.fill,
                      labelColor: context.cs.primary,
                      unselectedLabelColor: context.muted,
                      indicatorColor: context.cs.primary,
                      indicatorSize: TabBarIndicatorSize.label,
                      labelStyle: context.tt.labelLarge,
                      tabs: groups
                          .map(
                            (_MaterialGroup g) => Tab(
                              text: g.isContributions
                                  ? g.label
                                  : '${g.label} (${g.items.length})',
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
              ),
            ];
          },
          body: TabBarView(children: groups.map(_viewFor).toList()),
        ),
        bottomNavigationBar: widget.availableSemesters.length > 1 &&
                widget.onSemesterSelected != null
            ? SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.md,
                  ),
                  child: SemesterSelector(
                    semesters: widget.availableSemesters,
                    selected: _subject.semester,
                    onSelected: (String sem) {
                      widget.onSemesterSelected!(sem);
                      Navigator.pop(context);
                    },
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

class _MaterialGroup {
  final String label;
  final String type;
  final List<SubjectItem> items;
  final bool isContributions;

  const _MaterialGroup({
    required this.label,
    required this.type,
    required this.items,
    this.isContributions = false,
  });
}

class _SubjectHeader extends StatelessWidget {
  final Subject subject;
  final double bottomInset;

  const _SubjectHeader({required this.subject, this.bottomInset = 0});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (subject.imageUrl.isNotEmpty)
          CachedNetworkImage(
            imageUrl: subject.imageUrl,
            fit: BoxFit.cover,
            fadeInDuration: AppMotion.base,
            placeholder: (_, __) =>
                GradientCover(seed: subject.name, radius: 0),
            errorWidget: (_, __, ___) =>
                GradientCover(seed: subject.name, radius: 0),
          )
        else
          GradientCover(seed: subject.name, radius: 0),
        // Scrim keeps the title legible over any cover art (contrast).
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Colors.black.withValues(alpha: 0.45),
                Colors.black.withValues(alpha: 0.20),
                Colors.black.withValues(alpha: 0.80),
              ],
            ),
          ),
          child: const SizedBox.expand(),
        ),
        Positioned(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          bottom: bottomInset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                subject.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.tt.headlineSmall!.copyWith(
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  AppPill(
                    label: 'Sem ${subject.semester}',
                    color: Colors.white24,
                    filled: true,
                  ),
                  if (subject.code.isNotEmpty)
                    AppPill(
                      label: subject.code,
                      color: Colors.white24,
                      filled: true,
                    ),
                  if (subject.credit.isNotEmpty)
                    AppPill(
                      label: '${subject.credit} credits',
                      color: Colors.white24,
                      filled: true,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MaterialTile extends StatelessWidget {
  final String label;
  final String type;
  final VoidCallback onTap;

  const _MaterialTile({
    required this.label,
    required this.type,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color color = AppColors.forType(type);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  color.withValues(alpha: 0.26),
                  color.withValues(alpha: 0.10),
                ],
              ),
              borderRadius: AppRadius.all(AppRadius.sm),
            ),
            child: AppIcon(AppColors.iconForType(type), color: color, size: 22),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Text(
              label,
              style: context.tt.titleSmall,
            ),
          ),
          AppIcon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: context.muted,
          ),
        ],
      ),
    );
  }
}

/// Approved student uploads for this subject, read live from Firestore.
class _ContributionsTab extends StatelessWidget {
  final ContributionsRepository repository;
  final String subjectCode;
  final Subject subject;

  const _ContributionsTab({
    required this.repository,
    required this.subjectCode,
    required this.subject,
  });

  String _materialType(Contribution contribution) {
    switch (contribution.type) {
      case ContributionType.pyq:
        return 'paper';
      case ContributionType.paperSolution:
        return 'notes';
      default:
        return contribution.type.key;
    }
  }

  Future<void> _open(BuildContext context, Contribution contribution) async {
    final String url = await repository.downloadUrlFor(contribution);
    if (!context.mounted) return;
    if (url.isEmpty) {
      showAppSnack(
        context,
        'This file is not available yet.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
      return;
    }
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BookDetailScreen(
          material: BookMaterial(
            id: contribution.id,
            name: contribution.title.isNotEmpty
                ? contribution.title
                : contribution.type.label,
            branch: contribution.branch,
            semester: contribution.sem,
            subject: subject.name,
            type: _materialType(contribution),
            description: contribution.description,
            downloadUrl: url,
            viewUrl: url,
            size: contribution.readableSize,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Contribution>>(
      stream: repository.watchApprovedForSubject(subjectCode),
      builder: (BuildContext context, AsyncSnapshot<List<Contribution>> snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return const AppEmptyState(
            icon: Icons.cloud_off_rounded,
            title: 'Could not load shared material',
            subtitle: 'Check your connection and try again.',
          );
        }
        final List<Contribution> items = snap.data ?? const <Contribution>[];
        if (items.isEmpty) {
          return const AppEmptyState(
            icon: Icons.share_rounded,
            title: 'No shared material yet',
            subtitle: 'Approved student uploads for this subject show here.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.lg),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (BuildContext context, int index) {
            final Contribution contribution = items[index];
            return AppEntrance(
              index: index,
              child: _MaterialTile(
                label: contribution.title.isNotEmpty
                    ? contribution.title
                    : contribution.type.label,
                type: _materialType(contribution),
                onTap: () => _open(context, contribution),
              ),
            );
          },
        );
      },
    );
  }
}
