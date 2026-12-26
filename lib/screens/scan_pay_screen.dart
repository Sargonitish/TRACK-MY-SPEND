import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:spendtrack/models/expense.dart';
import 'package:spendtrack/models/upi_qr_data.dart';
import 'package:spendtrack/providers/spend_store.dart';
import 'package:spendtrack/services/currency_formatter.dart';
import 'package:spendtrack/services/upi_launcher_service.dart';
import 'package:spendtrack/services/upi_qr_parser.dart';
import 'package:spendtrack/theme/app_tokens.dart';
import 'package:spendtrack/widgets/empty_state.dart';
import 'package:spendtrack/widgets/payment_confirm_sheet.dart';

class ScanPayScreen extends StatefulWidget {
  const ScanPayScreen({
    super.key,
    this.initialAmountPaise,
    this.initialCategoryId,
    this.initialNote,
    this.initialQrData,
    this.existingPendingExpenseId,
    this.startInManualFallback = false,
  });

  final int? initialAmountPaise;
  final String? initialCategoryId;
  final String? initialNote;
  final UpiQrData? initialQrData;
  final String? existingPendingExpenseId;
  final bool startInManualFallback;

  @override
  State<ScanPayScreen> createState() => _ScanPayScreenState();
}

class _ScanPayScreenState extends State<ScanPayScreen>
    with WidgetsBindingObserver {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    facing: CameraFacing.back,
    formats: const <BarcodeFormat>[BarcodeFormat.qrCode],
  );
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  UpiQrData? _qrData;
  PermissionStatus _cameraStatus = PermissionStatus.denied;
  bool _checkingPermission = true;
  bool _torchEnabled = false;
  bool _handlingScan = false;

  late String _selectedCategoryId;
  bool _usedRememberedCategory = false;
  String? _amountError;
  List<InstalledUpiApp> _installedApps = <InstalledUpiApp>[];
  bool _loadingApps = false;
  bool _forceManualFallback = false;
  String? _fallbackNotice;

  String? _activeExpenseId;
  bool _awaitingUpiReturn = false;
  bool _isConfirmSheetOpen = false;
  String? _lastUsedPackageName;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final categories = context.read<SpendStore>().categories;
    if (widget.initialCategoryId != null &&
        categories.any((c) => c.id == widget.initialCategoryId)) {
      _selectedCategoryId = widget.initialCategoryId!;
    } else if (categories.isNotEmpty) {
      _selectedCategoryId = categories.first.id;
    } else {
      _selectedCategoryId = 'other';
    }

    _noteController.text = widget.initialNote ?? '';
    _activeExpenseId = widget.existingPendingExpenseId;
    _forceManualFallback = widget.startInManualFallback;

    if (widget.initialQrData != null) {
      _applyQrData(widget.initialQrData!);
    } else {
      if (widget.initialAmountPaise != null && widget.initialAmountPaise! > 0) {
        _amountController.text =
            CurrencyFormatter.paiseToInputString(widget.initialAmountPaise!);
      }
      _checkCameraPermission();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scannerController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _awaitingUpiReturn &&
        _activeExpenseId != null &&
        !_isConfirmSheetOpen) {
      _awaitingUpiReturn = false;
      _promptPaymentConfirmation();
    }
  }

  Future<void> _checkCameraPermission() async {
    setState(() => _checkingPermission = true);
    var status = await Permission.camera.status;
    if (status.isDenied) {
      status = await Permission.camera.request();
    }
    if (!mounted) return;
    setState(() {
      _cameraStatus = status;
      _checkingPermission = false;
    });
  }

  void _applyQrData(UpiQrData qr) {
    _qrData = qr;
    _usedRememberedCategory = false;
    if (widget.initialCategoryId == null) {
      final remembered =
          context.read<SpendStore>().rememberedCategoryIdForUpi(qr.upiId);
      if (remembered != null) {
        _selectedCategoryId = remembered;
        _usedRememberedCategory = true;
      }
    }
    if (qr.hasFixedAmount) {
      _amountController.text =
          CurrencyFormatter.paiseToInputString(qr.fixedAmountPaise!);
    } else if (_amountController.text.isEmpty &&
        widget.initialAmountPaise != null &&
        widget.initialAmountPaise! > 0) {
      _amountController.text =
          CurrencyFormatter.paiseToInputString(widget.initialAmountPaise!);
    }
    if (_noteController.text.isEmpty && qr.transactionNote != null) {
      _noteController.text = qr.transactionNote!;
    }
    _loadInstalledApps();
  }

  Future<void> _loadInstalledApps() async {
    setState(() => _loadingApps = true);
    final apps = await UpiLauncherService.getInstalledUpiApps();
    if (!mounted) return;
    setState(() {
      _installedApps = apps;
      _loadingApps = false;
    });
  }

  void _onBarcodeDetected(BarcodeCapture capture) {
    if (_handlingScan || _qrData != null) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.trim().isEmpty) continue;
      _handleScannedPayload(raw);
      return;
    }
  }

  Future<void> _pickQrFromGallery() async {
    final picked = await _imagePicker.pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;

    final capture = await _scannerController.analyzeImage(picked.path);
    if (!mounted) return;

    final raw = capture?.barcodes
        .map((b) => b.rawValue)
        .firstWhere((v) => v != null && v.trim().isNotEmpty, orElse: () => null);

    if (raw == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No QR code found in the selected image.'),
        ),
      );
      return;
    }

    _handleScannedPayload(raw);
  }

  void _handleScannedPayload(String raw) {
    _handlingScan = true;
    try {
      final parsed = UpiQrParser.parse(raw);
      HapticFeedback.mediumImpact();
      setState(() {
        _applyQrData(parsed);
      });
    } on UpiQrParseException catch (e) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
      Future<void>.delayed(const Duration(seconds: 2), () {
        _handlingScan = false;
      });
    }
  }

  int? _resolveValidatedAmountPaise() {
    final qr = _qrData;
    if (qr == null) return null;
    if (qr.hasFixedAmount) return qr.fixedAmountPaise;

    final paise = CurrencyFormatter.parseRupeesToPaise(_amountController.text);
    if (paise == null) {
      setState(() => _amountError = 'Enter an amount greater than ₹0');
      return null;
    }
    return paise;
  }

  Future<Expense?> _ensurePendingExpense(int amountPaise) async {
    final qr = _qrData;
    if (qr == null) return null;
    final store = context.read<SpendStore>();
    final saved = await store.upsertPendingUpiExpense(
      existingExpenseId: _activeExpenseId,
      amountPaise: amountPaise,
      categoryId: _selectedCategoryId,
      payeeName: qr.payeeName,
      upiId: qr.upiId,
      rawQrUri: qr.rawUri,
      note: _noteController.text,
    );
    _activeExpenseId = saved.id;
    return saved;
  }

  Future<void> _payWithMerchantIntent(InstalledUpiApp app) async {
    final qr = _qrData;
    if (qr == null) return;
    final amountPaise = _resolveValidatedAmountPaise();
    if (amountPaise == null) return;

    await _ensurePendingExpense(amountPaise);
    if (!mounted) return;

    final launchUri = UpiQrParser.buildLaunchUri(
      qr,
      amountPaise: amountPaise,
    );
    _lastUsedPackageName = app.packageName;
    _awaitingUpiReturn = true;

    final launched = await UpiLauncherService.launchUpiIntent(
      uri: launchUri,
      packageName: app.packageName,
    );

    if (!mounted) return;
    if (!launched) {
      _awaitingUpiReturn = false;
      setState(() {
        _forceManualFallback = true;
        _fallbackNotice =
            '${app.appName} could not open this UPI link directly. Copy the UPI ID or open your UPI app manually.';
      });
    }
  }

  Future<void> _openUpiAppManually(InstalledUpiApp app) async {
    final amountPaise = _resolveValidatedAmountPaise();
    if (amountPaise == null) return;

    await _ensurePendingExpense(amountPaise);
    if (!mounted) return;

    _lastUsedPackageName = app.packageName;
    _awaitingUpiReturn = true;

    final launched = await UpiLauncherService.openUpiApp(app.packageName);
    if (!mounted) return;
    if (!launched) {
      _awaitingUpiReturn = false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open ${app.appName}.')),
      );
    }
  }

  Future<void> _copyUpiId() async {
    final qr = _qrData;
    if (qr == null) return;
    await Clipboard.setData(ClipboardData(text: qr.upiId));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied ${qr.upiId}')),
    );
  }

  Future<void> _promptPaymentConfirmation() async {
    final expenseId = _activeExpenseId;
    if (expenseId == null || !mounted || _isConfirmSheetOpen) return;

    final store = context.read<SpendStore>();
    final expense = await store.getExpenseById(expenseId);
    if (expense == null || !mounted) return;

    _isConfirmSheetOpen = true;
    final choice = await PaymentConfirmSheet.show(
      context,
      expense: expense,
      canRetryDirectIntent: _installedApps.isNotEmpty,
    );
    _isConfirmSheetOpen = false;
    if (!mounted || choice == null) return;

    switch (choice) {
      case PaymentConfirmChoice.yes:
        await store.updateExpenseStatus(expense.id, PaymentStatus.success);
        await store.clearActivePendingPrompt();
        if (!mounted) return;
        final formatted = CurrencyFormatter.formatPaise(expense.amountPaise);
        Navigator.of(context).popUntil((route) => route.isFirst);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Confirmed $formatted UPI payment')),
        );
      case PaymentConfirmChoice.pending:
        await store.clearActivePendingPrompt();
        if (!mounted) return;
        Navigator.of(context).popUntil((route) => route.isFirst);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Kept as pending. You can confirm it anytime from Home.',
            ),
          ),
        );
      case PaymentConfirmChoice.markFailed:
        await store.updateExpenseStatus(expense.id, PaymentStatus.failed);
        await store.clearActivePendingPrompt();
        if (!mounted) return;
        Navigator.of(context).popUntil((route) => route.isFirst);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Marked payment as failed')),
        );
      case PaymentConfirmChoice.retry:
        setState(() {
          _forceManualFallback = false;
          _fallbackNotice = null;
        });
        if (_lastUsedPackageName != null) {
          final match = _installedApps.where(
            (a) => a.packageName == _lastUsedPackageName,
          );
          if (match.isNotEmpty) {
            await _payWithMerchantIntent(match.first);
          }
        }
      case PaymentConfirmChoice.scanInUpiApp:
        setState(() {
          _forceManualFallback = true;
          _fallbackNotice =
              'Open your UPI app below and scan the same QR directly.';
        });
        if (_lastUsedPackageName != null) {
          final match = _installedApps.where(
            (a) => a.packageName == _lastUsedPackageName,
          );
          if (match.isNotEmpty) {
            await _openUpiAppManually(match.first);
          }
        }
      case PaymentConfirmChoice.copyUpiId:
        await _copyUpiId();
        setState(() {
          _forceManualFallback = true;
          _fallbackNotice =
              'UPI ID copied. Open your UPI app below to complete the payment.';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_qrData != null) {
      return _buildConfirmScaffold(context, _qrData!);
    }
    return _buildScannerScaffold(context);
  }

  Widget _buildScannerScaffold(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan UPI QR'),
        actions: <Widget>[
          if (_cameraStatus.isGranted)
            IconButton(
              tooltip: _torchEnabled ? 'Turn off flash' : 'Turn on flash',
              onPressed: () {
                _scannerController.toggleTorch();
                setState(() => _torchEnabled = !_torchEnabled);
              },
              icon: Icon(
                _torchEnabled ? Icons.flash_on : Icons.flash_off_outlined,
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: _checkingPermission
                  ? const Center(child: CircularProgressIndicator())
                  : !_cameraStatus.isGranted
                      ? Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Center(
                            child: EmptyState(
                              icon: Icons.camera_alt_outlined,
                              title: 'Camera permission needed',
                              subtitle:
                                  'Allow camera access to scan UPI QR codes, or pick a QR screenshot from your gallery.',
                              actionLabel: _cameraStatus.isPermanentlyDenied
                                  ? 'Open app settings'
                                  : 'Grant camera permission',
                              onAction: () async {
                                if (_cameraStatus.isPermanentlyDenied) {
                                  await openAppSettings();
                                } else {
                                  await _checkCameraPermission();
                                }
                              },
                            ),
                          ),
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: <Widget>[
                            MobileScanner(
                              controller: _scannerController,
                              onDetect: _onBarcodeDetected,
                            ),
                            Center(
                              child: Container(
                                width: 250,
                                height: 250,
                                decoration: BoxDecoration(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.lg),
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2.5,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: AppSpacing.xl,
                              right: AppSpacing.xl,
                              bottom: AppSpacing.xl,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: AppSpacing.sm,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.md),
                                ),
                                child: const Text(
                                  'Point your camera at any UPI QR code',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ],
                        ),
            ),
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                border: Border(top: BorderSide(color: colors.border)),
              ),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _pickQrFromGallery,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Pick QR image from gallery'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConfirmScaffold(BuildContext context, UpiQrData qr) {
    final theme = Theme.of(context);
    final colors = context.stColors;
    final categories = context.watch<SpendStore>().categories;

    final showDirectUpiApps =
        !_forceManualFallback && _installedApps.isNotEmpty;
    final signedWithoutAmount = qr.isSigned && !qr.hasFixedAmount;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Confirm payment'),
        actions: <Widget>[
          if (widget.initialQrData == null)
            TextButton(
              onPressed: () {
                setState(() {
                  _qrData = null;
                  _handlingScan = false;
                  _forceManualFallback = false;
                  _fallbackNotice = null;
                });
                _checkCameraPermission();
              },
              child: const Text('Rescan'),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          children: <Widget>[
            // Payee card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            qr.payeeName,
                            style: theme.textTheme.headlineSmall,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: qr.isMerchant
                                ? theme.colorScheme.primaryContainer
                                : colors.surfaceTonal,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Text(
                            qr.isMerchant ? 'Merchant QR' : 'Personal QR',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: qr.isMerchant
                                  ? theme.colorScheme.onPrimaryContainer
                                  : colors.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            qr.upiId,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.inkMuted,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copy UPI ID',
                          onPressed: _copyUpiId,
                          icon: const Icon(Icons.copy_outlined, size: 18),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Signed QR without fixed amount notice
            if (signedWithoutAmount) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: colors.warningBg,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: colors.warning),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.info_outline, size: 20, color: colors.warning),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'This signed QR has no fixed amount. Enter the amount inside your UPI app when it opens.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.warning,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: AppSpacing.lg),

            // Amount section
            Row(
              children: <Widget>[
                Text('Amount', style: theme.textTheme.titleSmall),
                const Spacer(),
                if (qr.hasFixedAmount)
                  Text(
                    'Fixed by QR',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (qr.hasFixedAmount)
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: colors.surfaceTonal,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  CurrencyFormatter.formatPaise(qr.fixedAmountPaise!),
                  style: theme.textTheme.headlineSmall,
                ),
              )
            else
              TextField(
                controller: _amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: theme.textTheme.headlineSmall,
                decoration: InputDecoration(
                  prefixText: '₹ ',
                  hintText: '0',
                  errorText: _amountError,
                ),
                onChanged: (_) {
                  if (_amountError != null) {
                    setState(() => _amountError = null);
                  }
                },
              ),

            const SizedBox(height: AppSpacing.lg),

            // Category selector
            Row(
              children: <Widget>[
                Text('Category', style: theme.textTheme.titleSmall),
                const Spacer(),
                if (_usedRememberedCategory)
                  Text(
                    'Remembered for this UPI ID',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: categories.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final cat = categories[index];
                  final selected = cat.id == _selectedCategoryId;
                  return ChoiceChip(
                    selected: selected,
                    showCheckmark: false,
                    avatar: Icon(
                      cat.icon,
                      size: 18,
                      color: selected
                          ? theme.colorScheme.onPrimaryContainer
                          : cat.color,
                    ),
                    label: Text(cat.name),
                    onSelected: (_) {
                      setState(() {
                        _selectedCategoryId = cat.id;
                        _usedRememberedCategory = false;
                      });
                    },
                  );
                },
              ),
            ),

            const SizedBox(height: AppSpacing.md),

            // Optional note
            TextField(
              controller: _noteController,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 80,
              decoration: const InputDecoration(
                hintText: 'Note (optional)',
                prefixIcon: Icon(Icons.notes_outlined, size: 20),
                counterText: '',
              ),
            ),

            const SizedBox(height: AppSpacing.xl),

            // Payment options
            if (_loadingApps)
              const Center(child: CircularProgressIndicator())
            else if (showDirectUpiApps) ...<Widget>[
              Text('Pay with UPI app', style: theme.textTheme.titleSmall),
              if (!qr.isMerchant) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Opens your UPI app with the UPI ID and amount prefilled. If the app rejects a personal QR, use Copy UPI ID below.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              for (final app in _installedApps) ...<Widget>[
                FilledButton.icon(
                  onPressed: () => _payWithMerchantIntent(app),
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: Text('Pay with ${app.appName}'),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              OutlinedButton.icon(
                onPressed: _copyUpiId,
                icon: const Icon(Icons.copy_outlined, size: 18),
                label: const Text('Copy UPI ID'),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    _forceManualFallback = true;
                    _fallbackNotice =
                        'Copy the UPI ID and open your UPI app manually if direct payment was rejected.';
                  });
                },
                child: const Text('Open UPI app manually instead'),
              ),
            ] else ...<Widget>[
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: colors.surfaceTonal,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  _fallbackNotice ??
                      (_installedApps.isEmpty
                          ? 'No UPI app was found on this device. Copy the UPI ID below to pay from another device or after installing a UPI app.'
                          : 'Personal UPI QR codes are often blocked by UPI intents. Copy the UPI ID and open your UPI app to pay directly.'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton.icon(
                onPressed: _copyUpiId,
                icon: const Icon(Icons.copy_outlined),
                label: const Text('Copy UPI ID'),
              ),
              if (_installedApps.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                Text('Open UPI app', style: theme.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.sm),
                for (final app in _installedApps) ...<Widget>[
                  OutlinedButton.icon(
                    onPressed: () => _openUpiAppManually(app),
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: Text('Open ${app.appName}'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
            ],

            if (_activeExpenseId != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              TextButton.icon(
                onPressed: _promptPaymentConfirmation,
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: const Text('Already paid? Confirm payment status'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
