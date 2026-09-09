import 'dart:async';
import 'package:flutter/material.dart';
import 'package:khudkibook/models/book_model.dart';
import 'package:khudkibook/services/material_service.dart';
import 'package:khudkibook/screens/books/book_detail_screen.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/skeleton.dart';
import 'package:velocity_x/velocity_x.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final MaterialService _materialService = MaterialService();
  final TextEditingController _searchController = TextEditingController();
  List<BookMaterial> _allMaterials = [];
  List<BookMaterial> _searchResults = [];
  bool _isLoading = true;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _loadAllMaterials();
  }

  Future<void> _loadAllMaterials() async {
    try {
      final materials = await _materialService.getAllMaterials();
      if (mounted) {
        setState(() {
          _allMaterials = materials;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _allMaterials = [];
          _isLoading = false;
        });
      }
    }
  }

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) _search(query);
    });
  }

  void _search(String query) {
    final q = query.trim().toLowerCase();
    setState(() {
      if (q.isEmpty) {
        _searchResults = [];
        return;
      }
      _searchResults = _allMaterials
          .where((m) =>
              m.name.toLowerCase().contains(q) ||
              m.subject.toLowerCase().contains(q) ||
              m.branch.toLowerCase().contains(q) ||
              m.type.toLowerCase().contains(q) ||
              m.semester.contains(q))
          .toList();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim();

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: TextField(
          controller: _searchController,
          autofocus: true,
          onChanged: _onQueryChanged,
          style: TextStyle(color: context.primaryColor),
          decoration: InputDecoration(
            hintText: 'Search books, subjects, branches...',
            hintStyle: TextStyle(
              color: context.primaryColor.withValues(alpha: 0.5),
            ),
            border: InputBorder.none,
            filled: false,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
        ),
        actions: [
          if (query.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                _searchController.clear();
                _search('');
              },
            ),
        ],
      ),
      body: _isLoading
          ? const SkeletonList(count: 8)
          : query.isEmpty
              ? const AppEmptyState(
                  icon: Icons.search,
                  title: 'Search Khudkibook',
                  subtitle:
                      'Find books, notes, papers and syllabi\n'
                      'across all branches & semesters',
                )
              : _searchResults.isEmpty
                  ? AppEmptyState(
                      icon: Icons.search_off,
                      title: 'No results found',
                      subtitle: 'Nothing matched "$query".\nTry a different keyword.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: _searchResults.length,
                      itemBuilder: (context, index) {
                        final material = _searchResults[index];
                        return _SearchResultCard(material: material);
                      },
                    ),
    );
  }
}

class _SearchResultCard extends StatelessWidget {
  final BookMaterial material;

  const _SearchResultCard({required this.material});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: material.typeColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            material.typeIconData,
            color: material.typeColor,
            size: 22,
          ),
        ),
        title: material.name.text.bold.color(context.primaryColor).xl2.make(),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            material.subject.text.sm.color(context.primaryColor).make(),
            '${material.branch} • Sem ${material.semester}'
                .text
                .xs
                .color(context.primaryColor.withValues(alpha: 0.6))
                .make(),
          ],
        ),
        trailing: Icon(
          Icons.chevron_right,
          color: context.primaryColor.withValues(alpha: 0.5),
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BookDetailScreen(material: material),
          ),
        ),
      ),
    );
  }
}