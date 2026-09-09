import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:khudkibook/models/book_model.dart';
import 'package:khudkibook/screens/books/book_detail_screen.dart';
import 'package:khudkibook/services/material_service.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/skeleton.dart';
import 'package:khudkibook/widgets/ui.dart';

/// Global search across every branch and semester.
///
/// Improvements: debounced input (no jank per keystroke), type filter chips,
/// recent searches so repeat lookups are one tap, result counts, and an empty
/// state that suggests what to do next instead of just saying "no results".
class SearchScreen extends StatefulWidget {
  final bool embedded;

  const SearchScreen({super.key, this.embedded = false});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final MaterialService _materialService = MaterialService();
  final TextEditingController _controller = TextEditingController();

  Timer? _debounce;
  List<BookMaterial> _all = const <BookMaterial>[];
  List<BookMaterial> _results = const <BookMaterial>[];
  String _query = '';
  String _type = 'all';
  bool _loading = true;
  String? _error;

  static const Map<String, String> _typeLabels = <String, String>{
    'all': 'All',
    'book': 'Books',
    'paper': 'Papers',
    'syllabus': 'Syllabus',
  };

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<BookMaterial> all = await _materialService.getAllMaterials();
      if (!mounted) return;
      setState(() {
        _all = all;
        _loading = false;
      });
      _applyFilters();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 260), () {
      setState(() => _query = value);
      _applyFilters();
      if (value.trim().length >= 3) {
        context.read<AppState>().rememberSearch(value);
      }
    });
  }

  void _applyFilters() {
    final String q = _query.trim().toLowerCase();
    Iterable<BookMaterial> items = _all;
    if (_type != 'all') {
      items = items.where((BookMaterial m) => m.type == _type);
    }
    if (q.isNotEmpty) {
      items = items.where((BookMaterial m) =>
          m.name.toLowerCase().contains(q) ||
          m.subject.toLowerCase().contains(q) ||
          m.branch.toLowerCase().contains(q));
    }
    setState(() => _results = items.take(200).toList());
  }

  void _useTerm(String term) {
    _controller.text = term;
    _controller.selection =
        TextSelection.collapsed(offset: term.length);
    setState(() => _query = term);
    _applyFilters();
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = context.watch<AppState>();
    final bool hasQuery = _query.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: const Text('Search'),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: TextField(
              controller: _controller,
              autofocus: false,
              textInputAction: TextInputAction.search,
              onChanged: _onQueryChanged,
              decoration: InputDecoration(
                hintText: 'Subject, book, paper, branch…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: hasQuery
                    ? IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _controller.clear();
                          setState(() => _query = '');
                          _applyFilters();
                        },
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: AppSpacing.page,
              children: _typeLabels.entries.map((entry) {
                final bool selected = _type == entry.key;
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: FilterChip(
                    label: Text(entry.value),
                    selected: selected,
                    showCheckmark: false,
                    onSelected: (_) {
                      setState(() => _type = entry.key);
                      _applyFilters();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(child: _buildBody(state)),
        ],
      ),
    );
  }

  Widget _buildBody(AppState state) {
    if (_loading) return const SkeletonList();
    if (_error != null) {
      return AppErrorState(message: _error!, onRetry: _loadAll);
    }

    if (_query.trim().isEmpty && _type == 'all') {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: <Widget>[
          if (state.recentSearches.isNotEmpty) ...<Widget>[
            SectionHeader(
              title: 'Recent searches',
              actionLabel: 'Clear',
              onAction: state.clearSearches,
            ),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: state.recentSearches
                  .map(
                    (String term) => ActionChip(
                      avatar: const Icon(Icons.history_rounded, size: 16),
                      label: Text(term),
                      onPressed: () => _useTerm(term),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
          const SectionHeader(
            title: 'Try searching for',
            subtitle: 'Everything on khudkibook.in, all branches',
          ),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: const <String>[
              'Mathematics',
              'Physics',
              'Data Structures',
              'Summer 2024',
              'Syllabus',
            ]
                .map(
                  (String term) => ActionChip(
                    label: Text(term),
                    onPressed: () => _useTerm(term),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            '${_all.length} materials indexed',
            style: context.tt.labelMedium!.copyWith(color: context.muted),
          ),
        ],
      );
    }

    if (_results.isEmpty) {
      return AppEmptyState(
        icon: Icons.search_off_rounded,
        title: 'No matches',
        subtitle: 'Nothing matched "${_query.trim()}". Try a shorter term, or '
            'clear the filter to search every type.',
        actionLabel: 'Clear filters',
        actionIcon: Icons.filter_alt_off_rounded,
        onAction: () {
          _controller.clear();
          setState(() {
            _query = '';
            _type = 'all';
          });
          _applyFilters();
        },
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: _results.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (BuildContext context, int index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text(
              '${_results.length} result${_results.length == 1 ? '' : 's'}',
              style: context.tt.labelMedium!.copyWith(color: context.muted),
            ),
          );
        }
        final BookMaterial m = _results[index - 1];
        return _ResultTile(material: m);
      },
    );
  }
}

class _ResultTile extends StatelessWidget {
  final BookMaterial material;

  const _ResultTile({required this.material});

  @override
  Widget build(BuildContext context) {
    final Color color = AppColors.forType(material.type);
    return AppCard(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => BookDetailScreen(material: material),
        ),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: AppRadius.all(AppRadius.sm),
            ),
            child: Icon(material.typeIconData, color: color, size: 22),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  material.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${material.branch} · Sem ${material.semester}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      context.tt.labelSmall!.copyWith(color: context.muted),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.muted),
        ],
      ),
    );
  }
}
