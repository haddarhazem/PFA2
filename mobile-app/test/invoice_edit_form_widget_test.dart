import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_scanner/features/dashboard/widgets/invoice_edit_form_widget.dart';

void main() {
  group('InvoiceEditFormWidget - SCRUM-118b & SCRUM-118c & SCRUM-122', () {
    testWidgets('Renders form with all required fields and buttons', (
      WidgetTester tester,
    ) async {
      final ocrResult = {
        'vendor_name': 'Test Vendor',
        'buyer_name': 'Test Buyer',
        'matricule_fiscal': '1234567890',
        'invoice_date': '2024-01-15',
        'total_amount': '100.00',
        'tva_amount': '20.00',
        'currency': 'USD',
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InvoiceEditFormWidget(
              ocrResult: ocrResult,
              invoiceId: 'invoice-123',
              onSaveSuccess: () {},
              onCancel: () {},
            ),
          ),
        ),
      );

      // Should have 5 TextFormFields and 1 SegmentedDateFormField
      expect(find.byType(TextFormField), findsNWidgets(5));
      expect(find.byType(SegmentedDateFormField), findsOneWidget);

      // Should have Save and Cancel buttons.
      // ElevatedButton.icon() returns a private subclass on some Flutter
      // versions, so match "is an ElevatedButton" instead of the exact type.
      expect(
        find.byWidgetPredicate((w) => w is ElevatedButton),
        findsOneWidget,
      );
      expect(find.byType(OutlinedButton), findsOneWidget);

      // Should have action button labels
      expect(find.text('Save and verify'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('Displays labels for each form field', (
      WidgetTester tester,
    ) async {
      final ocrResult = {
        'vendor_name': 'Test Vendor',
        'buyer_name': 'Test Buyer',
        'matricule_fiscal': '1234567890',
        'invoice_date': '2024-01-15',
        'total_amount': '100.00',
        'tva_amount': '20.00',
        'currency': 'USD',
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InvoiceEditFormWidget(
              ocrResult: ocrResult,
              invoiceId: 'invoice-123',
              onSaveSuccess: () {},
              onCancel: () {},
            ),
          ),
        ),
      );

      // Check for field labels
      expect(find.text('Vendor Name'), findsOneWidget);
      expect(find.text('Buyer Name'), findsOneWidget);
      expect(find.text('Matricule Fiscal (Optional)'), findsOneWidget);
      expect(find.text('Invoice Date'), findsOneWidget);
      expect(find.text('Total Amount'), findsOneWidget);
      expect(find.text('TVA Amount'), findsOneWidget);
    });

    testWidgets('Has appropriate hint text for form guidance', (
      WidgetTester tester,
    ) async {
      final ocrResult = {
        'vendor_name': 'Test Vendor',
        'buyer_name': 'Test Buyer',
        'matricule_fiscal': '1234567890',
        'invoice_date': '2024-01-15',
        'total_amount': '100.00',
        'tva_amount': '20.00',
        'currency': 'USD',
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InvoiceEditFormWidget(
              ocrResult: ocrResult,
              invoiceId: 'invoice-123',
              onSaveSuccess: () {},
              onCancel: () {},
            ),
          ),
        ),
      );

      // Check for hint text showing format examples
      expect(find.text('e.g., 1234567890'), findsOneWidget);
      expect(find.text('YYYY'), findsOneWidget);
      expect(find.text('MM'), findsOneWidget);
      expect(find.text('DD'), findsOneWidget);
    });

    testWidgets('Cancel button calls onCancel callback when pressed', (
      WidgetTester tester,
    ) async {
      bool cancelPressed = false;

      final ocrResult = {
        'vendor_name': 'Test Vendor',
        'invoice_date': '2024-01-15',
        'total_amount': '100.00',
        'currency': 'USD',
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InvoiceEditFormWidget(
              ocrResult: ocrResult,
              invoiceId: 'invoice-123',
              onSaveSuccess: () {},
              onCancel: () => cancelPressed = true,
            ),
          ),
        ),
      );

      // Find and tap cancel button
      final cancelButton = find.byType(OutlinedButton);
      await tester.tap(cancelButton);
      await tester.pumpAndSettle();

      expect(cancelPressed, isTrue);
    });

    testWidgets('Form renders without errors for different OCR data', (
      WidgetTester tester,
    ) async {
      final testCases = [
        {
          'vendor_name': 'Acme Corporation',
          'buyer_name': 'Buyer One',
          'matricule_fiscal': '1111111111',
          'invoice_date': '2023-12-01',
          'total_amount': '500.00',
          'tva_amount': '100.00',
          'currency': 'EUR',
        },
        {
          'vendor_name': 'Local Supplier Ltd',
          'buyer_name': 'Buyer Two',
          'matricule_fiscal': '2222222222',
          'invoice_date': '2024-02-28',
          'total_amount': '2500.99',
          'tva_amount': '500.00',
          'currency': 'GBP',
        },
      ];

      for (final ocrResult in testCases) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: InvoiceEditFormWidget(
                ocrResult: ocrResult,
                invoiceId: 'invoice-test-${ocrResult['vendor_name']}',
                onSaveSuccess: () {},
                onCancel: () {},
              ),
            ),
          ),
        );

        // All forms should render successfully
        expect(find.byType(Form), findsOneWidget);
        expect(find.byType(TextFormField), findsNWidgets(5));
        expect(find.byType(SegmentedDateFormField), findsOneWidget);
        expect(
          find.byWidgetPredicate((w) => w is ElevatedButton),
          findsOneWidget,
        );
        expect(find.byType(OutlinedButton), findsOneWidget);
      }
    });

    testWidgets('Form fields are properly configured for user input', (
      WidgetTester tester,
    ) async {
      final ocrResult = {
        'vendor_name': 'Test Vendor',
        'buyer_name': 'Test Buyer',
        'matricule_fiscal': '1234567890',
        'invoice_date': '2024-01-15',
        'total_amount': '100.00',
        'tva_amount': '20.00',
        'currency': 'USD',
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InvoiceEditFormWidget(
              ocrResult: ocrResult,
              invoiceId: 'invoice-123',
              onSaveSuccess: () {},
              onCancel: () {},
            ),
          ),
        ),
      );

      // Should render Form widget for validation
      expect(find.byType(Form), findsOneWidget);

      // All fields should be rendered
      expect(find.byType(TextFormField), findsNWidgets(5));
      expect(find.byType(SegmentedDateFormField), findsOneWidget);

      // Should have Icons for different fields
      expect(find.byIcon(Icons.business), findsOneWidget); // vendor
      expect(find.byIcon(Icons.person), findsOneWidget); // buyer
      expect(find.byIcon(Icons.badge), findsOneWidget); // matricule_fiscal
      expect(find.byIcon(Icons.calendar_today), findsOneWidget); // date
      expect(find.byIcon(Icons.attach_money), findsOneWidget); // amount
      expect(find.byIcon(Icons.percent), findsOneWidget); // tva
    });

    testWidgets('Handles missing OCR fields gracefully', (
      WidgetTester tester,
    ) async {
      final ocrResult = {
        'vendor_name': 'Unknown Vendor',
        // Missing optional fields: buyer_name, matricule_fiscal, tva_amount
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InvoiceEditFormWidget(
              ocrResult: ocrResult,
              invoiceId: 'invoice-456',
              onSaveSuccess: () {},
              onCancel: () {},
            ),
          ),
        ),
      );

      // Should not crash and should render form
      expect(find.byType(TextFormField), findsWidgets);
      expect(find.byType(InvoiceEditFormWidget), findsOneWidget);
      expect(find.byType(Form), findsOneWidget);
    });
  });
}
