class UniversityCatalog {
  final CatalogConfig config;
  final List<CatalogUniversity> universities;
  final List<CatalogDomain> domains;

  const UniversityCatalog({
    required this.config,
    required this.universities,
    required this.domains,
  });

  factory UniversityCatalog.fromJson(Map<String, dynamic> json) {
    return UniversityCatalog(
      config: CatalogConfig.fromJson(json['config'] as Map<String, dynamic>? ?? {}),
      universities: ((json['universities'] as List?) ?? [])
          .map((e) => CatalogUniversity.fromJson(e as Map<String, dynamic>))
          .toList(),
      domains: ((json['domains'] as List?) ?? [])
          .map((e) => CatalogDomain.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  List<Map<String, String>> universityDropdownItems() {
    final items = universities
        .map((u) => {
              'ID': u.shortName.isNotEmpty ? u.shortName : u.id,
              'NAME': u.name,
            })
        .toList();
    if (items.isEmpty) {
      items.add(const {
        'ID': 'GTU',
        'NAME': 'Gujarat Technological University (GTU)',
      });
    }
    return items;
  }

  String? defaultUniversityRef() {
    for (final u in universities) {
      if (u.shortName.trim().toUpperCase() == 'GTU' ||
          u.id.trim().toUpperCase() == 'GTU' ||
          u.name.toUpperCase().contains('GUJARAT TECHNOLOGICAL')) {
        return u.shortName.isNotEmpty ? u.shortName : u.id;
      }
    }
    if (universities.isEmpty) return 'GTU';
    return null;
  }

  CatalogUniversity? universityByRef(String? ref) {
    if (ref == null || ref.isEmpty) return null;
    for (final u in universities) {
      if (u.id == ref || u.shortName == ref) return u;
    }
    return null;
  }

  List<CatalogDomain> domainsFor(String? universityRef) {
    final u = universityByRef(universityRef);
    final nested = u?.domains ?? const [];
    if (nested.isNotEmpty) return nested;
    return domains;
  }

  CatalogDomain? domainByRef(String? universityRef, String? courseId) {
    if (courseId == null || courseId.isEmpty) return null;
    for (final d in domainsFor(universityRef)) {
      if (d.id == courseId) return d;
    }
    return null;
  }

  /// Resolves the current course (domain) to its website URL prefix.
  /// Returns '' for the diploma site (which is the root of khudkibook.in),
  /// 'BE' for the degree site, 'ME' for post-graduation, etc.
  String urlPrefixFor(String? universityRef, String? courseId) {
    return domainByRef(universityRef, courseId)?.urlPrefix ?? '';
  }

  List<Map<String, String>> courseDropdownItems(String? universityRef) {
    return domainsFor(universityRef)
        .map((d) => {'ID': d.id, 'NAME': d.name})
        .toList();
  }

  List<Map<String, String>> branchDropdownItems({
    required String? universityRef,
    required String? courseId,
  }) {
    final domain = domainByRef(universityRef, courseId);
    if (domain == null) return const [];
    return domain.branches
        .map((b) => {
              'ID': b.cleanName,
              'NAME': b.cleanName,
              'SLUG': b.id,
            })
        .toList();
  }

  /// Resolves the first branch slug whose clean name matches [branchName]
  /// (case-insensitive, trimmed). Returns null if no branch matches.
  String? branchSlugByName(String? branchName) {
    if (branchName == null || branchName.trim().isEmpty) return null;
    final name = branchName.trim();
    for (final domain in domains) {
      for (final b in domain.branches) {
        if (b.cleanName.toLowerCase() == name.toLowerCase()) {
          return b.id;
        }
      }
    }
    return null;
  }

  List<Map<String, String>> semesterDropdownItems({
    required String? universityRef,
    required String? courseId,
    required String? branchName,
  }) {
    final domain = domainByRef(universityRef, courseId);
    if (domain == null) return const [];
    for (final b in domain.branches) {
      if (b.cleanName == branchName) {
        return b.semesters.map((s) => s.toNumberDropdownMap()).toList();
      }
    }
    return const [];
  }
}

class CatalogConfig {
  final String currentYear;
  final String siteUrl;

  const CatalogConfig({required this.currentYear, required this.siteUrl});

  factory CatalogConfig.fromJson(Map<String, dynamic> json) {
    return CatalogConfig(
      currentYear: json['currentYear'] as String? ?? '',
      siteUrl: json['siteUrl'] as String? ?? 'https://khudkibook.in',
    );
  }
}

class CatalogUniversity {
  final String id;
  final String name;
  final String shortName;
  final List<CatalogDomain> domains;

  const CatalogUniversity({
    required this.id,
    required this.name,
    required this.shortName,
    required this.domains,
  });

  factory CatalogUniversity.fromJson(Map<String, dynamic> json) {
    return CatalogUniversity(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      shortName: json['shortName'] as String? ?? '',
      domains: ((json['domains'] as List?) ?? [])
          .map((e) => CatalogDomain.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class CatalogDomain {
  final String id;
  final String name;
  final String urlPrefix;
  final List<CatalogBranch> branches;

  const CatalogDomain({
    required this.id,
    required this.name,
    required this.urlPrefix,
    required this.branches,
  });

  factory CatalogDomain.fromJson(Map<String, dynamic> json) {
    return CatalogDomain(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      urlPrefix: json['urlPrefix'] as String? ?? '',
      branches: ((json['branches'] as List?) ?? [])
          .map((e) => CatalogBranch.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class CatalogBranch {
  final String id;
  final String name;
  final String shortName;
  final List<CatalogSemester> semesters;

  const CatalogBranch({
    required this.id,
    required this.name,
    required this.shortName,
    required this.semesters,
  });

  String get cleanName => name.trim();

  factory CatalogBranch.fromJson(Map<String, dynamic> json) {
    return CatalogBranch(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      shortName: json['shortName'] as String? ?? '',
      semesters: ((json['semesters'] as List?) ?? [])
          .map((e) => CatalogSemester.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class CatalogSemester {
  final String id;
  final String name;
  final int? subjectCount;

  const CatalogSemester({
    required this.id,
    required this.name,
    this.subjectCount,
  });

  Map<String, String> toDropdownMap() {
    return {'ID': id, 'NAME': name};
  }

  Map<String, String> toNumberDropdownMap() {
    return {
      'ID': id.replaceAll(RegExp(r'[^0-9]'), ''),
      'NAME': name,
    };
  }

  factory CatalogSemester.fromJson(Map<String, dynamic> json) {
    return CatalogSemester(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      subjectCount: json['subjectCount'] as int?,
    );
  }
}