import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import 'line_items_table_widget.dart';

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
            LineItemsTableWidget(items: lineItems),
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
}
