import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../widgets/filter_modal.dart';
import '../widgets/upload_options_sheet.dart';
import 'package:invoice_scanner/controllers/invoice_list_controller.dart';
import 'package:invoice_scanner/models/invoice_models.dart';
import 'package:invoice_scanner/features/dashboard/screens/invoice_details_screen.dart';
import 'package:invoice_scanner/controllers/auth_controller.dart';
import 'package:invoice_scanner/models/auth_models.dart';
import 'package:invoice_scanner/controllers/invoice_detail_provider.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  int _currentBottomNavIndex = 0;
  String? _selectedFilter; // Null means "Show All"

  @override
  Widget build(BuildContext context) {
    // Get the authenticated user's data
    final authState = ref.watch(authControllerProvider);

    // Listen for logout: when auth state changes to null, navigate to login
    ref.listen<AsyncValue<UserResponse?>>(authControllerProvider, (
      previous,
      next,
    ) {
      next.when(
        data: (user) {
          if (user == null) {
            // User was logged out, navigate to login screen
            Navigator.of(
              context,
            ).pushNamedAndRemoveUntil('/login', (route) => false);
          }
        },
        error: (error, stackTrace) {
          // On error, navigate to login screen
          Navigator.of(
            context,
          ).pushNamedAndRemoveUntil('/login', (route) => false);
        },
        loading: () {
          // Still loading, do nothing
        },
      );
    });

    // Get user's first name for the greeting
    final firstName = authState.maybeWhen(
      data: (user) => user?.firstName ?? 'User',
      orElse: () => 'User',
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          "Hi, $firstName 👋",
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.notifications_none,
              color: AppColors.textPrimary,
            ),
            onPressed: () {},
          ),
        ],
      ),

      body: _currentBottomNavIndex == 0
          ? _buildExpensesView()
          : _buildProfileView(),

      // --- NEW: Bottom Left Circular FAB ---
      floatingActionButtonLocation:
          FloatingActionButtonLocation.endFloat, // Bottom Left
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          UploadOptionsSheet.show(context);
          // Refresh the invoice list automatically after the upload sheet closes
          ref.read(invoiceListControllerProvider.notifier).refresh();
        },
        backgroundColor: AppColors.accent,
        shape: const CircleBorder(), // Ensures it is a perfect circle
        child: const Icon(Icons.add, color: Colors.white, size: 30),
      ),

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentBottomNavIndex,
        onTap: (index) => setState(() => _currentBottomNavIndex = index),
        selectedItemColor: AppColors.primary,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long),
            label: "Expenses",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: "Profile",
          ),
        ],
      ),
    );
  }

  Widget _buildExpensesView() {
    // Watch the real data from Riverpod
    final invoicesState = ref.watch(invoiceListControllerProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // --- FILTER BUTTON AREA ---
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Row(
            children: [
              // 1. The Filter Button (Always visible)
              if (_selectedFilter == null)
                OutlinedButton.icon(
                  onPressed: _showFilterModal,
                  icon: const Icon(Icons.filter_list, size: 18),
                  label: const Text("Filter"),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: BorderSide(color: Colors.grey.shade300),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),

              // 2. The Active Filter Chip (Visible only when filtering)
              if (_selectedFilter != null)
                Chip(
                  label: Text(_selectedFilter!),
                  deleteIcon: const Icon(Icons.close, size: 18),
                  onDeleted: () {
                    setState(() {
                      _selectedFilter = null; // Clear filter
                    });
                  },
                  backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                  labelStyle: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),

              // Add a "Edit Filter" button next to the chip if you want
              if (_selectedFilter != null)
                IconButton(
                  icon: const Icon(Icons.tune, color: Colors.grey),
                  onPressed: _showFilterModal,
                ),
            ],
          ),
        ),

        // --- INVOICE LIST ---
        Expanded(
          child: invoicesState.when(
            data: (invoices) {
              // Local filtering based on backend status
              final displayList = _selectedFilter == null
                  ? invoices
                  : invoices
                        .where(
                          (inv) =>
                              inv.status.toLowerCase() ==
                              _selectedFilter!.toLowerCase(),
                        )
                        .toList();

              if (displayList.isEmpty) {
                return Center(
                  child: Text("No ${_selectedFilter ?? ''} invoices found"),
                );
              }

              return RefreshIndicator(
                onRefresh: () =>
                    ref.read(invoiceListControllerProvider.notifier).refresh(),
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    80,
                  ), // Extra bottom padding for FAB
                  itemCount: displayList.length,
                  itemBuilder: (context, index) {
                    return _buildInvoiceTile(displayList[index]);
                  },
                ),
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) => Center(child: Text('Error: $error')),
          ),
        ),
      ],
    );
  }

  void _showFilterModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // Allows sheet to be taller
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => FilterModal(
        currentFilter: _selectedFilter,
        onApply: (newFilter) {
          setState(() {
            _selectedFilter = newFilter;
          });
        },
      ),
    );
  }

  Widget _buildProfileView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.account_circle,
              size: 100,
              color: AppColors.primary,
            ),
            const SizedBox(height: 24),
            const Text(
              "My Profile",
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 48),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Log Out'),
                      content: const Text('Are you sure you want to log out?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.error,
                          ),
                          child: const Text('Log Out'),
                        ),
                      ],
                    ),
                  );
                  if (confirm == true) {
                    ref.read(authControllerProvider.notifier).logout();
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                icon: const Icon(Icons.logout, color: Colors.white),
                label: const Text(
                  "Log Out",
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInvoiceTile(InvoiceResponse invoice) {
    Color statusColor;
    Widget statusIcon;

    switch (invoice.status.toLowerCase()) {
      case "completed":
        statusColor = AppColors.success;
        statusIcon = const Icon(Icons.check_circle, color: AppColors.success);
        break;
      case "verified":
        statusColor = AppColors.success;
        statusIcon = const Icon(Icons.verified, color: AppColors.success);
        break;
      case "failed":
        statusColor = AppColors.error;
        statusIcon = const Icon(Icons.error_outline, color: AppColors.error);
        break;
      case "pending":
        statusColor = Colors.orange;
        statusIcon = const Icon(Icons.hourglass_empty, color: Colors.orange);
        break;
      case "processing":
        statusColor = Colors.blue;
        statusIcon = const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: Colors.blue,
          ),
        );
        break;
      default:
        statusColor = Colors.grey;
        statusIcon = const Icon(Icons.receipt, color: Colors.grey);
    }

    // Parse amount from OCR if available
    final amountStr = invoice.ocrResult?['total_amount'] != null
        ? '${invoice.ocrResult!['total_amount']} TND'
        : '-';

    // Simple Date Formatting (YYYY-MM-DD)
    final date = invoice.uploadedAt;
    final dateStr =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      color: Colors.white,
      child: ListTile(
        onTap: () {
          // Force Riverpod to discard any cached "processing" state for this invoice
          ref.invalidate(invoiceDetailProvider(invoice.invoiceId));

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => InvoiceDetailsScreen(invoice: invoice),
            ),
          );
        },
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(10),
          ),
          child: statusIcon,
        ),
        title: Text(
          invoice.originalFilename,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          dateStr,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              amountStr,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                invoice.status.toUpperCase(),
                style: TextStyle(
                  fontSize: 10,
                  color: statusColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
