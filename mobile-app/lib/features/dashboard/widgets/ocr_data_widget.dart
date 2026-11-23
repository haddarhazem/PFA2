import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/formatters.dart';
import 'line_items_table_widget.dart';

/// The AI-extracted fields, laid out to be checked against the document:
/// the total first, then the identifying fields, then the line items.
class OcrDataWidget extends StatelessWidget {
  final Map<String, dynamic> ocrResult;

  /// False when the screen already shows the total in its cobalt band.
  final bool showTotal;

  const OcrDataWidget({
    super.key,
    required this.ocrResult,
    this.showTotal = true,
  });

  String? _text(String key) {
    final v = ocrResult[key]?.toString().trim();
    const unknown = {'', 'unknown', 'unknown vendor', 'null'};
    return (v == null || unknown.contains(v.toLowerCase())) ? null : v;
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme;
    final lineItems = ocrResult['line_items'] as List<dynamic>? ?? [];
    final currency = _text('currency') ?? 'TND';
    final tva = parseAmount(ocrResult['tva_amount']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showTotal) ...[
          // The number the owner checks first.
          Text('Total', style: t.bodyMedium?.copyWith(color: p.inkMuted)),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: formatAmount(ocrResult['total_amount']),
                  style: t.displaySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: -1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                TextSpan(
                  text: '  $currency',
                  style: t.titleMedium?.copyWith(color: p.inkMuted),
                ),
              ],
            ),
          ),
          if (tva != null) ...[
            const SizedBox(height: 4),
            Text(
              'including TVA ${formatAmount(tva)} $currency',
              style: t.bodyMedium?.copyWith(
                color: p.inkMuted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
          const SizedBox(height: 28),
        ],
        Text('Details', style: t.titleMedium),
        const SizedBox(height: 10),
        _FieldGroup(
          fields: [
            ('Vendor', _text('vendor_name')),
            ('Buyer', _text('buyer_name')),
            ('Matricule fiscal', _text('matricule_fiscal')),
            (
              'Invoice date',
              _text('invoice_date') == null
                  ? null
                  : formatApiDate(ocrResult['invoice_date']),
            ),
          ],
        ),
        if (lineItems.isNotEmpty) ...[
          const SizedBox(height: 28),
          Text('Line items · ${lineItems.length}', style: t.titleMedium),
          const SizedBox(height: 10),
          LineItemsTableWidget(items: lineItems),
        ],
      ],
    );
  }
}

/// Label on the left, value on the right, hairlines between: a grouped list,
/// not a stack of cards. Missing values read "Not found" so the owner knows
/// to fill them in.
class _FieldGroup extends StatelessWidget {
  const _FieldGroup({required this.fields});

  final List<(String, String?)> fields;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        children: [
          for (var i = 0; i < fields.length; i++) ...[
            if (i > 0) Divider(indent: 16, endIndent: 16, color: p.hairline),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 128,
                    child: Text(
                      fields[i].$1,
                      style: t.bodyMedium?.copyWith(color: p.inkMuted),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      fields[i].$2 ?? 'Not found',
                      textAlign: TextAlign.right,
                      style: fields[i].$2 == null
                          ? t.bodyMedium?.copyWith(
                              color: p.attention,
                              fontWeight: FontWeight.w600,
                            )
                          : t.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
