import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:khudkibook/models/book_model.dart';
import 'package:khudkibook/models/subject_model.dart';
import 'package:khudkibook/screens/books/book_detail_screen.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/ui.dart';

/// Everything for one subject, grouped by material type.
///
/// Before: one long scroll mixing books, Gujarati books, papers and syllabus,
/// so finding "last year's paper" meant scanning the whole page.
/// After: a sticky, collapsing header with the cover and a tab bar per
/// material type — chunking + progressive disclosure. A save (pin) action
/// lives in the header, and switching subject or semester never needs a trip
/// back to Home.
class SubjectDetailScreen extends StatefulWidget {
  final Subject subject;
  final List<Subject> semesterSubjects;
  final List<String> availableSemesters;
  final ValueChanged<String>? onSemesterSelected;
  final int initialTab;

  const SubjectDetailScreen({
    super.key,
    required this.subject,
    this.semesterSubjects = const <Subject>[],
    this.availableSemesters = const <String>[],
    this.onSemesterSelected,
    this.initialTab = 0,
  });

  @override
  State<SubjectDetailScreen> createState() => _SubjectDetailScreenState();
}

class _SubjectDetailScreenState extends State<SubjectDetailScreen> {
  late Subject _subject = widget.subject;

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
    if (_subject.hasGujaratiBooks) {
      groups.add(_MaterialGroup(
        label: 'Gujarati',
        type: 'book',
        items: _subject.gujaratiBooks,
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
      icon: saved ? Icons.push_pin_rounded : Icons.push_pin_outlined,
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
                      ? Icon(Icons.check_rounded, color: context.cs.primary)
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
          icon: Icons.inbox_outlined,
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
                expandedHeight: 230,
                title: innerScrolled
                    ? Text(
                        _subject.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    : null,
                actions: <Widget>[
                  IconButton(
                    tooltip: isSaved ? 'Unpin subject' : 'Pin to home',
                    icon: Icon(
                      isSaved
                          ? Icons.push_pin_rounded
                          : Icons.push_pin_outlined,
                    ),
                    onPressed: _toggleSaved,
                  ),
                  if (widget.semesterSubjects.length > 1)
                    IconButton(
                      tooltip: 'Switch subject',
                      icon: const Icon(Icons.swap_horiz_rounded),
                      onPressed: _pickSubject,
                    ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: _SubjectHeader(subject: _subject),
                ),
                bottom: TabBar(
                  isScrollable: groups.length > 3,
                  tabAlignment:
                      groups.length > 3 ? TabAlignment.start : TabAlignment.fill,
                  labelColor: context.cs.primary,
                  unselectedLabelColor: context.muted,
                  indicatorColor: context.cs.primary,
                  indicatorSize: TabBarIndicatorSize.label,
                  labelStyle: context.tt.labelLarge,
                  tabs: groups
                      .map(
                        (_MaterialGroup g) => Tab(
                          text: '${g.label} (${g.items.length})',
                        ),
                      )
                      .toList(),
                ),
              ),
            ];
          },
          body: TabBarView(
            children: groups
                .map(
                  (_MaterialGroup g) => ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: g.items.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.md),
                    itemBuilder: (BuildContext context, int index) {
                      final SubjectItem item = g.items[index];
                      return _MaterialTile(
                        label: item.label,
                        type: g.type,
                        onTap: () => _openMaterial(item, g.type),
                      );
                    },
                  ),
                )
                .toList(),
          ),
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

  const _MaterialGroup({
    required this.label,
    required this.type,
    required this.items,
  });
}

class _SubjectHeader extends StatelessWidget {
  final Subject subject;

  const _SubjectHeader({required this.subject});

  @override
  Widget build(BuildContext context) {
    return Stack(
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
        // Scrim keeps the title legible over any cover art (contrast).
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Colors.black.withValues(alpha: 0.15),
                Colors.black.withValues(alpha: 0.75),
              ],
            ),
          ),
          child: const SizedBox.expand(),
        ),
        Positioned(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          bottom: AppSpacing.xl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                subject.name,
                maxLines: 3,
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
              color: color.withValues(alpha: 0.14),
              borderRadius: AppRadius.all(AppRadius.sm),
            ),
            child: Icon(AppColors.iconForType(type), color: color, size: 22),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Text(
              label,
              style: context.tt.titleSmall,
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: context.muted,
          ),
        ],
      ),
    );
  }
}
