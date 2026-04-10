import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

class LineItemsTableWidget extends StatelessWidget {
  final List<dynamic> items;

  const LineItemsTableWidget({super.key, required this.items});

  String _formatPrice(dynamic value) {
    if (value == null) return '0.00 TND';
    final parsed = double.tryParse(value.toString()) ?? 0.0;
    return '${parsed.toStringAsFixed(2)} TND';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      // Use SingleChildScrollView to prevent overflow on small screens
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(Colors.grey.shade50),
          columnSpacing: 24,
          columns: const [
            DataColumn(
              label: Text(
                'Description',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            DataColumn(
              label: Text(
                'Qty',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              numeric: true,
            ),
            DataColumn(
              label: Text(
                'U. Price',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              numeric: true,
            ),
            DataColumn(
              label: Text(
                'Total',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              numeric: true,
            ),
          ],
          rows: items.map((item) {
            final map = item as Map<String, dynamic>;
            return DataRow(
              cells: [
                DataCell(
                  Text(
                    map['description']?.toString() ?? '',
                    style: const TextStyle(color: AppColors.textPrimary),
                  ),
                ),
                DataCell(
                  Text(
                    map['quantity']?.toString() ?? '0',
                    style: const TextStyle(color: AppColors.textPrimary),
                  ),
                ),
                DataCell(
                  Text(
                    _formatPrice(map['unit_price']),
                    style: const TextStyle(color: AppColors.textPrimary),
                  ),
                ),
                DataCell(
                  Text(
                    _formatPrice(map['total_price']),
                    style: const TextStyle(color: AppColors.textPrimary),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}
