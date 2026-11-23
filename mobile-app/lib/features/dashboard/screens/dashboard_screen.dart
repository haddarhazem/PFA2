import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/formatters.dart';
import '../../../core/widgets/invoice_status.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/stud_row.dart';
import '../widgets/upload_options_sheet.dart';
import 'package:invoice_scanner/controllers/invoice_list_controller.dart';
import 'package:invoice_scanner/models/invoice_models.dart';
import 'package:invoice_scanner/features/dashboard/screens/invoice_details_screen.dart';
import 'package:invoice_scanner/features/dashboard/screens/profile_screen.dart';
import 'package:invoice_scanner/controllers/auth_controller.dart';
import 'package:invoice_scanner/models/auth_models.dart';
import 'package:invoice_scanner/controllers/invoice_detail_provider.dart';

/// Filters shown as chips in the header; each also reads as a count.
enum _Filter {
  all('All'),
  toReview('To review'),
  reading('Reading'),
  verified('Verified'),
  failed("Couldn't read");

  const _Filter(this.label);
  final String label;

  bool matches(InvoiceStage stage) {
    switch (this) {
      case _Filter.all:
        return true;
      case _Filter.toReview:
        return stage == InvoiceStage.toReview;
      case _Filter.reading:
        return stage.isWorking;
      case _Filter.verified:
        return stage == InvoiceStage.verified;
      case _Filter.failed:
        return stage.isFailure;
    }
  }
}

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  int _currentBottomNavIndex = 0;
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    // Listen for logout: when auth state changes to null, navigate to login
    ref.listen<AsyncValue<UserResponse?>>(authControllerProvider, (
      previous,
      next,
    ) {
      next.when(
        data: (user) {
          if (user == null) {
            Navigator.of(
              context,
            ).pushNamedAndRemoveUntil('/login', (route) => false);
          }
        },
        error: (error, stackTrace) {
          Navigator.of(
            context,
          ).pushNamedAndRemoveUntil('/login', (route) => false);
        },
        loading: () {},
      );
    });

    final firstName = authState.maybeWhen(
      data: (user) => user?.firstName ?? '',
      orElse: () => '',
    );

    final onInvoices = _currentBottomNavIndex == 0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Both tabs start under a cobalt band: light status bar icons.
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: onInvoices
            ? _buildInvoicesView(firstName)
            : const ProfileScreen(),
        floatingActionButton: onInvoices
            ? Pressable(
                child: FloatingActionButton.extended(
                  onPressed: () {
                    UploadOptionsSheet.show(context);
                    // Refresh the list after the upload sheet closes
                    ref.read(invoiceListControllerProvider.notifier).refresh();
                  },
                  icon: const Icon(Icons.document_scanner_outlined),
                  label: const Text('Add invoice'),
                ),
              )
            : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentBottomNavIndex,
          onDestinationSelected: (index) =>
              setState(() => _currentBottomNavIndex = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'Invoices',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }

  // ============================================
  // INVOICES TAB
  // ============================================

  Widget _buildInvoicesView(String firstName) {
    final p = AppPalette.of(context);
    final invoicesState = ref.watch(invoiceListControllerProvider);
    final invoices = invoicesState.value ?? const <InvoiceResponse>[];

    final Widget body;
    if (!invoicesState.hasValue && invoicesState.isLoading) {
      body = SliverList.builder(
        itemCount: 6,
        itemBuilder: (_, _) => const _SkeletonRow(),
      );
    } else if (!invoicesState.hasValue && invoicesState.hasError) {
      body = SliverFillRemaining(
        hasScrollBody: false,
        child: _MessageState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load your invoices",
          message: 'Check your connection, then try again.',
          action: FilledButton.tonal(
            onPressed: () =>
                ref.read(invoiceListControllerProvider.notifier).refresh(),
            child: const Text('Try again'),
          ),
        ),
      );
    } else {
      final visible = invoices
          .where((inv) => _filter.matches(InvoiceStage.fromApi(inv.status)))
          .toList();
      body = visible.isEmpty
          ? SliverFillRemaining(hasScrollBody: false, child: _buildEmptyState())
          : SliverList.separated(
              itemCount: visible.length,
              itemBuilder: (_, i) => _InvoiceRow(
                invoice: visible[i],
                onTap: () => _openInvoice(visible[i]),
              ),
              separatorBuilder: (_, _) =>
                  Divider(indent: 80, color: p.hairline),
            );
    }

    return RefreshIndicator(
      color: p.cobaltText,
      onRefresh: () =>
          ref.read(invoiceListControllerProvider.notifier).refresh(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: _Header(
              firstName: firstName,
              invoices: invoices,
              loading: !invoicesState.hasValue,
              filter: _filter,
              onFilter: (f) => setState(() => _filter = f),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 8)),
          body,
          // Room for the FAB over the last row
          const SliverToBoxAdapter(child: SizedBox(height: 96)),
        ],
      ),
    );
  }

  void _openInvoice(InvoiceResponse invoice) {
    // Discard any cached "processing" state for this invoice
    ref.invalidate(invoiceDetailProvider(invoice.invoiceId));
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => InvoiceDetailsScreen(invoice: invoice),
      ),
    );
  }

  /// Shown when the list (or the filtered list) has no invoices.
  Widget _buildEmptyState() {
    final filtered = _filter != _Filter.all;
    return _MessageState(
      icon: filtered
          ? Icons.filter_alt_off_outlined
          : Icons.receipt_long_outlined,
      title: filtered
          ? 'Nothing in ${_filter.label.toLowerCase()}'
          : 'No invoices yet',
      message: filtered
          ? 'Pick another filter to see the rest of your invoices.'
          : 'Tap Add invoice to scan or upload your first one.',
      action: filtered
          ? TextButton(
              onPressed: () => setState(() => _filter = _Filter.all),
              child: const Text('Show all invoices'),
            )
          : null,
    );
  }
}

