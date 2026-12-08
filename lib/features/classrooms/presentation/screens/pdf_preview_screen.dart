import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';

/// Màn hình xem trước tài liệu/bài nộp PDF trực tiếp bằng `flutter_pdfview`
/// từ dữ liệu nhị phân (`Uint8List`) tải về kèm JWT, không cần mở trình duyệt ngoài.
class PdfPreviewScreen extends StatefulWidget {
  const PdfPreviewScreen({super.key, required this.bytes, required this.title});

  final Uint8List bytes;
  final String title;

  @override
  State<PdfPreviewScreen> createState() => _PdfPreviewScreenState();
}

class _PdfPreviewScreenState extends State<PdfPreviewScreen> {
  int _currentPage = 0;
  int _totalPages = 0;
  String? _error;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title),
      actions: [
        if (_totalPages > 0)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text('${_currentPage + 1} / $_totalPages'),
            ),
          ),
      ],
    ),
    body: SafeArea(
      child: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Không hiển thị được tệp PDF.\n$_error',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : PDFView(
              pdfData: widget.bytes,
              enableSwipe: true,
              autoSpacing: true,
              pageFling: true,
              onRender: (pages) {
                if (mounted) {
                  setState(() => _totalPages = pages ?? 0);
                }
              },
              onPageChanged: (page, total) {
                if (mounted) {
                  setState(() {
                    _currentPage = page ?? 0;
                    _totalPages = total ?? _totalPages;
                  });
                }
              },
              onError: (error) {
                if (mounted) {
                  setState(() => _error = error.toString());
                }
              },
              onPageError: (page, error) {
                if (mounted) {
                  setState(() => _error = 'Trang $page: $error');
                }
              },
            ),
    ),
  );
}
