import 'package:cloud_firestore/cloud_firestore.dart';

class SeedDataService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> seedMaterials() async {
    final materials = [
      // IT Sem 1
      {
        'name': 'Mathematics - IT Sem 1',
        'subject': 'Mathematics',
        'branch': 'Information Technology',
        'semester': '1',
        'type': 'syllabus',
        'size': '1MB',
        'downloadUrl': 'https://drive.google.com/uc?export=download&id=1NBi1aZWsMv2gDKQL9JuWhLLGnC9So5nX',
        'viewUrl': 'https://drive.google.com/uc?export=download&id=1NBi1aZWsMv2gDKQL9JuWhLLGnC9So5nX',
      },
      {
        'name': 'Mathematics - Last Year Paper',
        'subject': 'Mathematics',
        'branch': 'Information Technology',
        'semester': '1',
        'type': 'paper',
        'size': '1MB',
        'downloadUrl': 'https://drive.google.com/uc?export=download&id=1KmhMdlKGFQdER6JRijvp3Cpb11g70atU',
        'viewUrl': 'https://drive.google.com/uc?export=download&id=1KmhMdlKGFQdER6JRijvp3Cpb11g70atU',
      },
      {
        'name': 'Python Programming - Syllabus',
        'subject': 'Python Programming',
        'branch': 'Information Technology',
        'semester': '1',
        'type': 'syllabus',
        'size': '10MB',
        'downloadUrl': 'https://drive.google.com/uc?export=download&id=13vnq7yujmZklvrTFrb_RYP0Ii2paSZN7',
        'viewUrl': 'https://drive.google.com/uc?export=download&id=13vnq7yujmZklvrTFrb_RYP0Ii2paSZN7',
      },
      {
        'name': 'Python Programming - Last Year Paper',
        'subject': 'Python Programming',
        'branch': 'Information Technology',
        'semester': '1',
        'type': 'paper',
        'size': '2MB',
        'downloadUrl': 'https://drive.google.com/uc?export=download&id=17DM3fINbdhLGB8GSEHOnt3o_gsLJel84',
        'viewUrl': 'https://drive.google.com/uc?export=download&id=17DM3fINbdhLGB8GSEHOnt3o_gsLJel84',
      },
      {
        'name': 'Communication Skills in English - Syllabus',
        'subject': 'Communication Skills in English',
        'branch': 'Information Technology',
        'semester': '1',
        'type': 'syllabus',
        'size': '10MB',
        'downloadUrl': 'https://drive.google.com/uc?export=download&id=1Dg0oOqRSiS2aNw28hQng_ii_GyFTtGQa',
        'viewUrl': 'https://drive.google.com/uc?export=download&id=1Dg0oOqRSiS2aNw28hQng_ii_GyFTtGQa',
      },
      {
        'name': 'Communication Skills in English - Last Year Paper',
        'subject': 'Communication Skills in English',
        'branch': 'Information Technology',
        'semester': '1',
        'type': 'paper',
        'size': '2MB',
        'downloadUrl': 'https://drive.google.com/uc?export=download&id=1zAotD83vv-DYvYdXrPESa9-qB9Aw_nnu',
        'viewUrl': 'https://drive.google.com/uc?export=download&id=1zAotD83vv-DYvYdXrPESa9-qB9Aw_nnu',
      },
      {
        'name': 'Introduction To IT System - Syllabus',
        'subject': 'Introduction To IT System',
        'branch': 'Information Technology',
        'semester': '1',
        'type': 'syllabus',
        'size': '10MB',
        'downloadUrl': 'https://drive.google.com/uc?export=download&id=18JZjqy8Lm1GPFf1ypewxgEifrZ8cARUw',
        'viewUrl': 'https://drive.google.com/uc?export=download&id=18JZjqy8Lm1GPFf1ypewxgEifrZ8cARUw',
      },
      {
        'name': 'Introduction To IT System - Last Year Paper',
        'subject': 'Introduction To IT System',
        'branch': 'Information Technology',
        'semester': '1',
        'type': 'paper',
        'size': '2MB',
        'downloadUrl': 'https://drive.google.com/uc?export=download&id=1752wOhSL44D4i64nkbtcHGMZUwOfNj6W',
        'viewUrl': 'https://drive.google.com/uc?export=download&id=1752wOhSL44D4i64nkbtcHGMZUwOfNj6W',
      },
    ];

    for (final material in materials) {
      final query = await _firestore
          .collection('materials')
          .where('name', isEqualTo: material['name'])
          .get();
      if (query.docs.isEmpty) {
        await _firestore.collection('materials').add(material);
      }
    }
  }

  Future<void> seedAll() async {
    await seedMaterials();
  }
}