// ============================================
// HEADER: the cobalt band
// ============================================

class _Header extends StatelessWidget {
  const _Header({
    required this.firstName,
    required this.invoices,
    required this.loading,
    required this.filter,
    required this.onFilter,
  });

  final String firstName;
  final List<InvoiceResponse> invoices;
  final bool loading;
  final _Filter filter;
  final ValueChanged<_Filter> onFilter;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme;
    final now = DateTime.now();

    // This month's spend: invoices uploaded this month that have an amount.
    // The count below uses the same set, so the line always matches the sum.
    final thisMonth = invoices.where((inv) {
      final d = inv.uploadedAt.toLocal();
      return d.year == now.year &&
          d.month == now.month &&
          !InvoiceStage.fromApi(inv.status).isFailure &&
          parseAmount(inv.ocrResult?['total_amount']) != null;
    }).toList();
    final total = thisMonth.fold<double>(
      0,
      (sum, inv) => sum + (parseAmount(inv.ocrResult?['total_amount']) ?? 0),
    );

    final counts = {
      for (final f in _Filter.values)
        f: invoices
            .where((inv) => f.matches(InvoiceStage.fromApi(inv.status)))
            .length,
    };

    final countLine = loading
        ? monthName(now)
        : thisMonth.isEmpty
        ? 'Nothing read yet from ${monthName(now)} uploads'
        : '${monthName(now)} uploads · ${thisMonth.length} read';

    return Container(
      color: p.cobalt,
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 16,
        20,
        20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Invoice Scanner',
            style: t.titleMedium?.copyWith(color: p.onCobalt),
          ),
          const SizedBox(height: 24),
          if (firstName.isNotEmpty)
            Text(
              'Hello, $firstName',
              style: t.bodyLarge?.copyWith(color: p.onCobaltMuted),
            ),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: formatAmount(total),
                  style: t.displaySmall?.copyWith(
                    color: p.onCobalt,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                TextSpan(
                  text: '  TND',
                  style: t.titleMedium?.copyWith(color: p.onCobaltMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            countLine,
            style: t.bodyMedium?.copyWith(color: p.onCobaltMuted),
          ),
          const SizedBox(height: 20),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                for (final f in _Filter.values)
                  if (f == _Filter.all ||
                      f == _Filter.toReview ||
                      counts[f]! > 0 ||
                      f == filter)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _HeaderChip(
                        label: f.label,
                        count: counts[f]!,
                        selected: filter == f,
                        onTap: () => onFilter(f),
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A filter chip drawn for the cobalt band: outlined in light cobalt, filled
/// white when selected.
class _HeaderChip extends StatelessWidget {
  const _HeaderChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme;
    final fg = selected ? AppPalette.light.cobalt : p.onCobalt;

    return Semantics(
      selected: selected,
      button: true,
      label: '$label, $count',
      child: ExcludeSemantics(
        child: Material(
          color: selected ? p.onCobalt : Colors.transparent,
          shape: StadiumBorder(
            side: BorderSide(
              color: selected
                  ? p.onCobalt
                  : p.onCobaltMuted.withValues(alpha: 0.55),
            ),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: t.labelLarge?.copyWith(color: fg)),
                    const SizedBox(width: 6),
                    Text(
                      '$count',
                      style: t.labelLarge?.copyWith(
                        color: fg.withValues(alpha: 0.75),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================
// ROWS AND STATES
// ============================================

class _InvoiceRow extends StatelessWidget {
  const _InvoiceRow({required this.invoice, required this.onTap});

  final InvoiceResponse invoice;
  final VoidCallback onTap;

  String get _title {
    final vendor = invoice.ocrResult?['vendor_name']?.toString().trim();
    const unknown = {'', 'unknown', 'unknown vendor', 'null'};
    if (vendor != null && !unknown.contains(vendor.toLowerCase())) {
      return vendor;
    }
    return invoice.originalFilename;
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme;
    final stage = InvoiceStage.fromApi(invoice.status);
    final isPdf = invoice.originalFilename.toLowerCase().endsWith('.pdf');
    final amount = invoice.ocrResult?['total_amount'];

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: p.surfaceSunk,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
                size: 22,
                color: p.inkMuted,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: formatShortDate(invoice.uploadedAt.toLocal()),
                        ),
                        const TextSpan(text: '  ·  '),
                        TextSpan(
                          text: stage.label,
                          style: TextStyle(
                            color: stage.color(p),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    style: t.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  amount == null ? '–' : formatAmount(amount),
                  style: t.titleMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 10),
                StudRow(stage: stage),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: p.surfaceSunk,
        borderRadius: BorderRadius.circular(4),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: p.surfaceSunk,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [bar(140, 14), const SizedBox(height: 8), bar(90, 10)],
            ),
          ),
          bar(64, 14),
        ],
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(40, 32, 40, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: p.studEmpty),
            const SizedBox(height: 16),
            Text(title, style: t.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: t.bodyMedium?.copyWith(color: p.inkMuted),
            ),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}
