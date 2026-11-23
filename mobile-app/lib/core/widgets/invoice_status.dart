import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// One vocabulary for an invoice's place in the pipeline, in the owner's
/// words rather than the API's (`completed` means "ready for you to check").
enum InvoiceStage {
  queued,
  reading,
  toReview,
  verified,
  failed,
  rejected;

  static InvoiceStage fromApi(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return InvoiceStage.queued;
      case 'processing':
        return InvoiceStage.reading;
      case 'completed':
        return InvoiceStage.toReview;
      case 'verified':
      case 'corrected':
        return InvoiceStage.verified;
      case 'rejected':
        return InvoiceStage.rejected;
      case 'failed':
      default:
        return InvoiceStage.failed;
    }
  }

  String get label {
    switch (this) {
      case InvoiceStage.queued:
        return 'Queued';
      case InvoiceStage.reading:
        return 'Reading';
      case InvoiceStage.toReview:
        return 'To review';
      case InvoiceStage.verified:
        return 'Verified';
      case InvoiceStage.failed:
        return "Couldn't read";
      case InvoiceStage.rejected:
        return 'Rejected';
    }
  }

  /// What the owner should do next, for the details screen.
  String get hint {
    switch (this) {
      case InvoiceStage.queued:
        return 'Uploaded. Reading starts in a moment.';
      case InvoiceStage.reading:
        return 'Reading the document. This takes up to a minute.';
      case InvoiceStage.toReview:
        return 'Check the numbers against the document, then verify.';
      case InvoiceStage.verified:
        return 'Checked and ready to export as TEIF XML.';
      case InvoiceStage.failed:
        return "The document couldn't be read. Try a sharper photo or the PDF.";
      case InvoiceStage.rejected:
        return 'This invoice was rejected.';
    }
  }

  /// Studs reached, out of [StudRow.count]: uploaded, read, verified.
  int get studs {
    switch (this) {
      case InvoiceStage.queued:
        return 1;
      case InvoiceStage.reading:
        return 1;
      case InvoiceStage.toReview:
        return 2;
      case InvoiceStage.verified:
        return 3;
      case InvoiceStage.failed:
      case InvoiceStage.rejected:
        return 1;
    }
  }

  /// The stud currently in progress (pulses), if any.
  bool get isWorking =>
      this == InvoiceStage.queued || this == InvoiceStage.reading;

  /// Needs the owner: shown in bougainvillea.
  bool get needsAttention =>
      this == InvoiceStage.toReview ||
      this == InvoiceStage.failed ||
      this == InvoiceStage.rejected;

  bool get isFailure =>
      this == InvoiceStage.failed || this == InvoiceStage.rejected;

  Color color(AppPalette p) {
    if (this == InvoiceStage.verified) return p.verified;
    if (needsAttention) return p.attention;
    return p.inkMuted;
  }
}
