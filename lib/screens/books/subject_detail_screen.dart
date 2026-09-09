import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:khudkibook/models/subject_model.dart';
import 'package:khudkibook/screens/books/book_detail_screen.dart';
import 'package:khudkibook/services/share_service.dart';

/// Subject page that mirrors khudkibook.in: shows the subject's badges and
/// cover, then its "English Book & Chapters", "Syllabus", "Gujarati Books"
/// and "GTU Previous Year Papers" sections, followed by web-style navigation
/// to the other subjects of the same semester and the other semesters.
class SubjectDetailScreen extends StatelessWidget {
  final Subject subject;
  final List<Subject> semesterSubjects;
  final List<String> availableSemesters;
  final ValueChanged<String>? onSemesterSelected;

  const SubjectDetailScreen({
    super.key,
    required this.subject,
    required this.semesterSubjects,
    this.availableSemesters = const [],
    this.onSemesterSelected,
  });

  List<Subject> get _moreSubjects =>
      semesterSubjects.where((s) => s.id != subject.id).toList();

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: Text(
          subject.name,
          style: TextStyle(color: primary, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Share Khudkibook',
            onPressed: () => shareApp(),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: Colors.orange.shade600,
        onRefresh: () async {},
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SectionTitle(
                text: '${subject.branchName} › Semester ${subject.semester}',
                small: true,
                color: primary,
              ),
              const SizedBox(height: 6),
              Text(
                subject.name,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              _Badges(subject: subject),
              const SizedBox(height: 10),
              Text(
                'Get the full GTU study material, English & Gujarati textbook '
                'PDFs, syllabus curriculum, and solved previous year question '
                'papers.',
                style: TextStyle(
                  fontSize: 13,
                  color: primary.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 16),
              if (subject.imageUrl.isNotEmpty) _SubjectCover(subject: subject),
              const SizedBox(height: 20),
              _SectionTitle(text: 'English Book & Chapters', color: primary),
              if (subject.hasBooks)
                ...subject.books.map(
                  (item) => _MaterialTile(
                    subject: subject,
                    item: item,
                    type: 'book',
                  ),
                )
              else
                const _ComingSoon(),
              if (subject.hasSyllabus) ...[
                const SizedBox(height: 20),
                _SectionTitle(text: 'Syllabus Curriculum', color: primary),
                _MaterialTile(
                  subject: subject,
                  item: subject.syllabus!,
                  type: 'syllabus',
                ),
              ],
              if (subject.hasGujaratiBooks) ...[
                const SizedBox(height: 20),
                _SectionTitle(text: 'Gujarati Books', color: primary),
                ...subject.gujaratiBooks.map(
                  (item) => _MaterialTile(
                    subject: subject,
                    item: item,
                    type: 'book',
                  ),
                ),
              ],
              const SizedBox(height: 20),
              _SectionTitle(text: 'GTU Previous Year Papers', color: primary),
              if (subject.hasPapers)
                ...subject.papers.map(
                  (item) => _MaterialTile(
                    subject: subject,
                    item: item,
                    type: 'paper',
                  ),
                )
              else
                const _ComingSoon(),
              if (_moreSubjects.isNotEmpty) ...[
                const SizedBox(height: 24),
                _SectionTitle(
                  text: 'More Subjects in Semester ${subject.semester}',
                  color: primary,
                ),
                const SizedBox(height: 8),
                ..._moreSubjects.map(
                  (s) => _SubjectTile(
                    subject: s,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SubjectDetailScreen(
                          subject: s,
                          semesterSubjects: semesterSubjects,
                          availableSemesters: availableSemesters,
                          onSemesterSelected: onSemesterSelected,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (availableSemesters.isNotEmpty) ...[
                const SizedBox(height: 24),
                _SectionTitle(
                  text: 'Explore Other Semesters (${subject.branchName})',
                  color: primary,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: availableSemesters
                      .map(
                        (sem) => ChoiceChip(
                          label: Text('Semester $sem'),
                          selected: sem == subject.semester,
                          onSelected: (_) {
                            if (sem == subject.semester) return;
                            onSemesterSelected?.call(sem);
                            Navigator.of(context).pop();
                          },
                        ),
                      )
                      .toList(),
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  final bool small;
  final Color color;

  const _SectionTitle({
    required this.text,
    required this.color,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: small ? 13 : 17,
        fontWeight: small ? FontWeight.w500 : FontWeight.bold,
        color: small ? color.withValues(alpha: 0.65) : color,
      ),
    );
  }
}

class _Badges extends StatelessWidget {
  final Subject subject;

  const _Badges({required this.subject});

  @override
  Widget build(BuildContext context) {
    final entries = <String, String>{
      'Code': subject.code,
      'Credits': subject.credit,
      'Semester': subject.semester,
      'Branch': subject.branchName,
    };
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: entries.entries
          .where((e) => e.value.isNotEmpty)
          .map(
            (e) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.orange.shade400),
                color: Colors.orange.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${e.key}: ${e.value}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.orange.shade800,
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _SubjectCover extends StatelessWidget {
  final Subject subject;

  const _SubjectCover({required this.subject});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: CachedNetworkImage(
        imageUrl: subject.imageUrl,
        height: 220,
        width: double.infinity,
        fit: BoxFit.cover,
        placeholder: (_, __) => _gradientCover(context),
        errorWidget: (_, __, ___) => _gradientCover(context),
      ),
    );
  }

  Widget _gradientCover(BuildContext context) {
    return Container(
      height: 220,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.orange, Colors.deepOrange],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Center(
        child: Icon(Icons.auto_stories, color: Colors.white, size: 72),
      ),
    );
  }
}

class _MaterialTile extends StatelessWidget {
  final Subject subject;
  final SubjectItem item;
  final String type;

  const _MaterialTile({
    required this.subject,
    required this.item,
    required this.type,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final color = _typeColor();
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BookDetailScreen(
              material: subject.toMaterial(item, type),
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_typeIcon(), color: color, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.label,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${subject.name} • Semester ${subject.semester}',
                      style: TextStyle(
                        fontSize: 12,
                        color: primary.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.download_outlined,
                color: primary.withValues(alpha: 0.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _typeColor() {
    switch (type) {
      case 'syllabus':
        return Colors.green.shade600;
      case 'paper':
        return Colors.orange.shade700;
      default:
        return Colors.blue.shade600;
    }
  }

  IconData _typeIcon() {
    switch (type) {
      case 'syllabus':
        return Icons.assignment_rounded;
      case 'paper':
        return Icons.edit_note_rounded;
      default:
        return Icons.menu_book_rounded;
    }
  }
}

class _ComingSoon extends StatelessWidget {
  const _ComingSoon();

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.schedule,
                color: primary.withValues(alpha: 0.5),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Coming Soon',
                    style: TextStyle(fontWeight: FontWeight.bold, color: primary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'We are working hard to add this material. Stay tuned for updates!',
                    style: TextStyle(
                      fontSize: 12,
                      color: primary.withValues(alpha: 0.6),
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
}

class _SubjectTile extends StatelessWidget {
  final Subject subject;
  final VoidCallback onTap;

  const _SubjectTile({required this.subject, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: subject.imageUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: subject.imageUrl,
                        width: 52,
                        height: 52,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => _smallFallback(),
                        placeholder: (_, __) => _smallFallback(),
                      )
                    : _smallFallback(),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subject.name,
                      style:
                          TextStyle(fontWeight: FontWeight.bold, color: primary),
                    ),
                    if (subject.code.isNotEmpty)
                      Text(
                        'Code: ${subject.code}',
                        style: TextStyle(
                          fontSize: 12,
                          color: primary.withValues(alpha: 0.6),
                        ),
                      ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: primary.withValues(alpha: 0.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _smallFallback() {
    return Container(
      width: 52,
      height: 52,
      color: Colors.orange.shade100,
      child: const Icon(Icons.menu_book, color: Colors.orange),
    );
  }
}