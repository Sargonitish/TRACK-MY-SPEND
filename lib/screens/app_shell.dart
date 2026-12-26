import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:spendtrack/models/expense.dart';
import 'package:spendtrack/models/upi_qr_data.dart';
import 'package:spendtrack/providers/spend_store.dart';
import 'package:spendtrack/screens/history_screen.dart';
import 'package:spendtrack/screens/home_screen.dart';
import 'package:spendtrack/screens/profile_screen.dart';
import 'package:spendtrack/screens/reports_screen.dart';
import 'package:spendtrack/screens/scan_pay_screen.dart';
import 'package:spendtrack/services/currency_formatter.dart';
import 'package:spendtrack/services/upi_qr_parser.dart';
import 'package:spendtrack/widgets/payment_confirm_sheet.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  bool _checkingPendingPrompt = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybePromptUnconfirmedPayment();
      if (mounted) {
        context.read<SpendStore>().checkForUpdates();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _maybePromptUnconfirmedPayment();
    }
  }

  /// Recovers an interrupted UPI payment if the app was closed while the user
  /// was inside their UPI app.
  Future<void> _maybePromptUnconfirmedPayment() async {
    if (!mounted || _checkingPendingPrompt) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;

    final store = context.read<SpendStore>();
    final pendingId = store.activePendingExpenseId;
    if (pendingId == null) return;

    _checkingPendingPrompt = true;
    try {
      final expense = await store.getExpenseById(pendingId);
      if (!mounted) return;
      if (expense == null || expense.status != PaymentStatus.pending) {
        await store.clearActivePendingPrompt();
        return;
      }

      UpiQrData? savedQr;
      final savedUri = store.activePendingQrUri;
      if (savedUri != null) {
        try {
          savedQr = UpiQrParser.parse(savedUri);
        } on UpiQrParseException {
          savedQr = null;
        }
      }

      final choice = await PaymentConfirmSheet.show(
        context,
        expense: expense,
        canRetryDirectIntent: savedQr != null,
      );
      if (!mounted || choice == null) return;

      switch (choice) {
        case PaymentConfirmChoice.yes:
          await store.updateExpenseStatus(expense.id, PaymentStatus.success);
          await store.clearActivePendingPrompt();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Confirmed ${CurrencyFormatter.formatPaise(expense.amountPaise)} UPI payment',
                ),
              ),
            );
          }
        case PaymentConfirmChoice.pending:
          await store.clearActivePendingPrompt();
        case PaymentConfirmChoice.markFailed:
          await store.updateExpenseStatus(expense.id, PaymentStatus.failed);
          await store.clearActivePendingPrompt();
        case PaymentConfirmChoice.retry:
        case PaymentConfirmChoice.scanInUpiApp:
          if (savedQr != null) {
            await Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => ScanPayScreen(
                  initialAmountPaise: expense.amountPaise,
                  initialCategoryId: expense.categoryId,
                  initialNote: expense.note,
                  initialQrData: savedQr,
                  existingPendingExpenseId: expense.id,
                  startInManualFallback:
                      choice == PaymentConfirmChoice.scanInUpiApp,
                ),
              ),
            );
          } else {
            await store.clearActivePendingPrompt();
          }
        case PaymentConfirmChoice.copyUpiId:
          if (expense.upiId != null) {
            await Clipboard.setData(ClipboardData(text: expense.upiId!));
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Copied ${expense.upiId}')),
              );
            }
          }
          await store.clearActivePendingPrompt();
      }
    } finally {
      _checkingPendingPrompt = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      const HomeScreen(),
      const ReportsScreen(),
      const HistoryScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline),
            selectedIcon: Icon(Icons.pie_chart),
            label: 'Reports',
          ),
          NavigationDestination(
            icon: Icon(Icons.history),
            selectedIcon: Icon(Icons.history),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
