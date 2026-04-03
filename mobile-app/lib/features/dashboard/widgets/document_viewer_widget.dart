import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

class DocumentViewerWidget extends StatelessWidget {
  final String fileUrl;
  final String filename;

  const DocumentViewerWidget({
    super.key,
    required this.fileUrl,
    required this.filename,
  });

  @override
  Widget build(BuildContext context) {
    final isPdf = filename.toLowerCase().endsWith('.pdf');

    return Container(
      height: 450, // Fixed height for the previewer
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      clipBehavior:
          Clip.antiAlias, // Ensures the child widget respects the border radius
      child: isPdf
          ? SfPdfViewer.network(fileUrl, canShowScrollHead: false)
          : Image.network(
              fileUrl,
              fit: BoxFit.contain,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return const Center(child: CircularProgressIndicator());
              },
              errorBuilder: (context, error, stackTrace) => const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.broken_image, size: 48, color: Colors.grey),
                    SizedBox(height: 8),
                    Text(
                      "Failed to load image",
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
