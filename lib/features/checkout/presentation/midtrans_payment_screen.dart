import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:digistore/core/config/midtrans_config.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/features/checkout/data/midtrans_service.dart';

class MidtransPaymentScreen extends ConsumerStatefulWidget {
  final String orderNumber;
  final String snapUrl;

  const MidtransPaymentScreen({
    super.key,
    required this.orderNumber,
    required this.snapUrl,
  });

  @override
  ConsumerState<MidtransPaymentScreen> createState() =>
      _MidtransPaymentScreenState();
}

class _MidtransPaymentScreenState extends ConsumerState<MidtransPaymentScreen> {
  late final WebViewController _controller;
  bool _isLoadingPage = true;
  bool _isCheckingStatus = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoadingPage = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoadingPage = false);
          },
          onNavigationRequest: (request) {
            final url = request.url;
            if (url.startsWith(MidtransConfig.finishCallbackUrl) ||
                url.contains('transaction_status=')) {
              _verifyAndClose();
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.snapUrl));
  }

  Future<void> _verifyAndClose() async {
    if (_isCheckingStatus) return;
    setState(() => _isCheckingStatus = true);

    MidtransTransactionStatus? status;
    try {
      status = await ref
          .read(midtransServiceProvider)
          .getTransactionStatus(widget.orderNumber);
    } catch (_) {
      // Abaikan jika gagal cek status; kembalikan null agar order tetap tersimpan
    }

    if (!mounted) return;
    Navigator.pop(context, status);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _verifyAndClose();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Pembayaran ${widget.orderNumber}'),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: _isCheckingStatus ? null : _verifyAndClose,
          ),
          actions: [
            TextButton(
              onPressed: _isCheckingStatus ? null : _verifyAndClose,
              child: const Text('Selesai'),
            ),
          ],
        ),
        body: Stack(
          children: [
            WebViewWidget(controller: _controller),
            if (_isLoadingPage || _isCheckingStatus)
              const LinearProgressIndicator(
                minHeight: 3,
                color: DigiTheme.accent,
              ),
          ],
        ),
      ),
    );
  }
}
