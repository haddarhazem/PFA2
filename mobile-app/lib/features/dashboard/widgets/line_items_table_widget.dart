import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/formatters.dart';

/// Line items as rows that fit a phone: description, then quantity × unit
/// price, with the line total right-aligned in tabular figures. Replaces a
/// sideways-scrolling table.
class LineItemsTableWidget extends StatelessWidget {
  final List<dynamic> items;

  const LineItemsTableWidget({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme;
    const tabular = [FontFeature.tabularFigures()];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) Divider(indent: 16, endIndent: 16, color: p.hairline),
            Builder(
              builder: (context) {
                final map = items[i] as Map<String, dynamic>;
                final description =
                    map['description']?.toString().trim().isNotEmpty == true
                    ? map['description'].toString()
                    : 'Item ${i + 1}';
                final qty = parseAmount(map['quantity']);
                final qtyText = qty == null
                    ? '–'
                    : (qty == qty.roundToDouble()
                          ? qty.toInt().toString()
                          : formatAmount(qty, decimals: 2));
                final lineTotal = map['total_price'] ?? map['total'];

                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(description, style: t.bodyMedium),
                            const SizedBox(height: 2),
                            Text(
                              '$qtyText × ${formatAmount(map['unit_price'])}',
                              style: t.bodySmall?.copyWith(
                                fontFeatures: tabular,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        formatAmount(lineTotal),
                        style: t.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontFeatures: tabular,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
