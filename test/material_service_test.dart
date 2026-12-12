import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khudkibook/services/catalog_service.dart';
import 'package:khudkibook/services/catalog_store.dart';
import 'package:khudkibook/services/catalog_update_service.dart';
import 'package:khudkibook/services/material_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('solution download URLs use the configured API base', () {
    const String path = '/papers/4300003/paper.pdf?v=2';
    expect(
      MaterialService.solutionDownloadUrl('https://khudkibook.in$path'),
      'https://khudkibook.in$path',
    );
    expect(
      MaterialService.solutionDownloadUrl('https://example.com$path'),
      'https://khudkibook.in$path',
    );
    expect(
      MaterialService.solutionDownloadUrl(
        'https://khudkibook.in/papers/4300003/paper.pdf',
      ),
      'https://khudkibook.in/papers/4300003/paper.pdf?v=2',
    );
    expect(
      MaterialService.solutionDownloadUrl(
        'https://khudkibook.in/api/ai/papers/4300003/paper/pdf',
      ),
      'https://khudkibook.in/papers/4300003/paper.pdf?v=2',
    );
    expect(
      MaterialService.solutionDownloadUrl('https://example.com/notes.pdf'),
      'https://example.com/notes.pdf',
    );
  });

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
    expect(books.first.downloadUrl, 'https://drive.google.com/file/d/abc');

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

  test('duplicate solution links collapse to one subject tile', () async {
    final service = MaterialService();
    service.seedData({
      'it': [
        {
          'bookName': 'Environment and Sustainability',
          'bookCode': '4300003',
          'bookCredit': '2',
          'sem': 'sem1',
          'bookLink': '/it/sem1/environmentandsustainability.html',
          'booksLink': [],
          'GujbooksLink': [],
          'bookPapers': [],
          'syllabus': '#',
          'solutions': [
            'https://khudkibook.in/papers/4300003/paper.pdf',
            'Solved Paper',
            'https://khudkibook.in/papers/4300003/paper.pdf?v=2',
            'Solved Paper',
          ],
        },
      ],
    });

    final subjects = await service.getSubjects(
      branchSlug: 'it',
      semester: '1',
      branchName: 'Information Technology',
    );
    expect(subjects.single.solutions.length, 1);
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
            '/files/it/sem1/local.pdf',
            'https://drive.google.com/file/d/def',
          ],
          'booksLinkLabels': [
            'Unit-1',
            'Local file (ignored)',
            'Full-Book (Complete Textbook)',
          ],
          'GujbooksLink': ['https://drive.google.com/file/d/guj1'],
          'GujbooksLinkLabels': ['Unit-1 (Gujarati Medium)'],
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
    expect(
        subjects.map((s) => s.name), containsAll(['Mathematics', 'English']));
    expect(subjects.first.name, 'Mathematics');
    expect(subjects.first.code, '4300001');
    expect(subjects.first.credit, '4');
    expect(subjects.first.branchName, 'Information Technology');

    final maths = subjects.first;
    expect(maths.hasBooks, isTrue);
    expect(maths.books.length, 2);
    expect(maths.books.first.label, 'Unit-1');
    expect(maths.books.last.label, 'Full-Book (Complete Textbook)');
    expect(maths.hasGujaratiBooks, isTrue);
    expect(maths.gujaratiBooks.first.label, 'Unit-1 (Gujarati Medium)');
    expect(maths.hasSyllabus, isTrue);
    expect(maths.syllabus!.url, endsWith('.pdf'));
    // Unusable / local links never become papers.
    expect(maths.papers.length, 1);
    expect(maths.papers.first.label, 'Summer 2024 Exam Paper');
    expect(maths.hasPapers, isTrue);

    final english = subjects[1];
    expect(english.hasBooks, isTrue);
    expect(english.books.single.label, 'Full-Book (Complete Textbook)');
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

  test('MaterialService uses readable labels for legacy catalogs', () async {
    final service = MaterialService();
    service.seedData({
      'it': [
        {
          'bookName': 'Mathematics',
          'bookCode': '4300001',
          'bookCredit': '4',
          'sem': 'sem1',
          'bookLink': '/it/sem1/mathematics.html',
          'booksLink': [
            'https://drive.google.com/file/d/unit1',
            'https://drive.google.com/file/d/unit2',
            'https://drive.google.com/file/d/full',
          ],
          'GujbooksLink': [
            'https://drive.google.com/file/d/guj1',
            'https://drive.google.com/file/d/gujfull',
          ],
          'bookPapers': [],
          'syllabus': '#',
        },
      ],
    });

    final subject = (await service.getSubjects(
      branchSlug: 'it',
      semester: '1',
      branchName: 'Information Technology',
    )).single;

    expect(subject.books.map((b) => b.label), [
      'Unit-1',
      'Unit-2',
      'Full-Book (Complete Textbook)',
    ]);
    expect(subject.gujaratiBooks.map((b) => b.label), [
      'Unit-1 (Gujarati Medium)',
      'Full-Book (Gujarati Medium)',
    ]);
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

  test('MaterialService only trusts the pinned HTTPS catalog URL', () {
    expect(
      MaterialService.isTrustedCatalogUrl(MaterialService.defaultMainJsonUrl),
      isTrue,
    );
    expect(
      MaterialService.isTrustedCatalogUrl(
          'https://www.khudkibook.in/main.json'),
      isTrue,
    );
    expect(
      MaterialService.isTrustedCatalogUrl('http://khudkibook.in/main.json'),
      isFalse,
    );
    expect(
      MaterialService.isTrustedCatalogUrl('https://evil.com/main.json'),
      isFalse,
    );
    expect(
      MaterialService.isTrustedCatalogUrl(
        'https://khudkibook.in.evil.com/main.json',
      ),
      isFalse,
    );
    expect(
      MaterialService.isTrustedCatalogUrl('https://khudkibook.in/other.json'),
      isFalse,
    );
    expect(
      MaterialService.isTrustedCatalogUrl(
        'https://khudkibook.in/main.json?x=1',
      ),
      isFalse,
    );
    expect(
      MaterialService.isTrustedCatalogUrl(
        'https://user@khudkibook.in/main.json',
      ),
      isFalse,
    );
  });

  test('MaterialService waits for an active catalog sync before loading',
      () async {
    final Directory root = Directory.systemTemp.createTempSync('kb_sync_');
    addTearDown(() => root.deleteSync(recursive: true));
    final FakeAdapter adapter = FakeAdapter(
      onFetch: (_) async =>
          ResponseBody.fromString(jsonEncode(<String, dynamic>{'it': []}), 200),
    );
    final MaterialService service = MaterialService(
      store: CatalogStore(root: root),
      dio: _dioWithAdapter(adapter),
    );
    final Completer<void> gate = Completer<void>();
    MaterialService.trackCatalogSync(gate.future);

    final Future<void> ready = service.ensureCatalog();
    await Future<void>.delayed(Duration.zero);
    expect(adapter.calls, 0);

    gate.complete();
    await ready;
    expect(adapter.calls, 1);
  });

  test('a failed forced refresh keeps the existing catalog files', () async {
    final Directory root = Directory.systemTemp.createTempSync('kb_refresh_');
    addTearDown(() => root.deleteSync(recursive: true));
    final File index = File(p.join(root.path, 'index.json'));
    final File search = File(p.join(root.path, 'search.json'));
    await File(p.join(root.path, 'main.json')).writeAsString('{}');
    await index.writeAsString(jsonEncode(<String, dynamic>{
      'version': CatalogStore.formatVersion,
      'generatedAt': 'old',
      'branches': <String>['it'],
    }));
    await search.writeAsString(jsonEncode(<Map<String, dynamic>>[
      <String, dynamic>{
        's': 'it',
        'n': 'Mathematics',
        'e': '1',
        'c': '4300001',
        'p': '',
        'k': '',
        'b': 1,
        'g': 0,
        'y': 0,
        'q': 0,
      },
    ]));
    await Directory(p.join(root.path, 'branches')).create(recursive: true);
    await File(p.join(root.path, 'branches', 'it.json')).writeAsString('[]');

    final FakeAdapter adapter = FakeAdapter(
      onFetch: (RequestOptions options) async {
        throw DioError(requestOptions: options, error: 'offline');
      },
    );
    final CatalogStore store = CatalogStore(root: root);
    final MaterialService service =
        MaterialService(store: store, dio: _dioWithAdapter(adapter));

    await service.refreshCatalog(forceNetwork: true);

    expect(await store.hasIndex(), isTrue);
    expect(await index.readAsString(), contains('old'));
    expect(await Directory(p.join(root.path, 'staging')).exists(), isFalse);
  });

  test('CatalogService keeps stale data when a refresh fails', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final FakeAdapter adapter = FakeAdapter(
      onFetch: (_) async => ResponseBody.fromString(
        jsonEncode(<String, dynamic>{
          'config': <String, dynamic>{
            'currentYear': '2026',
            'siteUrl': 'https://khudkibook.in',
          },
        }),
        200,
        headers: <String, List<String>>{
          'content-type': <String>['application/json'],
        },
      ),
    );
    final CatalogService service = CatalogService(dio: _dioWithAdapter(adapter));

    await service.loadCatalog();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    CatalogService.revision.value++;
    adapter.onFetch = (RequestOptions options) async {
      throw DioError(requestOptions: options, error: 'offline');
    };

    final catalog = await service.loadCatalog();
    expect(catalog.config.currentYear, '2026');
  });

  test('a forced catalog check is not swallowed by an active check', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'khudkibook_catalog_signature': 'etag:fixed',
      'khudkibook_catalog_checked_at': 0,
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Completer<void> gate = Completer<void>();
    int call = 0;
    final FakeAdapter adapter = FakeAdapter(
      onFetch: (RequestOptions options) async {
        call++;
        if (call == 1) await gate.future;
        return ResponseBody.fromString(
          '',
          200,
          headers: <String, List<String>>{
            'etag': <String>['fixed'],
          },
        );
      },
    );
    final CatalogUpdateService service = CatalogUpdateService(
      dio: _dioWithAdapter(adapter),
      materialService: MaterialService(),
      prefs: prefs,
    );

    final Future<bool> first = service.checkAndUpdate();
    final Future<bool> forced = service.checkAndUpdate(force: true);
    gate.complete();
    await Future.wait(<Future<bool>>[first, forced]);

    expect(call, 2);
  });

  test('buildCatalogIndex injects bundled paper solutions into fresh catalogs', () async {
    final Directory dir = await Directory.systemTemp.createTemp('kb_catalog_override_');
    try {
      final File raw = File(p.join(dir.path, 'main.json'));
      await raw.writeAsString(jsonEncode(<String, dynamic>{
        'cse': <dynamic>[
          <String, dynamic>{
            'bookName': 'Environment and Sustainability',
            'bookCode': '4300003',
            'sem': 'sem1',
            'bookLink': '/cse/sem1/environmentandsustainability.html',
            'syllabus': 'https://example.com/4300003.pdf',
          },
        ],
      }));

      await buildCatalogIndex(
        CatalogIndexRequest(
          rawPath: raw.path,
          branchesDir: p.join(dir.path, 'branches'),
          indexPath: p.join(dir.path, 'index.json'),
          searchPath: p.join(dir.path, 'search.json'),
          solutionOverrides: <String, List<dynamic>>{
            '/cse/sem1/environmentandsustainability.html': <dynamic>[
              'https://khudkibook.in/papers/4300003/paper.html',
              'Solved Paper',
            ],
          },
        ),
      );

      final List<dynamic> entries = jsonDecode(
            await File(p.join(dir.path, 'branches', 'cse.json')).readAsString(),
          ) as List<dynamic>;
      final Map<String, dynamic> entry = entries.first as Map<String, dynamic>;
      expect(entry['solutions'][0], contains('/papers/4300003/'));
    } finally {
      dir.deleteSync(recursive: true);
    }
  });
}

Dio _dioWithAdapter(HttpClientAdapter adapter) => Dio()
  ..httpClientAdapter = adapter;

class FakeAdapter implements HttpClientAdapter {
  FakeAdapter({required this.onFetch});

  Future<ResponseBody> Function(RequestOptions options) onFetch;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    return onFetch(options);
  }

  @override
  void close({bool force = false}) {}
}
