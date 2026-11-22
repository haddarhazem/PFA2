// Renders the redesigned screens with sample data and writes full-size PNGs
// to ../.impeccable/review/ for the design review.
//
//   flutter test test_screenshots/capture_test.dart --update-goldens
//
// Kept out of test/ so CI never runs it. Nothing here touches the network:
// every provider that would call the backend is overridden.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_scanner/controllers/auth_controller.dart';
import 'package:invoice_scanner/controllers/invoice_detail_provider.dart';
import 'package:invoice_scanner/controllers/invoice_list_controller.dart';
import 'package:invoice_scanner/controllers/profile_controller.dart';
import 'package:invoice_scanner/core/theme/app_theme.dart';
import 'package:invoice_scanner/features/auth/screens/login_screen.dart';
import 'package:invoice_scanner/features/auth/screens/signup_screen.dart';
import 'package:invoice_scanner/features/dashboard/screens/dashboard_screen.dart';
import 'package:invoice_scanner/features/dashboard/screens/invoice_details_screen.dart';
import 'package:invoice_scanner/features/dashboard/widgets/upload_options_sheet.dart';
import 'package:invoice_scanner/models/auth_models.dart';
import 'package:invoice_scanner/models/invoice_models.dart';

const _out = '../../.impeccable/review';

final _user = UserResponse(
  id: 'u1',
  email: 'owner@atelier-sfax.example',
  firstName: 'Sami',
  lastName: 'Ben Ali',
  role: 'user',
);

final _now = DateTime.now();
DateTime _daysAgo(int d) => _now.subtract(Duration(days: d, hours: 2));

Map<String, dynamic> _ocr(String vendor, num total, num tva) => {
  'vendor_name': vendor,
  'buyer_name': 'Atelier Ben Ali SARL',
  'matricule_fiscal': '1234567/A/M/000',
  'invoice_date': _daysAgo(3).toIso8601String().substring(0, 10),
  'total_amount': total,
  'tva_amount': tva,
  'currency': 'TND',
  'line_items': [
    {
      'description': 'Ramette papier A4 80 g',
      'quantity': 10,
      'unit_price': 14.5,
      'total_price': 145.0,
    },
    {
      'description': 'Toner laser noir',
      'quantity': 2,
      'unit_price': 189.9,
      'total_price': 379.8,
    },
    {
      'description': 'Classeurs à levier',
      'quantity': 12,
      'unit_price': 6.25,
      'total_price': 75.0,
    },
  ],
};

InvoiceResponse _inv(
  String id,
  String status,
  int daysAgo, {
  String file = 'facture.jpg',
  Map<String, dynamic>? ocr,
}) => InvoiceResponse(
  invoiceId: id,
  originalFilename: file,
  fileSizeBytes: 240000,
  mimeType: file.endsWith('.pdf') ? 'application/pdf' : 'image/jpeg',
  status: status,
  ocrResult: ocr,
  uploadedAt: _daysAgo(daysAgo),
);

final _invoices = [
  _inv('i1', 'processing', 0, file: 'scan_0412.jpg'),
  _inv('i2', 'completed', 1, ocr: _ocr('Librairie El Manar', 712.614, 113.778)),
  _inv(
    'i3',
    'verified',
    3,
    file: 'steg_octobre.pdf',
    ocr: _ocr('STEG', 1984.933, 316.924),
  ),
  _inv('i4', 'failed', 4, file: 'IMG_2291.jpg'),
  _inv('i5', 'verified', 6, ocr: _ocr('Monoprix Lafayette', 86.4, 13.795)),
  _inv(
    'i6',
    'completed',
    9,
    file: 'ooredoo.pdf',
    ocr: _ocr('Ooredoo Tunisie', 129.0, 20.597),
  ),
];

class _FakeAuth extends AuthController {
  @override
  Future<UserResponse?> build() async => _user;
}

class _SignedOut extends AuthController {
  @override
  Future<UserResponse?> build() async => null;
}

class _FakeList extends InvoiceListController {
  @override
  Future<List<InvoiceResponse>> build() async => _invoices;

  @override
  Future<void> refresh() async {}
}

final _overrides = [
  authControllerProvider.overrideWith(_FakeAuth.new),
  invoiceListControllerProvider.overrideWith(_FakeList.new),
  invoiceDetailProvider.overrideWith(
    (ref, id) async => _invoices.firstWhere((i) => i.invoiceId == id),
  ),
  profileStatsProvider.overrideWith(
    (ref) async => {
      'total_invoices': 6,
      'total_expenses': 3029.947,
      'status_breakdown': {
        'completed': 2,
        'processing': 1,
        'verified': 2,
        'failed': 1,
      },
    },
  ),
];

Future<void> _loadFonts() async {
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  final dir = Directory('${sdk.path}/artifacts/material_fonts');
  Future<ByteData> bytes(String name) async =>
      ByteData.sublistView(await File('${dir.path}/$name').readAsBytes());
  final roboto = FontLoader('Roboto');
  for (final f in [
    'roboto-regular.ttf',
    'roboto-medium.ttf',
    'roboto-bold.ttf',
    'roboto-light.ttf',
  ]) {
    roboto.addFont(bytes(f));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(bytes('materialicons-regular.otf'));
  await icons.load();
}

/// A 412×915 dp phone (Pixel 7 class) at 2.625×, with a 24 dp status bar and
/// a 16 dp gesture bar.
void _phone(WidgetTester tester) {
  const dpr = 2.625;
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = const Size(412 * dpr, 915 * dpr);
  tester.view.padding = const FakeViewPadding(top: 24 * dpr, bottom: 16 * dpr);
  tester.view.viewPadding = const FakeViewPadding(
    top: 24 * dpr,
    bottom: 16 * dpr,
  );
  addTearDown(tester.view.reset);
}

Widget _app(Widget home, Brightness b, {bool signedIn = true}) => ProviderScope(
  overrides: signedIn
      ? _overrides
      : [authControllerProvider.overrideWith(_SignedOut.new)],
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    themeMode: b == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
    home: home,
    routes: {'/signup': (_) => const SignupScreen()},
  ),
);

/// Settles a screen that contains endless motion (the working stud pulse).
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  await _settle(tester);
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('$_out/$name.png'),
  );
}

void main() {
  setUpAll(_loadFonts);

  for (final b in Brightness.values) {
    final mode = b == Brightness.dark ? 'dark' : 'light';

    testWidgets('dashboard $mode', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const DashboardScreen(), b));
      await _shot(tester, 'dashboard-$mode-populated');

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Profile'),
        ),
      );
      await _shot(tester, 'profile-$mode');

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Invoices'),
        ),
      );
      await _settle(tester);
      UploadOptionsSheet.show(tester.element(find.byType(DashboardScreen)));
      await _shot(tester, 'upload-sheet-$mode');
    });

    for (final id in ['i3', 'i2']) {
      final stage = id == 'i3' ? 'verified' : 'to-review';
      testWidgets('details $stage $mode', (tester) async {
        _phone(tester);
        final invoice = _invoices.firstWhere((i) => i.invoiceId == id);
        await tester.pumpWidget(
          _app(InvoiceDetailsScreen(invoice: invoice), b),
        );
        await _shot(tester, 'invoice-details-$stage-$mode');
      });
    }

    testWidgets('sign in and sign up $mode', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const LoginScreen(), b, signedIn: false));
      await _shot(tester, 'signin-$mode');
      await tester.pumpWidget(_app(const SignupScreen(), b, signedIn: false));
      await _shot(tester, 'signup-$mode');
    });
  }
}
