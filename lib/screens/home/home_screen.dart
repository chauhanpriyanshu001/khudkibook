import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:khudkibook/models/subject_model.dart';
import 'package:khudkibook/services/material_service.dart';
import 'package:khudkibook/services/ad_service.dart';
import 'package:khudkibook/screens/books/subject_detail_screen.dart';
import 'package:khudkibook/widgets/custom_drawer.dart';
import 'package:khudkibook/screens/search/search_screen.dart';
import 'package:khudkibook/screens/chat/chat_screen.dart';
import 'package:khudkibook/widgets/app_logo.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/skeleton.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:velocity_x/velocity_x.dart';

class HomeScreen extends StatefulWidget {
  final String branch;
  final String branchSlug;
  final String semester;
  final String urlPrefix;

  const HomeScreen({
    super.key,
    required this.branch,
    this.branchSlug = '',
    required this.semester,
    this.urlPrefix = '',
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final MaterialService _materialService = MaterialService();
  final AdService _adService = AdService();
  BannerAd? _bannerAd;
  List<Subject>? _subjects;
  late String _semester = widget.semester;
  List<String> _availableSemesters = const [];
  bool _loading = true;
  String? _error;

  String get _branchSlug => widget.branchSlug.isEmpty ? 'it' : widget.branchSlug;

  @override
  void initState() {
    super.initState();
    _initBannerAd();
    _loadSubjects();
  }

  Future<void> _loadSubjects() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final subjects = await _materialService.getSubjects(
        branchSlug: _branchSlug,
        semester: _semester,
        branchName: widget.branch,
        urlPrefix: widget.urlPrefix,
      );
      final semesters = await _materialService.getAvailableSemesters(
        _branchSlug,
        urlPrefix: widget.urlPrefix,
      );
      if (mounted) {
        setState(() {
          _subjects = subjects;
          _availableSemesters = semesters;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  void _onSemesterSelected(String semester) {
    setState(() {
      _semester = semester;
    });
    _loadSubjects();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  void _initBannerAd() {
    try {
      _bannerAd = _adService.createBannerAd()
        ..load();
    } catch (e) {
      debugPrint('Banner load error: $e');
    }
  }

  void _showInterstitial() {
    _adService.showInterstitialAd();
  }

  Widget _buildSubjects(BuildContext context) {
    final subjects = _subjects ?? [];

    if (subjects.isEmpty) {
      return AppEmptyState(
        icon: Icons.menu_book_outlined,
        title: 'No materials found',
        subtitle:
            'We could not find materials for ${widget.branch} - Sem $_semester.\n'
            'Try another branch or semester.',
        actionLabel: 'Refresh',
        onAction: _loadSubjects,
      );
    }

    return RefreshIndicator(
      color: Colors.orange.shade600,
      onRefresh: _loadSubjects,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  'Available Books & Materials'.text.semiBold.lg.make(),
                  '${subjects.length} subjects'.text.sm.gray700.make(),
                ],
              ),
            ),
          ),
          const SliverPadding(padding: EdgeInsets.only(top: 12)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.86,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final subject = subjects[index];
                  return RepaintBoundary(
                    child: _SubjectCard(
                      subject: subject,
                      onTap: () {
                        _showInterstitial();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SubjectDetailScreen(
                              subject: subject,
                              semesterSubjects: subjects,
                              availableSemesters: _availableSemesters,
                              onSemesterSelected: _onSemesterSelected,
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
                childCount: subjects.length,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const AppLogo(size: 32),
            const SizedBox(width: 10),
            'Khudkibook'.text.bold.color(context.primaryColor).xl2.make(),
          ],
        ),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Search',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SearchScreen()),
            ),
          ),
        ],
      ),
      drawer: const CustomDrawer(),
      body: Column(
        children: [
          _HeaderBanner(branch: widget.branch, semester: _semester),
          Expanded(
            child: _loading
                ? const SkeletonList()
                : _error != null
                    ? AppErrorState(
                        message: _error!,
                        onRetry: _loadSubjects,
                      )
                    : _buildSubjects(context),
          ),
          if (_bannerAd != null)
            Container(
              height: 50,
              color: Colors.black.withValues(alpha: 0.05),
              child: AdWidget(ad: _bannerAd!),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ChatScreen()),
        ),
        backgroundColor: Colors.orange.shade600,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.chat),
        label: const Text('Chat'),
      ),
    );
  }
}

class _HeaderBanner extends StatelessWidget {
  final String branch;
  final String semester;

  const _HeaderBanner({required this.branch, required this.semester});

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.isDarkMode;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDarkMode
              ? [Colors.orange.shade700, Colors.deepOrange.shade900]
              : [Colors.orange.shade400, Colors.deepOrange.shade700],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.school, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  branch,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Semester $semester',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Sem $semester',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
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
    final primary = context.primaryColor;
    final isDarkMode = context.isDarkMode;
    return Card(
      elevation: 1,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: subject.imageUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: subject.imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => _coverFallback(isDarkMode),
                        errorWidget: (_, __, ___) => _coverFallback(isDarkMode),
                      )
                    : _coverFallback(isDarkMode),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subject.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.orange.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Sem ${subject.semester}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.orange.shade700,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        subject.code.isNotEmpty ? subject.code : '',
                        style: TextStyle(
                          fontSize: 11,
                          color: primary.withValues(alpha: 0.6),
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

  Widget _coverFallback(bool isDarkMode) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDarkMode
              ? [Colors.orange.shade700, Colors.deepOrange.shade900]
              : [Colors.orange.shade300, Colors.deepOrange.shade600],
        ),
      ),
      child: const Center(
        child: Icon(Icons.auto_stories, color: Colors.white, size: 42),
      ),
    );
  }
}