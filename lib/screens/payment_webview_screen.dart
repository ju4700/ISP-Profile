import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../config/app_config.dart';

class PaymentWebviewScreen extends StatefulWidget {
  final String initialUrl;
  final String gatewayName;
  final double amount;

  const PaymentWebviewScreen({
    super.key,
    required this.initialUrl,
    required this.gatewayName,
    required this.amount,
  });

  @override
  State<PaymentWebviewScreen> createState() => _PaymentWebviewScreenState();
}

class _PaymentWebviewScreenState extends State<PaymentWebviewScreen> {
  late final WebViewController _controller;
  int _loadingProgress = 0;
  bool _hasCompleted = false;

  @override
  void initState() {
    super.initState();
    _initWebView();
  }

  void _initWebView() {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (mounted) {
              setState(() {
                _loadingProgress = progress;
              });
            }
          },
          onPageStarted: (url) {
            _checkUrlForCompletion(url);
          },
          onNavigationRequest: (NavigationRequest request) {
            if (request.url.startsWith('streamnet://')) {
              _handleCustomScheme(request.url);
              return NavigationDecision.prevent;
            }

            // Intercept and auto-heal any stray localhost redirects back to the live server
            if (request.url.contains('localhost:3000') || request.url.contains('127.0.0.1:3000')) {
              final correctedUrl = request.url
                  .replaceAll('https://localhost:3000', AppConfig.activeServerUrl)
                  .replaceAll('http://localhost:3000', AppConfig.activeServerUrl)
                  .replaceAll('https://127.0.0.1:3000', AppConfig.activeServerUrl)
                  .replaceAll('http://127.0.0.1:3000', AppConfig.activeServerUrl);
              _controller.loadRequest(Uri.parse(correctedUrl));
              return NavigationDecision.prevent;
            }

            return NavigationDecision.navigate;
          },
          onPageFinished: (url) {
            _checkUrlForCompletion(url);
          },
          onWebResourceError: (error) {
            final failedUrl = error.url;
            if (failedUrl != null &&
                (failedUrl.contains('localhost:3000') || failedUrl.contains('127.0.0.1:3000'))) {
              final correctedUrl = failedUrl
                  .replaceAll('https://localhost:3000', AppConfig.activeServerUrl)
                  .replaceAll('http://localhost:3000', AppConfig.activeServerUrl)
                  .replaceAll('https://127.0.0.1:3000', AppConfig.activeServerUrl)
                  .replaceAll('http://127.0.0.1:3000', AppConfig.activeServerUrl);
              _controller.loadRequest(Uri.parse(correctedUrl));
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.initialUrl));
  }

  void _handleCustomScheme(String url) {
    if (_hasCompleted) return;
    _hasCompleted = true;

    final uri = Uri.parse(url);
    final status = uri.queryParameters['status'] ?? 'unknown';
    final trx = uri.queryParameters['trx'] ?? '';

    if (status == 'success') {
      _showSuccessAndPop(trx);
    } else {
      _showFailureAndPop('Payment was cancelled or unsuccessful');
    }
  }

  void _checkUrlForCompletion(String url) {
    if (_hasCompleted) return;

    if (url.contains('/api/payments/callback/')) {
      final uri = Uri.tryParse(url);
      if (uri != null) {
        final status = uri.queryParameters['status'];
        if (status == 'fail' || status == 'cancel') {
          _hasCompleted = true;
          _showFailureAndPop('Payment was not completed');
          return;
        }
      }

      // If the callback page loaded successfully without fail status
      // Wait briefly for callback to settle and display receipt
      Future.delayed(const Duration(seconds: 2), () {
        if (!_hasCompleted && mounted) {
          _hasCompleted = true;
          _showSuccessAndPop('');
        }
      });
    }
  }

  void _showSuccessAndPop(String trxId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: const [
            Icon(Icons.check_circle, color: Color(0xFF10B981), size: 30),
            SizedBox(width: 10),
            Text('Payment Successful!'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your payment of ৳ ${widget.amount.toStringAsFixed(2)} via ${widget.gatewayName} has been processed.'),
            const SizedBox(height: 12),
            if (trxId.isNotEmpty) ...[
              const Text('Transaction ID:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey)),
              SelectableText(trxId, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 12),
            ],
            const Text(
              'Your internet connection and balance have been updated automatically.',
              style: TextStyle(fontSize: 13, color: Colors.black87),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop(); // close dialog
              Navigator.of(context).pop(true); // pop webview with success = true
            },
            child: const Text('Back to Dashboard'),
          ),
        ],
      ),
    );
  }

  void _showFailureAndPop(String reason) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(reason),
        backgroundColor: Colors.redAccent,
      ),
    );
    Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Pay with ${widget.gatewayName}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        elevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload',
            onPressed: () => _controller.reload(),
          ),
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Cancel Payment',
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Cancel Payment?'),
                  content: const Text('Are you sure you want to exit the payment screen?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Continue Paying'),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(context).pop(false);
                      },
                      child: const Text('Exit', style: TextStyle(color: Colors.redAccent)),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_loadingProgress < 100)
            LinearProgressIndicator(
              value: _loadingProgress / 100.0,
              backgroundColor: Colors.transparent,
              valueColor: AlwaysStoppedAnimation<Color>(
                widget.gatewayName.toLowerCase().contains('bkash')
                    ? const Color(0xFFE2136E)
                    : widget.gatewayName.toLowerCase().contains('nagad')
                        ? const Color(0xFFF7941D)
                        : Theme.of(context).primaryColor,
              ),
            ),
        ],
      ),
    );
  }
}
