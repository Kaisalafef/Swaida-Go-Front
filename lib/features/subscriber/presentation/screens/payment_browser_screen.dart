// lib/features/subscriber/presentation/screens/payment_browser_screen.dart
//
// iOS: الدفع يتم في Safari خارج التطبيق (قاعدة Apple الخاصة بالتبرعات).
// التأكيد: نحفظ رقم آخر إيصال قبل فتح المتصفح، ولا نعتبر الدفع ناجحاً
// إلا إذا ظهر إيصال برقم جديد.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/back_guard.dart';
import '../../../../shared/widgets/blue_app_bar.dart';
import '../../data/models/subscriber_models.dart';
import '../../data/repositories/subscriber_repository.dart';

class PaymentBrowserScreen extends StatefulWidget {
  final PaymentSession session;

  const PaymentBrowserScreen({super.key, required this.session});

  @override
  State<PaymentBrowserScreen> createState() => _PaymentBrowserScreenState();
}

class _PaymentBrowserScreenState extends State<PaymentBrowserScreen>
    with WidgetsBindingObserver {
  final _repo = SubscriberRepository();

  String? _receiptBefore;
  bool _baselineReady = false;
  bool _opened = false;
  bool _checking = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadBaseline();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // المستخدم عاد من Safari
    if (state == AppLifecycleState.resumed && _opened) _check();
  }

  Future<void> _loadBaseline() async {
    setState(() => _message = null);
    try {
      final receipt = await _repo.getLatestReceipt();
      if (!mounted) return;
      setState(() {
        _receiptBefore = receipt?.receiptNumber;
        _baselineReady = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'تعذّر الاتصال بالخادم. لم يُخصم أي مبلغ.');
    }
  }

  Future<void> _openBrowser() async {
    bool ok = false;
    try {
      ok = await launchUrl(
        Uri.parse(widget.session.checkoutUrl),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _opened = ok;
      _message = ok ? null : 'تعذّر فتح المتصفح.';
    });
  }

  Future<void> _check() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _message = null;
    });

    for (var i = 0; i < 4; i++) {
      await Future<void>.delayed(Duration(seconds: 2 + i));
      if (!mounted) return;
      try {
        final receipt = await _repo.getLatestReceipt();
        if (!mounted) return;
        if (receipt != null && receipt.receiptNumber != _receiptBefore) {
          context.go('/confirmation', extra: widget.session);
          return;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _checking = false;
      _message = 'لم يصل تأكيد الدفع بعد. إن خُصم المبلغ فلا تُعد الدفع، '
          'وسيظهر في سجلك خلال دقائق.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return BackGuard(
      onBack: () async => context.go('/home'),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: BlueAppBar(
            title: 'إتمام الدفع',
            onBack: () => context.go('/home'),
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.open_in_browser_rounded,
                        size: 64, color: AppColors.primary),
                    const SizedBox(height: 16),
                    Text(
                      'يتم الدفع في متصفح Safari. بعد الانتهاء عد إلى التطبيق.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.cairo(
                          fontSize: 15, color: AppColors.accent),
                    ),
                    if (_message != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _message!,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.cairo(
                            fontSize: 13, color: AppColors.error),
                      ),
                    ],
                    const SizedBox(height: 24),
                    if (_checking)
                      const Center(child: CircularProgressIndicator())
                    else if (!_baselineReady)
                      AppButton(
                          label: 'إعادة المحاولة', onPressed: _loadBaseline)
                    else if (!_opened)
                        AppButton(
                            label: 'المتابعة إلى المتصفح',
                            onPressed: _openBrowser)
                      else
                        AppButton(label: 'تحقق من الدفع', onPressed: _check),
                    const SizedBox(height: 12),
                    AppButton(
                      label: 'العودة للرئيسية',
                      onPressed: () => context.go('/home'),
                      outlined: true,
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