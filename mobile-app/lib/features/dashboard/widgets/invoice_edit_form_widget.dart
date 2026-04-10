import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
      return null; // Not mandatory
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
      return null; // Not mandatory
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
      return null; // Not mandatory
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
      final correctedData = <String, dynamic>{
        'total_amount': double.tryParse(_totalAmountController.text) ?? 0.0,
      };

      final vendor = _vendorController.text.trim();
      if (vendor.isNotEmpty) {
        correctedData['vendor'] = vendor;
      }

      final invoiceDate = _dateController.text.trim();
      if (invoiceDate.isNotEmpty) {
        correctedData['invoice_date'] = invoiceDate;
      }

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
          .map((c) {
            double qty = double.tryParse(c.quantity.text) ?? 1.0;
            if (qty <= 0)
              qty = 1.0; // Ensure quantity > 0 for backend validation
            return {
              'description': c.description.text.trim(),
              'quantity': qty,
              'unit_price': double.tryParse(c.unitPrice.text) ?? 0.0,
              'total_price': double.tryParse(c.totalPrice.text) ?? 0.0,
            };
          })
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
              '✓ Invoice verified & saved successfully',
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
          SegmentedDateFormField(
            controller: _dateController,
            validator: _validateDate,
          ),
          const SizedBox(height: 16),

          // Total Amount
          TextFormField(
            controller: _totalAmountController,
            validator: _validateAmount,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              labelText: 'Total Amount',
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
              labelText: 'Buyer Name',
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
              labelText: 'TVA Amount',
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
                    : const Icon(Icons.verified),
                label: Text(_isLoading ? 'Verifying...' : 'Verify & Save'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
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

/// ========================================
/// CUSTOM SEGMENTED DATE FIELD
/// ========================================
class SegmentedDateFormField extends FormField<String> {
  SegmentedDateFormField({
    super.key,
    required TextEditingController controller,
    FormFieldValidator<String>? validator,
  }) : super(
         initialValue: controller.text,
         validator: validator,
         builder: (FormFieldState<String> state) {
           return InputDecorator(
             decoration: InputDecoration(
               labelText: 'Invoice Date',
               prefixIcon: const Icon(Icons.calendar_today),
               errorText: state.errorText,
               border: OutlineInputBorder(
                 borderRadius: BorderRadius.circular(8),
               ),
               contentPadding: const EdgeInsets.symmetric(
                 horizontal: 16,
                 vertical: 12,
               ),
             ),
             child: SegmentedDateInput(
               controller: controller,
               onChanged: (val) => state.didChange(val),
             ),
           );
         },
       );
}

class SegmentedDateInput extends StatefulWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  const SegmentedDateInput({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  @override
  State<SegmentedDateInput> createState() => _SegmentedDateInputState();
}

class _SegmentedDateInputState extends State<SegmentedDateInput> {
  late TextEditingController _yearCtrl;
  late TextEditingController _monthCtrl;
  late TextEditingController _dayCtrl;

  late FocusNode _yearFocus;
  late FocusNode _monthFocus;
  late FocusNode _dayFocus;

  bool _yearError = false;
  bool _monthError = false;
  bool _dayError = false;

  @override
  void initState() {
    super.initState();
    final parts = widget.controller.text.split('-');
    _yearCtrl = TextEditingController(text: parts.isNotEmpty ? parts[0] : '');
    _monthCtrl = TextEditingController(text: parts.length > 1 ? parts[1] : '');
    _dayCtrl = TextEditingController(text: parts.length > 2 ? parts[2] : '');

    _yearFocus = FocusNode()..addListener(_handleYearFocus);
    _monthFocus = FocusNode()..addListener(_handleMonthFocus);
    _dayFocus = FocusNode()..addListener(_handleDayFocus);
  }

  @override
  void dispose() {
    _yearCtrl.dispose();
    _monthCtrl.dispose();
    _dayCtrl.dispose();
    _yearFocus.dispose();
    _monthFocus.dispose();
    _dayFocus.dispose();
    super.dispose();
  }

  void _handleYearFocus() {
    if (_yearFocus.hasFocus && _yearCtrl.text.length == 4) {
      // Select all text so the first keystroke overwrites it
      _yearCtrl.selection = const TextSelection(baseOffset: 0, extentOffset: 4);
    } else if (!_yearFocus.hasFocus) {
      if (_yearCtrl.text.isNotEmpty && _yearCtrl.text.length == 2) {
        _yearCtrl.text = '20${_yearCtrl.text}'; // Smart map 2-digit years
      } else if (_yearCtrl.text.isNotEmpty && _yearCtrl.text.length < 4) {
        _yearCtrl.text = _yearCtrl.text.padLeft(4, '0');
      }

      final y = int.tryParse(_yearCtrl.text);
      setState(() {
        _yearError = y != null && (y < 1900 || y > 2100);
      });
      _updateParent();
    }
  }

  void _handleMonthFocus() {
    if (_monthFocus.hasFocus && _monthCtrl.text.length == 2) {
      _monthCtrl.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 2,
      );
    } else if (!_monthFocus.hasFocus) {
      if (_monthCtrl.text.isNotEmpty && _monthCtrl.text.length == 1) {
        _monthCtrl.text = _monthCtrl.text.padLeft(2, '0');
      }
      final m = int.tryParse(_monthCtrl.text);
      setState(() {
        _monthError = m != null && (m < 1 || m > 12);
      });
      _updateParent();
    }
  }

  void _handleDayFocus() {
    if (_dayFocus.hasFocus && _dayCtrl.text.length == 2) {
      _dayCtrl.selection = const TextSelection(baseOffset: 0, extentOffset: 2);
    } else if (!_dayFocus.hasFocus) {
      if (_dayCtrl.text.isNotEmpty && _dayCtrl.text.length == 1) {
        _dayCtrl.text = _dayCtrl.text.padLeft(2, '0');
      }
      final d = int.tryParse(_dayCtrl.text);
      setState(() {
        _dayError = d != null && (d < 1 || d > 31);
      });
      _updateParent();
    }
  }

  void _updateParent() {
    // Only update parent if at least one field has data
    if (_yearCtrl.text.isEmpty &&
        _monthCtrl.text.isEmpty &&
        _dayCtrl.text.isEmpty) {
      widget.controller.text = '';
      widget.onChanged('');
      return;
    }

    final y = _yearCtrl.text.padLeft(4, '0');
    final m = _monthCtrl.text.padLeft(2, '0');
    final d = _dayCtrl.text.padLeft(2, '0');

    final dateStr = '$y-$m-$d';
    widget.controller.text = dateStr;
    widget.onChanged(dateStr);
  }

  Widget _buildSegment({
    required TextEditingController ctrl,
    required FocusNode focus,
    required String hint,
    required int maxLength,
    required double width,
    required bool hasError,
    required ValueChanged<String> onChanged,
  }) {
    return SizedBox(
      width: width,
      child: TextField(
        controller: ctrl,
        focusNode: focus,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        maxLength: maxLength,
        onChanged: onChanged,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: hasError ? AppColors.error : AppColors.textPrimary,
          fontSize: 16,
          letterSpacing: 2,
        ),
        decoration: InputDecoration(
          hintText: hint,
          counterText: '',
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 2),
          hintStyle: TextStyle(color: Colors.grey.shade400, letterSpacing: 2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildSegment(
          ctrl: _yearCtrl,
          focus: _yearFocus,
          hint: 'YYYY',
          maxLength: 4,
          width: 56,
          hasError: _yearError,
          onChanged: (val) {
            _updateParent();
            if (val.length == 4) _monthFocus.requestFocus(); // Auto-advance
          },
        ),
        const Text(
          ' - ',
          style: TextStyle(
            color: Colors.grey,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        _buildSegment(
          ctrl: _monthCtrl,
          focus: _monthFocus,
          hint: 'MM',
          maxLength: 2,
          width: 36,
          hasError: _monthError,
          onChanged: (val) {
            _updateParent();
            if (val.length == 2) _dayFocus.requestFocus(); // Auto-advance
          },
        ),
        const Text(
          ' - ',
          style: TextStyle(
            color: Colors.grey,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        _buildSegment(
          ctrl: _dayCtrl,
          focus: _dayFocus,
          hint: 'DD',
          maxLength: 2,
          width: 36,
          hasError: _dayError,
          onChanged: (val) {
            _updateParent();
            if (val.length == 2) _dayFocus.unfocus(); // Complete
          },
        ),
      ],
    );
  }
}
