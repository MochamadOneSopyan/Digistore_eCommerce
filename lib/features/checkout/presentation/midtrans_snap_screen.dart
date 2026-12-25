import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/features/orders/presentation/order_tracking_screen.dart';

class MidtransSnapScreen extends StatefulWidget {
  final String redirectUrl;
  final String orderId;
  final String orderNumber;

  const MidtransSnapScreen({
    super.key,
    required this.redirectUrl,
    required this.orderId,
    required this.orderNumber,
  });

  @override
  State<MidtransSnapScreen> createState() => _MidtransSnapScreenState();
}

class _MidtransSnapScreenState extends State<MidtransSnapScreen> {
  late final WebViewController _webViewController;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(DigiTheme.canvas)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoading = true);
          },
          onPageFinished: (url) {
            if (mounted) setState(() => _isLoading = false);
            _checkPaymentCallback(url);
          },
          onWebResourceError: (error) {
            if (mounted) setState(() => _isLoading = false);
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.redirectUrl));
  }

  Future<void> _checkPaymentCallback(String url) async {
    final lowerUrl = url.toLowerCase();
    if (lowerUrl.contains('status_code=200') || lowerUrl.contains('#success')) {
      // Payment Successful
      await FirebaseFirestore.instance
          .collection('orders')
          .doc(widget.orderId)
          .update({'status': 'Diproses'});

      if (!mounted) return;
      _finishAndNavigate();
    } else if (lowerUrl.contains('status_code=201') || lowerUrl.contains('#pending')) {
      // Payment Pending
      await FirebaseFirestore.instance
          .collection('orders')
          .doc(widget.orderId)
          .update({'status': 'Menunggu Pembayaran'});
    }
  }

  void _finishAndNavigate() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const OrderTrackingScreen()),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Tutup Pembayaran?'),
            content: const Text(
              'Status pesanan Anda akan tersimpan sebagai "Menunggu Pembayaran". Anda dapat melanjutkan pembayaran kapan saja.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Lanjutkan Pembayaran'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Tutup'),
              ),
            ],
          ),
        );

        if (confirm == true && mounted) {
          _finishAndNavigate();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Pembayaran ${widget.orderNumber}'),
          actions: [
            IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.maybePop(context),
            ),
          ],
        ),
        body: Stack(
          children: [
            WebViewWidget(controller: _webViewController),
            if (_isLoading)
              const Center(
                child: CircularProgressIndicator(),
              ),
          ],
        ),
      ),
    );
  }
}
