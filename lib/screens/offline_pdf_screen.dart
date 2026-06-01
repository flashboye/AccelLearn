import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';

class OfflinePdfScreen extends StatelessWidget {
  final String filePath;
  final String title;

  const OfflinePdfScreen({
    super.key,
    required this.filePath,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: PDFView(
        filePath: filePath,
        enableSwipe: true,
        swipeHorizontal: false,
        autoSpacing: true,
        pageFling: true,
      ),
    );
  }
}