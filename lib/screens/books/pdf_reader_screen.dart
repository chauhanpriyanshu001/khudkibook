import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';
import 'package:velocity_x/velocity_x.dart';

/// Renders a downloaded PDF file fully inside the app so users never need to
/// open it in a third-party viewer (which would let them export/save it).
class PdfReaderScreen extends StatefulWidget {
  final String title;
  final String filePath;

  const PdfReaderScreen({
    super.key,
    required this.title,
    required this.filePath,
  });

  @override
  State<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends State<PdfReaderScreen> {
  late PdfControllerPinch _controller;

  @override
  void initState() {
    super.initState();
    _controller = PdfControllerPinch(
      document: PdfDocument.openFile(widget.filePath),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade900,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.grey.shade900,
        foregroundColor: Colors.white,
        title: widget.title.text.bold.make(),
      ),
      body: PdfViewPinch(
        controller: _controller,
        backgroundDecoration: BoxDecoration(color: Colors.grey.shade900),
        onDocumentError: (e) =>
            debugPrint('PdfReader error: $e'),
      ),
    );
  }
}