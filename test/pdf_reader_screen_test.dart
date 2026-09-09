import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khudkibook/screens/books/pdf_reader_screen.dart';
import 'package:pdfx/pdfx.dart';
import 'package:pdfx/src/renderer/interfaces/platform.dart';

class FakePdfxPlatform extends PdfxPlatform {
  FakePdfxPlatform({required this.document});

  final PdfDocument document;

  @override
  Future<PdfDocument> openFile(String filePath, {String? password}) async =>
      document;

  @override
  Future<PdfDocument> openAsset(String name, {String? password}) async =>
      document;

  @override
  Future<PdfDocument> openData(FutureOr<Uint8List> data,
          {String? password}) async =>
      document;
}

class FakePdfDocument extends PdfDocument {
  FakePdfDocument()
      : super(sourceName: 'fake.pdf', id: 'doc-1', pagesCount: 1);

  @override
  Future<PdfPage> getPage(int pageNumber,
      {bool autoCloseAndroid = false}) async {
    if (pageNumber == 1) return FakePdfPage(document: this);
    throw RangeError.range(pageNumber, 1, pagesCount, 'pageNumber');
  }

  @override
  Future<void> close() async {}

  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => id.hashCode;
}

class FakePdfPage extends PdfPage {
  FakePdfPage({required PdfDocument document})
      : super(
          document: document,
          id: 'page-1',
          pageNumber: 1,
          width: 720,
          height: 1280,
          autoCloseAndroid: false,
        );

  @override
  Future<PdfPageImage?> render({
    required double width,
    required double height,
    PdfPageImageFormat format = PdfPageImageFormat.jpeg,
    String? backgroundColor,
    Rect? cropRect,
    int quality = 100,
    bool forPrint = false,
    bool removeTempFile = true,
  }) async =>
      null;

  @override
  Future<PdfPageTexture> createTexture() async =>
      FakePdfPageTexture(pageId: id);

  @override
  Future<void> close() async {}

  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => id.hashCode;
}

class FakePdfPageTexture extends PdfPageTexture {
  FakePdfPageTexture({required String? pageId})
      : super(id: 1, pageId: pageId, pageNumber: 1);

  @override
  int? get textureWidth => 720;

  @override
  int? get textureHeight => 1280;

  @override
  bool get hasUpdatedTexture => true;

  @override
  Future<void> dispose() async {}

  @override
  Future<bool> updateRect({
    required String documentId,
    int destinationX = 0,
    int destinationY = 0,
    int? width,
    int? height,
    int sourceX = 0,
    int sourceY = 0,
    int? textureWidth,
    int? textureHeight,
    double? fullWidth,
    double? fullHeight,
    String? backgroundColor,
    bool allowAntiAliasing = true,
  }) async =>
      true;

  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => id.hashCode;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('PdfReaderScreen lays out a loaded document without intrinsic errors',
      (tester) async {
    PdfxPlatform.instance = FakePdfxPlatform(document: FakePdfDocument());
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 2.0;

    await tester.pumpWidget(
      const MaterialApp(
        home: PdfReaderScreen(
          title: 'Test Book',
          filePath: '/dev/test/file/path/file.pdf',
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}