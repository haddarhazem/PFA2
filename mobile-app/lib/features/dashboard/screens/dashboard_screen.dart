import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../widgets/filter_modal.dart';
import '../widgets/upload_options_sheet.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _currentBottomNavIndex = 0;
  String? _selectedFilter; // Null means "Show All"

  // 1. Master List of ALL Invoices (Mock Data)
  final List<Map<String, String>> _allInvoices = [
    {
      "title": "Uber Ride",
      "amount": "-\$24.00",
      "date": "Today, 10:30 AM",
      "status": "Submitted",
    },
    {
      "title": "Amazon AWS",
      "amount": "-\$120.50",
      "date": "Yesterday",
      "status": "Approved",
    },
    {
      "title": "Client Lunch",
      "amount": "-\$45.00",
      "date": "Feb 14",
      "status": "Rejected",
    },
    {
      "title": "Office Supplies",
      "amount": "-\$12.99",
      "date": "Feb 10",
      "status": "Submitted",
    },
    {
      "title": "Apple Store",
      "amount": "-\$999.00",
      "date": "Jan 20",
      "status": "Approved",
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          "Hi, Hazem 👋",
          style: TextStyle(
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
        onPressed: () => UploadOptionsSheet.show(context),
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
    // Logic to filter the list
    final displayList = _selectedFilter == null
        ? _allInvoices
        : _allInvoices
              .where((inv) => inv['status'] == _selectedFilter)
              .toList();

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
          child: displayList.isEmpty
              ? Center(child: Text("No $_selectedFilter invoices found"))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    80,
                  ), // Extra bottom padding for FAB
                  itemCount: displayList.length,
                  itemBuilder: (context, index) {
                    final invoice = displayList[index];
                    return _buildInvoiceTile(invoice);
                  },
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
    return const Center(child: Text("Profile Page"));
  }

  Widget _buildInvoiceTile(Map<String, String> invoice) {
    Color statusColor;
    switch (invoice['status']) {
      case "Approved":
        statusColor = AppColors.success;
        break;
      case "Rejected":
        statusColor = AppColors.error;
        break;
      case "Submitted":
        statusColor = AppColors.warning;
        break;
      default:
        statusColor = Colors.grey;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      color: Colors.white,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.receipt, color: AppColors.primary),
        ),
        title: Text(
          invoice['title']!,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(invoice['date']!),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              invoice['amount']!,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                invoice['status']!,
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
