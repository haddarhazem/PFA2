import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_scanner/features/dashboard/widgets/invoice_edit_form_widget.dart';

void main() {
  group('InvoiceEditFormWidget - SCRUM-118b & SCRUM-118c', () {
    testWidgets('Renders form with all required fields and buttons', (
      WidgetTester tester,
    ) async {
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
              onCancel: () {},
            ),
          ),
        ),
      );

      // Should have 4 TextFormFields (vendor, date, amount, currency)
      expect(find.byType(TextFormField), findsNWidgets(4));

      // Should have Save and Cancel buttons
      expect(find.byType(ElevatedButton), findsOneWidget);
      expect(find.byType(OutlinedButton), findsOneWidget);

      // Should have action button labels
      expect(find.text('Save Changes'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('Displays labels for each form field', (
      WidgetTester tester,
    ) async {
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
              onCancel: () {},
            ),
          ),
        ),
      );

      // Check for field labels
      expect(find.text('Vendor Name'), findsOneWidget);
      expect(find.text('Invoice Date'), findsOneWidget);
      expect(find.text('Total Amount'), findsOneWidget);
      expect(find.text('Currency'), findsOneWidget);
    });

    testWidgets('Has appropriate hint text for form guidance', (
      WidgetTester tester,
    ) async {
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
              onCancel: () {},
            ),
          ),
        ),
      );

      // Check for hint text showing format examples
      expect(find.text('e.g., Acme Corp'), findsOneWidget);
      expect(find.text('YYYY-MM-DD'), findsOneWidget);
      expect(find.text('e.g., 1234.56'), findsOneWidget);
      // Note: "USD" appears twice (in field and label), so we check for widgets
      expect(find.text('USD'), findsWidgets);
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
          'invoice_date': '2023-12-01',
          'total_amount': '500.00',
          'currency': 'EUR',
        },
        {
          'vendor_name': 'Local Supplier Ltd',
          'invoice_date': '2024-02-28',
          'total_amount': '2500.99',
          'currency': 'GBP',
        },
        {
          'vendor_name': 'Global Services Inc',
          'invoice_date': '2024-03-15',
          'total_amount': '10000.00',
          'currency': 'JPY',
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
        expect(find.byType(TextFormField), findsNWidgets(4));
        expect(find.byType(ElevatedButton), findsOneWidget);
        expect(find.byType(OutlinedButton), findsOneWidget);
      }
    });

    testWidgets('Form fields are properly configured for user input', (
      WidgetTester tester,
    ) async {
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
              onCancel: () {},
            ),
          ),
        ),
      );

      // Should render Form widget for validation
      expect(find.byType(Form), findsOneWidget);

      // All fields should be rendered
      expect(find.byType(TextFormField), findsNWidgets(4));

      // Should have Icons for different fields
      expect(find.byIcon(Icons.business), findsOneWidget); // vendor
      expect(find.byIcon(Icons.calendar_today), findsOneWidget); // date
      expect(find.byIcon(Icons.attach_money), findsOneWidget); // amount
      expect(find.byIcon(Icons.language), findsOneWidget); // currency
    });

    testWidgets('Handles missing OCR fields gracefully', (
      WidgetTester tester,
    ) async {
      final ocrResult = {
        'vendor_name': 'Unknown Vendor',
        // Missing invoice_date, total_amount, currency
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
