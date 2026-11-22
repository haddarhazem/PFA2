import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import '../../../core/theme/app_colors.dart';

/// The original document, framed so the owner can compare it with the
/// extracted numbers.
class DocumentViewerWidget extends StatelessWidget {
  final String fileUrl;
  final double height;
  final String filename;

  const DocumentViewerWidget({
    super.key,
    required this.fileUrl,
    this.height = 460,
    required this.filename,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme;
    final isPdf = filename.toLowerCase().endsWith('.pdf');

    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.surfaceSunk,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: isPdf
          ? SfPdfViewer.network(fileUrl, canShowScrollHead: false)
          : InteractiveViewer(
              maxScale: 4,
              child: Image.network(
                fileUrl,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return const Center(child: CircularProgressIndicator());
                },
                errorBuilder: (context, error, stackTrace) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.broken_image_outlined,
                          size: 40,
                          color: p.inkMuted,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "Couldn't load the document",
                          style: t.bodyMedium?.copyWith(color: p.inkMuted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
