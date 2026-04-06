import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/core/theme/app_colors.dart';
import 'package:invoice_scanner/controllers/invoice_detail_provider.dart';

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
  late TextEditingController _buyerController;
  late TextEditingController _matriculeFiscalController;
  late TextEditingController _dateController;
  late TextEditingController _totalAmountController;
  late TextEditingController _tvaAmountController;

  // ========================================
  // SCRUM-132: Line Items controllers
  // ========================================
  final List<LineItemControllers> _lineItemControllers = [];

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

    _buyerController = TextEditingController(
      text: ocr['buyer_name'] as String? ?? '',
    );

    _matriculeFiscalController = TextEditingController(
      text: ocr['matricule_fiscal'] as String? ?? '',
    );

    _dateController = TextEditingController(
      text: _formatDate(ocr['invoice_date']) ?? '',
    );

    _totalAmountController = TextEditingController(
      text: (ocr['total_amount'] ?? '').toString(),
    );

    _tvaAmountController = TextEditingController(
      text: (ocr['tva_amount'] ?? '').toString(),
    );

    // ========================================
    // SCRUM-132: Initialize line items
    // ========================================
    final items = ocr['line_items'] as List<dynamic>? ?? [];
    for (var item in items) {
      final map = item as Map<String, dynamic>;
      _lineItemControllers.add(
        LineItemControllers(
          description: TextEditingController(
            text: map['description']?.toString() ?? '',
          ),
          quantity: TextEditingController(
            text: map['quantity']?.toString() ?? '0',
          ),
          unitPrice: TextEditingController(
            text: map['unit_price']?.toString() ?? '0.00',
          ),
          totalPrice: TextEditingController(
            text: map['total_price']?.toString() ?? '0.00',
          ),
        ),
      );
    }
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
    _buyerController.dispose();
    _matriculeFiscalController.dispose();
    _dateController.dispose();
    _totalAmountController.dispose();
    _tvaAmountController.dispose();
    for (var controllers in _lineItemControllers) {
      controllers.dispose();
    }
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

  String? _validateBuyer(String? value) {
    // Buyer is optional, but if provided, validate length
    if (value != null && value.isNotEmpty) {
      if (value.length > 255) {
        return 'Buyer name must not exceed 255 characters';
      }
    }
    return null;
  }

  String? _validateMatriculeFiscal(String? value) {
    // Matricule Fiscal is optional, but if provided, validate length
    if (value != null && value.isNotEmpty) {
      if (value.length > 50) {
        return 'Matricule Fiscal must not exceed 50 characters';
      }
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
      return 'invalid date';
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

  String? _validateOptionalAmount(String? value) {
    // TVA amount is optional, but if provided, must be valid
    if (value == null || value.trim().isEmpty) {
      return null; // Optional field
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
      // SCRUM-122: Prepare corrected data payload
      // ========================================
      final correctedData = {
        'vendor': _vendorController.text.trim(),
        'invoice_date': _dateController.text.trim(),
        'total_amount': double.parse(_totalAmountController.text),
      };

      // Add optional fields if provided
      final buyer = _buyerController.text.trim();
      if (buyer.isNotEmpty) {
        correctedData['buyer'] = buyer;
      }

      final matricule = _matriculeFiscalController.text.trim();
      if (matricule.isNotEmpty) {
        correctedData['matricule_fiscal'] = matricule;
      }

      final tva = _tvaAmountController.text.trim();
      if (tva.isNotEmpty) {
        correctedData['tva_amount'] = double.parse(tva);
      }

      // ========================================
      // SCRUM-134: Format and validate line items payload
      // ========================================
      final updatedLineItems = _lineItemControllers
          // Filter out empty rows (e.g., if user clicked "Add" but left it blank)
          .where((c) => c.description.text.trim().isNotEmpty)
          .map(
            (c) => {
              'description': c.description.text.trim(),
              'quantity': double.tryParse(c.quantity.text) ?? 0.0,
              'unit_price': double.tryParse(c.unitPrice.text) ?? 0.0,
              'total_price': double.tryParse(c.totalPrice.text) ?? 0.0,
            },
          )
          .toList();
      correctedData['line_items'] = updatedLineItems;

      // ========================================
      // SCRUM-122c: Call mutation via Riverpod provider
      // ========================================
      final notifier = ref.read(
        updateInvoiceProvider(widget.invoiceId).notifier,
      );
      await notifier.updateInvoice(
        invoiceId: widget.invoiceId,
        correctedData: correctedData,
      );

      // Success: Return to read mode immediately (don't wait for setState)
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
        // Close form immediately - don't wait for loading state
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
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: false,
            ),
          ),
          const SizedBox(height: 16),

          // Buyer Name (optional)
          TextFormField(
            controller: _buyerController,
            validator: _validateBuyer,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              labelText: 'Buyer Name (Optional)',
              hintText: 'e.g., Your Company',
              prefixIcon: const Icon(Icons.person),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Matricule Fiscal (optional)
          TextFormField(
            controller: _matriculeFiscalController,
            validator: _validateMatriculeFiscal,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              labelText: 'Matricule Fiscal (Optional)',
              hintText: 'e.g., 1234567890',
              prefixIcon: const Icon(Icons.badge),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // TVA Amount (optional)
          TextFormField(
            controller: _tvaAmountController,
            validator: _validateOptionalAmount,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              labelText: 'TVA Amount (Optional)',
              hintText: 'e.g., 234.56',
              prefixIcon: const Icon(Icons.percent),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: false,
            ),
          ),
          const SizedBox(height: 24),

          // ========================================
          // SCRUM-132 & SCRUM-133: Line Items Edit UI
          // ========================================
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Line Items",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    _lineItemControllers.add(
                      LineItemControllers(
                        description: TextEditingController(),
                        quantity: TextEditingController(text: '1.0'),
                        unitPrice: TextEditingController(text: '0.00'),
                        totalPrice: TextEditingController(text: '0.00'),
                      ),
                    );
                  });
                },
                icon: const Icon(Icons.add),
                label: const Text("Add Item"),
              ),
            ],
          ),
          const SizedBox(height: 12),

          ..._lineItemControllers.asMap().entries.map((entry) {
            final index = entry.key;
            final controllers = entry.value;

            return Card(
              margin: const EdgeInsets.only(bottom: 16),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: Colors.grey.shade300),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: controllers.description,
                            decoration: InputDecoration(
                              labelText: 'Item ${index + 1} Description',
                              border: const OutlineInputBorder(),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            color: AppColors.error,
                          ),
                          onPressed: () {
                            setState(() {
                              controllers.dispose();
                              _lineItemControllers.removeAt(index);
                            });
                          },
                          tooltip: 'Remove Item',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: controllers.quantity,
                            decoration: const InputDecoration(
                              labelText: 'Qty',
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) {
                              final qty =
                                  double.tryParse(controllers.quantity.text) ??
                                  0.0;
                              final price =
                                  double.tryParse(controllers.unitPrice.text) ??
                                  0.0;
                              controllers.totalPrice.text = (qty * price)
                                  .toStringAsFixed(2);
                            },
                            validator: (val) {
                              if (val != null &&
                                  val.isNotEmpty &&
                                  double.tryParse(val) == null) {
                                return 'Invalid';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: controllers.unitPrice,
                            decoration: const InputDecoration(
                              labelText: 'U. Price',
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) {
                              final qty =
                                  double.tryParse(controllers.quantity.text) ??
                                  0.0;
                              final price =
                                  double.tryParse(controllers.unitPrice.text) ??
                                  0.0;
                              controllers.totalPrice.text = (qty * price)
                                  .toStringAsFixed(2);
                            },
                            validator: (val) {
                              if (val != null &&
                                  val.isNotEmpty &&
                                  double.tryParse(val) == null) {
                                return 'Invalid';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: controllers.totalPrice,
                            decoration: const InputDecoration(
                              labelText: 'Total',
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: (val) {
                              if (val != null &&
                                  val.isNotEmpty &&
                                  double.tryParse(val) == null) {
                                return 'Invalid';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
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

/// Helper class to hold the controllers for a single dynamic line item.
class LineItemControllers {
  final TextEditingController description;
  final TextEditingController quantity;
  final TextEditingController unitPrice;
  final TextEditingController totalPrice;

  LineItemControllers({
    required this.description,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
  });

  void dispose() {
    description.dispose();
    quantity.dispose();
    unitPrice.dispose();
    totalPrice.dispose();
  }
}
