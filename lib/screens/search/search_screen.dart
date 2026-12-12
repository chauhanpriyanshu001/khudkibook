import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:khudkibook/models/search_models.dart';
import 'package:khudkibook/models/subject_model.dart';
import 'package:khudkibook/screens/books/subject_detail_screen.dart';
import 'package:khudkibook/services/material_service.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/skeleton.dart';
import 'package:khudkibook/widgets/ui.dart';

/// Global search across every branch, semester and subject on khudkibook.in.
///
/// The old implementation flattened the whole 12 MB catalog into ~60 000
/// `BookMaterial` objects and re-scanned all of them on every keystroke,
/// lower-casing three fields each time. It was slow enough to drop frames on
/// mid-range phones.
///
/// Now the app searches a compact, subject-level index that is loaded the
/// first time the tab is opened, lower-cased once, and filtered in place.
/// Results are subjects — which is also what the website does — and tapping
/// one opens the subject with its books, papers and syllabus.
class SearchScreen extends StatefulWidget {
  final bool embedded;
  final ScrollController? scrollController;

  const SearchScreen({
    super.key,
    this.embedded = false,
    this.scrollController,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final MaterialService _materialService = MaterialService();
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  Timer? _debounce;
  List<CatalogSearchRecord> _records = const <CatalogSearchRecord>[];
  List<CatalogSearchRecord> _results = const <CatalogSearchRecord>[];
  List<String> _haystack = const <String>[];
  String _query = '';
  SearchScope _scope = SearchScope.everything;
  bool _loading = true;
  String? _error;

  static const List<String> _suggestions = <String>[
    'Mathematics',
    'Physics',
    'Programming',
    'Syllabus',
    'Summer 2024',
    'Gujarati',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final List<CatalogSearchRecord> records =
          await _materialService.getSearchRecords();
      if (!mounted) return;
      setState(() {
        _records = records;
        _haystack = _buildHaystack(records);
        _loading = false;
        _error = null;
      });
      _applyFilters();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  /// One lowercase string per record, built once. Filtering then does a
  /// single `contains` per record instead of three allocations per keystroke.
  List<String> _buildHaystack(List<CatalogSearchRecord> records) {
    return records
        .map((CatalogSearchRecord r) => '${r.subjectName} ${r.code} '
            '${r.branchName} ${r.paperLabels}'.toLowerCase())
        .toList(growable: false);
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      setState(() => _query = value);
      _applyFilters();
      final String term = value.trim();
      if (term.length >= 3) {
        context.read<AppState>().rememberSearch(term);
      }
    });
  }

  void _applyFilters() {
    final String q = _query.trim().toLowerCase();
    final List<CatalogSearchRecord> out = <CatalogSearchRecord>[];

    if (q.isEmpty) {
      setState(() => _results = const <CatalogSearchRecord>[]);
      return;
    }

    final List<String> haystack = _haystack;
    final List<CatalogSearchRecord> records = _records;
    final SearchScope scope = _scope;

    for (int i = 0; i < records.length; i++) {
      final CatalogSearchRecord record = records[i];
      if (!scope.accepts(record)) continue;
      if (!haystack[i].contains(q)) continue;
      out.add(record);
      if (out.length >= 250) break;
    }

    setState(() => _results = out);
  }

  void _useTerm(String term) {
    _controller.text = term;
    _controller.selection = TextSelection.collapsed(offset: term.length);
    setState(() => _query = term);
    _applyFilters();
  }

  Future<void> _openRecord(CatalogSearchRecord record) async {
    final List<Subject> subjects = await _materialService.getSubjects(
      branchSlug: record.branchSlug,
      semester: record.semester,
      branchName: record.branchName,
      urlPrefix: record.urlPrefix,
    );
    if (!mounted) return;
    if (subjects.isEmpty) {
      showAppSnack(
        context,
        'That subject has no downloadable material yet.',
        icon: Icons.info_outline_rounded,
      );
      return;
    }
    final Subject? match = subjects.cast<Subject?>().firstWhere(
          (Subject? s) => s?.name == record.subjectName,
          orElse: () => null,
        );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SubjectDetailScreen(
          subject: match ?? subjects.first,
          semesterSubjects: subjects,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.canvas,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: const Text('Search'),
        titleSpacing: widget.embedded ? AppSpacing.lg : null,
      ),
      body: Column(
        children: <Widget>[
          _SearchField(
            controller: _controller,
            focusNode: _focusNode,
            onChanged: _onQueryChanged,
            onClear: () {
              _controller.clear();
              _useTerm('');
            },
          ),
          _ScopeBar(
            scope: _scope,
            onChanged: (SearchScope scope) {
              setState(() => _scope = scope);
              _applyFilters();
            },
          ),
          Expanded(
            child: widget.scrollController == null
                ? _buildBody()
                : _buildBody(),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const SkeletonList(count: 8);

    if (_error != null) {
      return AppErrorState(message: _error!, onRetry: _load);
    }

    if (_query.trim().isEmpty) {
      return _buildIdle();
    }

    if (_results.isEmpty) {
      return AppEmptyState(
        icon: Icons.search_off_rounded,
        title: 'No matches',
        subtitle: 'Nothing in the catalog matches "${_query.trim()}". '
            'Try a subject name, subject code or a paper like "Summer 2024".',
      );
    }

    return ListView.separated(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      itemCount: _results.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (BuildContext context, int index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text(
              '${_results.length} '
              '${_results.length == 1 ? 'subject' : 'subjects'} found',
              style: context.tt.labelMedium!.copyWith(color: context.muted),
            ),
          );
        }
        final CatalogSearchRecord record = _results[index - 1];
        return RepaintBoundary(
          child: _ResultTile(
            record: record,
            onTap: () => _openRecord(record),
          ),
        );
      },
    );
  }

  Widget _buildIdle() {
    final AppState state = context.watch<AppState>();
    final List<String> recent = state.recentSearches;
    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: context.brandGradient,
            ),
            borderRadius: AppRadius.all(AppRadius.lg),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Search the whole library',
                      style: context.tt.titleMedium!.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_records.length} subjects indexed across every branch '
                      'and semester.',
                      style: context.tt.bodySmall!.copyWith(
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              const AppIcon(
                Icons.travel_explore_rounded,
                size: 34,
                color: Colors.white70,
              ),
            ],
          ),
        ),
        if (recent.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xxl),
          SectionHeader(
            title: 'Recent searches',
            actionLabel: 'Clear',
            onAction: state.clearSearches,
          ),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: recent
                .map(
                  (String term) => ActionChip(
                    label: Text(term),
                    avatar: AppIcon(
                      Icons.history_rounded,
                      size: 15,
                      color: context.muted,
                    ),
                    onPressed: () => _useTerm(term),
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: AppSpacing.xxl),
        const SectionHeader(title: 'Try searching for'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: _suggestions
              .map(
                (String term) => ActionChip(
                  label: Text(term),
                  onPressed: () => _useTerm(term),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: AppSpacing.xxl),
        const SectionHeader(
          title: 'Browse by material',
          subtitle: 'Jump straight to what you need',
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: _ScopeShortcut(
                icon: Icons.menu_book_rounded,
                color: AppColors.typeBook,
                label: 'Books',
                onTap: () {
                  setState(() => _scope = SearchScope.books);
                  _applyFilters();
                },
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _ScopeShortcut(
                icon: Icons.edit_note_rounded,
                color: AppColors.typePaper,
                label: 'Papers',
                onTap: () {
                  setState(() => _scope = SearchScope.papers);
                  _applyFilters();
                },
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _ScopeShortcut(
                icon: Icons.assignment_rounded,
                color: AppColors.typeSyllabus,
                label: 'Syllabus',
                onTap: () {
                  setState(() => _scope = SearchScope.syllabus);
                  _applyFilters();
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: context.tt.bodyLarge,
        decoration: InputDecoration(
          hintText: 'Subject, code, paper or branch…',
          prefixIcon: const AppIcon(Icons.search_rounded),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (BuildContext context, TextEditingValue value, _) {
              if (value.text.isEmpty) return const SizedBox.shrink();
              return IconButton(
                icon: const AppIcon(Icons.close_rounded),
                tooltip: 'Clear search',
                onPressed: onClear,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ScopeBar extends StatelessWidget {
  final SearchScope scope;
  final ValueChanged<SearchScope> onChanged;

  const _ScopeBar({required this.scope, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: AppSpacing.page,
        children: SearchScope.values
            .map(
              (SearchScope value) => Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: ChoiceChip(
                  label: Text(value.label),
                  selected: value == scope,
                  onSelected: (_) => onChanged(value),
                  showCheckmark: false,
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _ScopeShortcut extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  const _ScopeShortcut({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      radius: AppRadius.md,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.md,
      ),
      child: Column(
        children: <Widget>[
          GradientIconTile(
            icon: icon,
            color: color,
            size: 38,
            radius: AppRadius.sm,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            label,
            style: context.tt.labelMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  final CatalogSearchRecord record;
  final VoidCallback onTap;

  const _ResultTile({required this.record, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      radius: AppRadius.md,
      child: Row(
        children: <Widget>[
          GradientCover(
            seed: record.subjectName,
            size: 46,
            radius: AppRadius.sm,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  record.subjectName,
                  style: context.tt.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Row(
                  children: <Widget>[
                    AppIcon(
                      Icons.account_balance_outlined,
                      size: 13,
                      color: context.muted,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        '${record.branchName} · Sem ${record.semester}',
                        style: context.tt.labelSmall!.copyWith(
                          color: context.muted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    if (record.bookCount > 0)
                      AppPill(
                        label: '${record.bookCount} books',
                        color: AppColors.typeBook,
                      ),
                    if (record.gujaratiCount > 0)
                      AppPill(
                        label: '${record.gujaratiCount} Gujarati',
                        color: AppColors.typeNotes,
                      ),
                    if (record.paperCount > 0)
                      AppPill(
                        label: '${record.paperCount} papers',
                        color: AppColors.typePaper,
                      ),
                    if (record.hasSyllabus)
                      const AppPill(
                        label: 'Syllabus',
                        color: AppColors.typeSyllabus,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppIcon(
            Icons.chevron_right_rounded,
            color: context.muted,
            size: 20,
          ),
        ],
      ),
    );
  }
}
