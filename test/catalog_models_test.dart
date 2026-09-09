import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khudkibook/models/catalog_models.dart';

void main() {
  test('UniversityCatalog parses web branches.json shape', () {
    final raw = jsonDecode('''
    {
      "config": {
        "currentYear": "2025-2026",
        "siteUrl": "https://khudkibook.in",
        "adPubId": "ca-app-pub-xxxx",
        "appUrl": "https://khudkibook.in/app",
        "academicYears": ["2025-2026"]
      },
      "domains": [
        {
          "id": "diploma",
          "name": "Diploma Engineering",
          "urlPrefix": "diploma",
          "branches": [
            {
              "id": "civil",
              "name": "Civil Engineering",
              "shortName": "Civil",
              "urlPrefix": "diploma",
              "homepage": "/diploma/civilhomepage.html",
              "semesters": [
                {"id": "sem1", "name": "Semester 1", "subjectCount": 10}
              ]
            }
          ]
        }
      ],
      "universities": [
        {
          "id": "gtu",
          "name": "Gujarat Technological University",
          "shortName": "GTU",
          "domains": [
            {
              "id": "diploma",
              "name": "Diploma Engineering",
              "urlPrefix": "diploma",
              "branches": [
                {
                  "id": "civil",
                  "name": "Civil Engineering",
                  "shortName": "Civil",
                  "urlPrefix": "diploma",
                  "homepage": "/diploma/civilhomepage.html",
                  "semesters": [
                    {"id": "sem1", "name": "Semester 1", "subjectCount": 10},
                    {"id": "sem2", "name": "Semester 2", "subjectCount": 8}
                  ]
                }
              ]
            }
          ]
        },
        {
          "id": "msbte",
          "name": "Maharashtra State Board of Technical Education",
          "shortName": "MSBTE",
          "domains": []
        }
      ]
    }
    ''') as Map<String, dynamic>;

    final catalog = UniversityCatalog.fromJson(raw);

    expect(catalog.config.currentYear, '2025-2026');
    expect(catalog.universities.length, 2);
    expect(catalog.universities.first.shortName, 'GTU');

    final universityItems = catalog.universityDropdownItems();
    expect(universityItems.first['ID'], 'GTU');
    expect(universityItems.first['NAME'], 'Gujarat Technological University');

    final courses = catalog.courseDropdownItems('GTU');
    expect(courses.length, 1);
    expect(courses.first['ID'], 'diploma');
    expect(courses.first['NAME'], 'Diploma Engineering');

    final branches = catalog.branchDropdownItems(
      universityRef: 'GTU',
      courseId: 'diploma',
    );
    expect(branches.length, 1);
    expect(branches.first['ID'], 'Civil Engineering');
    expect(branches.first['SLUG'], 'civil');

    final semesters = catalog.semesterDropdownItems(
      universityRef: 'GTU',
      courseId: 'diploma',
      branchName: 'Civil Engineering',
    );
    expect(semesters.length, 2);
    expect(semesters.first['ID'], '1');
    expect(semesters.first['NAME'], 'Semester 1');
    expect(semesters.last['ID'], '2');
  });

  test('empty catalog yields empty dropdowns without crashing', () {
    final catalog = UniversityCatalog.fromJson({
      'config': <String, dynamic>{
        'currentYear': '2025-2026',
        'siteUrl': 'https://khudkibook.in',
      },
      'universities': <dynamic>[],
      'domains': <dynamic>[],
    });

    expect(catalog.universities.length, 0);
    // A GTU fallback is added so the onboarding dropdown is never empty.
    expect(catalog.universityDropdownItems().first['ID'], 'GTU');
    expect(catalog.courseDropdownItems(null), isEmpty);
    expect(
      catalog.branchDropdownItems(universityRef: null, courseId: 'x'),
      isEmpty,
    );
    expect(
      catalog.semesterDropdownItems(
        universityRef: null,
        courseId: 'x',
        branchName: 'y',
      ),
      isEmpty,
    );
  });
}