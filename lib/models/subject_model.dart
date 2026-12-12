import 'book_model.dart';

/// A single downloadable file (book / paper / syllabus) that belongs to a
/// [Subject]. Mirrors the "items" shown inside each section of the web
/// subject page (e.g. "Full-Book (Complete Textbook)", "Summer 2024 Exam
/// Paper").
class SubjectItem {
  final String label;
  final String url;

  const SubjectItem({required this.label, required this.url});
}

/// One subject from khudkibook.in's `main.json`. Every entry in the JSON is a
/// subject: it carries a name, code, credits, a cover image and all of that
/// subject's related material (books, Gujarati books, syllabus and previous
/// year question papers) grouped together - exactly like the website.
class Subject {
  final String branchSlug;
  final String branchName;
  final String id;
  final String semester;
  final String name;
  final String code;
  final String credit;
  final String imageUrl;
  final List<SubjectItem> books;
  final List<SubjectItem> gujaratiBooks;
  final List<SubjectItem> papers;
  final List<SubjectItem> solutions;
  final SubjectItem? syllabus;

  const Subject({
    required this.branchSlug,
    required this.branchName,
    required this.id,
    required this.semester,
    required this.name,
    required this.code,
    required this.credit,
    required this.imageUrl,
    required this.books,
    required this.gujaratiBooks,
    required this.papers,
    this.solutions = const <SubjectItem>[],
    required this.syllabus,
  });

  bool get hasBooks => books.isNotEmpty;
  bool get hasGujaratiBooks => gujaratiBooks.isNotEmpty;
  bool get hasPapers => papers.isNotEmpty;
  bool get hasSolutions => solutions.isNotEmpty;
  bool get hasSyllabus => syllabus != null;

  /// Builds a [BookMaterial] for an item so the existing download / view /
  /// ads flow (BookDetailScreen) can be reused.
  BookMaterial toMaterial(SubjectItem item, String type) {
    final isPaper = type == 'paper';
    final String materialName;
    if (isPaper) {
      materialName = '$name - ${item.label}';
    } else if (type == 'syllabus') {
      final String codePart = code.isEmpty ? '' : ' ($code)';
      materialName = '$name Syllabus$codePart';
    } else {
      materialName = item.label;
    }
    return BookMaterial(
      id: '${branchSlug}_${semester}_${name}_$type',
      name: materialName,
      branch: branchName,
      semester: semester,
      subject: name,
      type: type,
      downloadUrl: item.url,
      viewUrl: item.url,
      imageUrl: imageUrl,
    );
  }
}