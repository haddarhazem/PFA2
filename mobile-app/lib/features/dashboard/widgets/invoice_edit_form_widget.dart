import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/core/theme/app_colors.dart';
import 'package:invoice_scanner/core/providers/app_providers.dart';

/// ========================================
/// SCRUM-118: EditableInvoiceFormWidget
/// ========================================
/// Displays an editable form for user corrections to invoice data.
/// Features:
/// - TextEditingControllers pre-filled with OCR data (SCRUM-118b)
/// - Form validation for dates and amounts (SCRUM-118c)
/// - Save button that calls PATCH API
/// - Cancel button to return to read mode
class InvoiceEditFormWidget extends ConsumerStatefulWidget {
  final Map<String, dynamic> ocrResult;
  final String invoiceId;
  final VoidCallback onSaveSuccess;
  final VoidCallback onCancel;

  const InvoiceEditFormWidget({
    super.key,
    required this.ocrResult,
    required this.invoiceId,
    required this.onSaveSuccess,
    required this.onCancel,
  });

  @override
  ConsumerState<InvoiceEditFormWidget> createState() =>
      _InvoiceEditFormWidgetState();
}

class _InvoiceEditFormWidgetState extends ConsumerState<InvoiceEditFormWidget> {
  // ========================================
  // SCRUM-118b: TextEditingControllers for user input
  // ========================================
  late TextEditingController _vendorController;
  late TextEditingController _dateController;
  late TextEditingController _totalAmountController;
  late TextEditingController _currencyController;

  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initializeControllers();
  }

  void _initializeControllers() {
    // ========================================
    // SCRUM-118b: Pre-fill controllers with OCR data
    // ========================================
    final ocr = widget.ocrResult;

    _vendorController = TextEditingController(
      text: ocr['vendor_name'] as String? ?? '',
    );

    _dateController = TextEditingController(
      text: _formatDate(ocr['invoice_date']) ?? '',
    );

    _totalAmountController = TextEditingController(
      text: (ocr['total_amount'] ?? '').toString(),
    );

    _currencyController = TextEditingController(
      text: ocr['currency'] as String? ?? 'USD',
    );
  }

  /// Safely format a date string from OCR data
  String? _formatDate(dynamic dateValue) {
    if (dateValue == null) return null;
    if (dateValue is String) {
      // Already formatted or near-formatted
      if (RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(dateValue)) {
        return dateValue.substring(0, 10);
      }
      // Try to parse and reformat
      try {
        final parsed = DateTime.tryParse(dateValue);
        if (parsed != null) {
          return '${parsed.year}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
        }
      } catch (e) {
        return null;
      }
    }
    return null;
  }

  @override
  void dispose() {
    // ========================================
    // SCRUM-118b: Dispose text controllers
    // ========================================
    _vendorController.dispose();
    _dateController.dispose();
    _totalAmountController.dispose();
    _currencyController.dispose();
    super.dispose();
  }

  // ========================================
  // SCRUM-118c: Validation methods
  // ========================================
  String? _validateVendor(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Vendor name is required';
    }
    if (value.length < 2) {
      return 'Vendor name must be at least 2 characters';
    }
    if (value.length > 255) {
      return 'Vendor name must not exceed 255 characters';
    }
    return null;
  }

  String? _validateDate(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Invoice date is required';
    }
    // Validate YYYY-MM-DD format
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
      return 'Date must be in YYYY-MM-DD format';
    }
    // Validate it's a real date
    try {
      final date = DateTime.parse(value);
      if (date.isAfter(DateTime.now())) {
        return 'Invoice date cannot be in the future';
      }
    } catch (e) {
      return 'Invalid date';
    }
    return null;
  }

  String? _validateAmount(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Total amount is required';
    }
    try {
      final amount = double.parse(value);
      if (amount < 0) {
        return 'Amount cannot be negative';
      }
      if (amount > 999999.99) {
        return 'Amount seems unreasonably large';
      }
    } catch (e) {
      return 'Please enter a valid amount (e.g., 123.45)';
    }
    return null;
  }

  String? _validateCurrency(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Currency is required';
    }
    if (value.length != 3) {
      return 'Currency code must be 3 letters (e.g., USD, EUR)';
    }
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(value.toUpperCase())) {
      return 'Currency code must contain only letters';
    }
    return null;
  }

  void _handleSave() async {
    if (!_formKey.currentState!.validate()) {
      setState(() => _errorMessage = null);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // ========================================
      // SCRUM-118: Prepare corrected data payload
      // ========================================
      final correctedData = {
        'vendor_name': _vendorController.text.trim(),
        'invoice_date': _dateController.text.trim(),
        'total_amount': double.parse(_totalAmountController.text),
        'currency': _currencyController.text.trim().toUpperCase(),
      };

      // ========================================
      // SCRUM-118: Call PATCH endpoint via repository
      // ========================================
      final repository = ref.read(invoiceRepositoryProvider);
      await repository.updateInvoiceData(widget.invoiceId, correctedData);

      // Success: Return to read mode
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '✓ Invoice updated successfully',
              style: TextStyle(color: Colors.white),
            ),
            backgroundColor: AppColors.success,
            duration: Duration(seconds: 2),
          ),
        );
        widget.onSaveSuccess();
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_errorMessage ?? 'Failed to update invoice'),
            backgroundColor: AppColors.error,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ========================================
          // SCRUM-118c: Editable form fields with validation
          // ========================================
          // Vendor Name
          TextFormField(
            controller: _vendorController,
            validator: _validateVendor,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              labelText: 'Vendor Name',
              hintText: 'e.g., Acme Corp',
              prefixIcon: const Icon(Icons.business),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
            enabled: !_isLoading,
          ),
          const SizedBox(height: 16),

          // Invoice Date
          TextFormField(
            controller: _dateController,
            validator: _validateDate,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              labelText: 'Invoice Date',
              hintText: 'YYYY-MM-DD',
              prefixIcon: const Icon(Icons.calendar_today),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
            enabled: !_isLoading,
            keyboardType: TextInputType.datetime,
          ),
          const SizedBox(height: 16),

          // Total Amount
          TextFormField(
            controller: _totalAmountController,
            validator: _validateAmount,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              labelText: 'Total Amount',
              hintText: 'e.g., 1234.56',
              prefixIcon: const Icon(Icons.attach_money),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
            enabled: !_isLoading,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: false,
            ),
          ),
          const SizedBox(height: 16),

          // Currency
          TextFormField(
            controller: _currencyController,
            validator: _validateCurrency,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              labelText: 'Currency',
              hintText: 'USD',
              prefixIcon: const Icon(Icons.language),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
            enabled: !_isLoading,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.characters,
          ),
          const SizedBox(height: 24),

          // Error message if any
          if (_errorMessage != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.error),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: AppColors.error,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_errorMessage != null) const SizedBox(height: 24),

          // Action Buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              // Cancel button
              OutlinedButton(
                onPressed: _isLoading ? null : widget.onCancel,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 12),
              // Save button
              ElevatedButton.icon(
                onPressed: _isLoading ? null : _handleSave,
                icon: _isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : const Icon(Icons.save),
                label: Text(_isLoading ? 'Saving...' : 'Save Changes'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
