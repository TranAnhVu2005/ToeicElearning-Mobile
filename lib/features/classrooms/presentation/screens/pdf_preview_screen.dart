import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
class PdfPreviewScreen extends StatelessWidget {
  const PdfPreviewScreen({super.key, required this.bytes, required this.title});
  final Uint8List bytes;
  final String title;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(child: PdfViewer.data(bytes, sourceName: title)),
  );
}

