import 'package:flutter_test/flutter_test.dart';
import 'package:khudkibook/services/material_service.dart';

void main() {
  test('MaterialService maps main.json entries to BookMaterial', () async {
    final service = MaterialService();
    service.seedData({
      'it': [
        {
          'bookName': 'Mathematics',
          'bookCode': '4300001',
          'bookImage': 'https://example.com/cover.webp',
          'bookCredit': '4',
          'sem': 'sem1',
          'bookLink': '/it/sem1/mathematics.html',
          'booksLink': [
            'https://drive.google.com/file/d/abc',
            'https://drive.google.com/file/d/def',
          ],
          'GujbooksLink': [],
          'bookPapers': [
            'https://drive.google.com/file/d/paper1',
            'Summer 2024 Exam Paper',
            'https://drive.google.com/file/d/paper2',
            'Winter 2023 Exam Paper',
          ],
          'syllabus':
              'https://s3-ap-southeast-1.amazonaws.com/gtusitecirculars/Syallbus/4300001.pdf',
        },
      ],
      'computer': [
        {
          'bookName': 'Programming',
          'bookCode': '2110003',
          'bookCredit': '6',
          'sem': 'sem2',
          'bookLink': '/BE/computer/sem2/programming.html',
          'booksLink': ['/files/computer/sem2/prog.pdf'],
          'GujbooksLink': [],
          'bookPapers': [],
          'syllabus': '#',
        },
      ],
    });

    final itSem1 = await service.getMaterials(
      branchSlug: 'it',
      semester: '1',
      branchName: 'Information Technology',
    );
    expect(itSem1, isNotEmpty);
    final books = itSem1.where((m) => m.type == 'book').toList();
    expect(books.length, 2);
    expect(books.first.name, 'Mathematics');
    expect(books.first.branch, 'Information Technology');
    expect(books.first.semester, '1');
    expect(books.first.downloadUrl,
        'https://drive.google.com/file/d/abc');

    final syllabi = itSem1.where((m) => m.type == 'syllabus').toList();
    expect(syllabi.length, 1);
    expect(syllabi.first.downloadUrl, endsWith('.pdf'));

    final papers = itSem1.where((m) => m.type == 'paper').toList();
    expect(papers.length, 2);
    expect(papers.first.name, contains('Summer 2024'));

    // Unusable / local links should be excluded.
    final computerSem2 = await service.getMaterials(
      branchSlug: 'computer',
      semester: '2',
      branchName: 'Computer Engineering',
    );
    expect(computerSem2.where((m) => m.type == 'book'), isEmpty);
    expect(computerSem2.where((m) => m.type == 'syllabus'), isEmpty);
  });

  test('MaterialService.getAllMaterials covers every branch', () async {
    final service = MaterialService();
    service.seedData({
      'it': [
        {
          'bookName': 'Mathematics',
          'bookCode': '4300001',
          'bookCredit': '4',
          'sem': 'sem1',
          'bookLink': '/it/sem1/mathematics.html',
          'booksLink': ['https://drive.google.com/file/d/abc'],
          'GujbooksLink': [],
          'bookPapers': [],
          'syllabus': '#',
        },
      ],
      'civil': [
        {
          'bookName': 'Physics',
          'bookCode': '3320001',
          'bookCredit': '5',
          'sem': 'sem2',
          'bookLink': '/civil/sem2/physics.html',
          'booksLink': ['https://drive.google.com/file/d/def'],
          'GujbooksLink': [],
          'bookPapers': [],
          'syllabus': '#',
        },
      ],
    });

    final all = await service.getAllMaterials();
    expect(all.length, 2);
    expect(all.map((m) => m.branch), containsAll(['it', 'civil']));
    expect(all.every((m) => m.downloadUrl.startsWith('https://')), isTrue);
  });

  test('MaterialService.getSubjects groups material per subject', () async {
    final service = MaterialService();
    service.seedData({
      'it': [
        {
          'bookName': 'Mathematics',
          'bookCode': '4300001',
          'bookImage': 'https://example.com/cover.webp',
          'bookCredit': '4',
          'sem': 'sem1',
          'bookLink': '/it/sem1/mathematics.html',
          'booksLink': [
            'https://drive.google.com/file/d/abc',
            'https://drive.google.com/file/d/def',
          ],
          'GujbooksLink': ['https://drive.google.com/file/d/guj1'],
          'bookPapers': [
            'https://drive.google.com/file/d/paper1',
            'Summer 2024 Exam Paper',
            '/files/it/sem1/paper_local.pdf',
            'Broken paper (ignored)',
          ],
          'syllabus':
              'https://s3-ap-southeast-1.amazonaws.com/gtusitecirculars/Syallbus/4300001.pdf',
        },
        {
          'bookName': 'English',
          'bookCode': '4300002',
          'bookCredit': '3',
          'sem': 'sem1',
          'bookLink': '/it/sem1/english.html',
          'booksLink': ['https://drive.google.com/file/d/eng'],
          'GujbooksLink': [],
          'bookPapers': [],
          'syllabus': '#',
        },
      ],
      'computer': [
        {
          'bookName': 'Programming',
          'bookCode': '2110003',
          'bookCredit': '6',
          'sem': 'sem2',
          'bookLink': '/BE/computer/sem2/programming.html',
          'booksLink': ['/files/computer/sem2/prog.pdf'],
          'GujbooksLink': [],
          'bookPapers': [],
          'syllabus': '#',
        },
      ],
    });

    final subjects = await service.getSubjects(
      branchSlug: 'it',
      semester: '1',
      branchName: 'Information Technology',
    );
    expect(subjects.length, 2);
    expect(subjects.map((s) => s.name), containsAll(['Mathematics', 'English']));
    expect(subjects.first.name, 'Mathematics');
    expect(subjects.first.code, '4300001');
    expect(subjects.first.credit, '4');
    expect(subjects.first.branchName, 'Information Technology');

    final maths = subjects.first;
    expect(maths.hasBooks, isTrue);
    expect(maths.books.length, 2);
    expect(maths.books.first.label, 'Full-Book (Complete Textbook)');
    expect(maths.books.last.label, 'Book 2');
    expect(maths.hasGujaratiBooks, isTrue);
    expect(maths.gujaratiBooks.first.label, 'Gujarati Book 1');
    expect(maths.hasSyllabus, isTrue);
    expect(maths.syllabus!.url, endsWith('.pdf'));
    // Unusable / local links never become papers.
    expect(maths.papers.length, 1);
    expect(maths.papers.first.label, 'Summer 2024 Exam Paper');
    expect(maths.hasPapers, isTrue);

    final english = subjects[1];
    expect(english.hasBooks, isTrue);
    expect(english.hasGujaratiBooks, isFalse);
    expect(english.hasSyllabus, isFalse);
    expect(english.hasPapers, isFalse);

    // A subject whose only links are local (#, /files/...) keeps the subject
    // but exposes no downloadable items.
    final sems = await service.getAvailableSemesters('it');
    expect(sems, ['1']);

    // The 'computer' entry only exists on the BE (degree) site, so the
    // default diploma prefix ('') must hide it entirely, while the 'BE'
    // prefix must reveal it - exactly like the website's subject counts.
    final computerSem2 = await service.getSubjects(
      branchSlug: 'computer',
      semester: '2',
      branchName: 'Computer Engineering',
    );
    expect(computerSem2, isEmpty);

    final computerSem2Be = await service.getSubjects(
      branchSlug: 'computer',
      semester: '2',
      branchName: 'Computer Engineering',
      urlPrefix: 'BE',
    );
    expect(computerSem2Be.single.name, 'Programming');
    expect(computerSem2Be.single.hasBooks, isFalse);

    final computerSem2Diploma = await service.getAvailableSemesters(
      'computer',
      urlPrefix: 'BE',
    );
    expect(computerSem2Diploma, ['2']);
  });

  test('MaterialService distinguishes diploma vs degree subjects', () async {
    final service = MaterialService();
    service.seedData({
      'civil': [
        // Diploma (root) subjects - the 10 the website actually lists.
        {
          'bookName': 'English',
          'bookCode': '3300002',
          'bookCredit': '5',
          'sem': 'sem1',
          'bookLink': '/civil/sem1/english.html',
          'booksLink': ['https://drive.google.com/file/d/eng'],
          'GujbooksLink': [],
          'bookPapers': [],
          'syllabus': '#',
        },
        // BE (degree) subjects living under the same branch slug.
        {
          'bookName': 'Chemistry',
          'bookCode': '3110001',
          'bookCredit': '4',
          'sem': 'sem1',
          'bookLink': '/BE/civil/sem1/chemistry.html',
          'booksLink': ['https://drive.google.com/file/d/chem'],
          'GujbooksLink': [],
          'bookPapers': [],
          'syllabus': '#',
        },
      ],
    });

    final diploma = await service.getSubjects(
      branchSlug: 'civil',
      semester: '1',
      branchName: 'Civil Engineering',
      urlPrefix: '',
    );
    expect(diploma.map((s) => s.name), ['English']);

    final degree = await service.getSubjects(
      branchSlug: 'civil',
      semester: '1',
      branchName: 'Civil Engineering',
      urlPrefix: 'BE',
    );
    expect(degree.map((s) => s.name), ['Chemistry']);

    expect(await service.getAvailableSemesters('civil', urlPrefix: ''), ['1']);
  });
}