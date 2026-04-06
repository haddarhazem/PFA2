import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

class OcrDataWidget extends StatelessWidget {
  final Map<String, dynamic> ocrResult;

  const OcrDataWidget({super.key, required this.ocrResult});

  @override
  Widget build(BuildContext context) {
    final lineItems = ocrResult['line_items'] as List<dynamic>? ?? [];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDataRow(
            "Vendor",
            ocrResult['vendor_name']?.toString() ?? 'Unknown',
          ),
          const Divider(height: 24),
          _buildDataRow(
            "Buyer",
            ocrResult['buyer_name']?.toString() ?? 'Unknown',
          ),
          const Divider(height: 24),
          _buildDataRow(
            "Matricule Fiscal",
            ocrResult['matricule_fiscal']?.toString() ?? 'Unknown',
          ),
          const Divider(height: 24),
          _buildDataRow(
            "Date",
            ocrResult['invoice_date']?.toString() ?? 'Unknown',
          ),
          const Divider(height: 24),
          _buildDataRow(
            "Total Amount",
            "${ocrResult['total_amount'] ?? '0.00'} ${ocrResult['currency'] ?? 'TND'}",
          ),
          const Divider(height: 24),
          _buildDataRow(
            "TVA Amount",
            "${ocrResult['tva_amount'] ?? '0.00'} ${ocrResult['currency'] ?? 'TND'}",
          ),

          // Conditionally render Line Items table if data exists
          if (lineItems.isNotEmpty) ...[
            const SizedBox(height: 32),
            const Text(
              "Line Items",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            _buildLineItemsTable(lineItems),
          ],
        ],
      ),
    );
  }

  Widget _buildDataRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(
            value,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }

  Widget _buildLineItemsTable(List<dynamic> items) {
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
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            DataColumn(
              label: Text('Qty', style: TextStyle(fontWeight: FontWeight.bold)),
              numeric: true,
            ),
            DataColumn(
              label: Text(
                'U. Price',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              numeric: true,
            ),
            DataColumn(
              label: Text(
                'Total',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              numeric: true,
            ),
          ],
          rows: items.map((item) {
            final map = item as Map<String, dynamic>;
            return DataRow(
              cells: [
                DataCell(Text(map['description']?.toString() ?? '')),
                DataCell(Text(map['quantity']?.toString() ?? '0')),
                DataCell(Text(map['unit_price']?.toString() ?? '0.00')),
                DataCell(Text(map['total_price']?.toString() ?? '0.00')),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}
