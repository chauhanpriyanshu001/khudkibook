import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class BookMaterial {
  final String id;
  final String name;
  final String branch;
  final String semester;
  final String subject;
  final String type; // book, syllabus, paper, notes
  final String description;
  final String downloadUrl;
  final String viewUrl;
  final String imageUrl;
  final String size;
  final DateTime? createdAt;

  BookMaterial({
    required this.id,
    required this.name,
    required this.branch,
    required this.semester,
    required this.subject,
    required this.type,
    this.description = '',
    required this.downloadUrl,
    this.viewUrl = '',
    this.imageUrl = '',
    this.size = '',
    this.createdAt,
  });

  factory BookMaterial.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return BookMaterial(
      id: doc.id,
      name: data['name'] ?? '',
      branch: data['branch'] ?? '',
      semester: data['semester'] ?? '',
      subject: data['subject'] ?? '',
      type: data['type'] ?? 'book',
      description: data['description'] ?? '',
      downloadUrl: data['downloadUrl'] ?? '',
      viewUrl: data['viewUrl'] ?? data['downloadUrl'] ?? '',
      imageUrl: data['imageUrl'] ?? '',
      size: data['size'] ?? '',
      createdAt: data['createdAt']?.toDate(),
    );
  }

  factory BookMaterial.fromMap(Map<String, dynamic> map) {
    return BookMaterial(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      branch: map['branch'] ?? '',
      semester: map['semester'] ?? '',
      subject: map['subject'] ?? '',
      type: map['type'] ?? 'book',
      description: map['description'] ?? '',
      downloadUrl: map['downloadUrl'] ?? map['durl'] ?? '',
      viewUrl: map['viewUrl'] ?? map['surl'] ?? '',
      imageUrl: map['imageUrl'] ?? map['image'] ?? '',
      size: map['size'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'branch': branch,
      'semester': semester,
      'subject': subject,
      'type': type,
      'description': description,
      'downloadUrl': downloadUrl,
      'viewUrl': viewUrl,
      'imageUrl': imageUrl,
      'size': size,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  String get typeIcon {
    switch (type) {
      case 'book':
        return '📚';
      case 'syllabus':
        return '📋';
      case 'paper':
        return '📝';
      case 'notes':
        return '📖';
      default:
        return '📄';
    }
  }

  IconData get typeIconData {
    switch (type) {
      case 'book':
        return Icons.menu_book_rounded;
      case 'syllabus':
        return Icons.assignment_rounded;
      case 'paper':
        return Icons.edit_note_rounded;
      case 'notes':
        return Icons.sticky_note_2_rounded;
      default:
        return Icons.description_rounded;
    }
  }

  Color get typeColor {
    switch (type) {
      case 'book':
        return Colors.blue.shade600;
      case 'syllabus':
        return Colors.green.shade600;
      case 'paper':
        return Colors.orange.shade700;
      case 'notes':
        return Colors.purple.shade600;
      default:
        return Colors.teal.shade600;
    }
  }
}
