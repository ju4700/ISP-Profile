import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'payment_webview_screen.dart';

class PaymentSheet extends StatefulWidget {
  final double dueAmount;
  final double monthlyBill;
  final List<dynamic> activeGateways;
  final VoidCallback onPaymentSuccess;

  const PaymentSheet({
    super.key,
    required this.dueAmount,
    required this.monthlyBill,
    required this.activeGateways,
    required this.onPaymentSuccess,
  });

  @override
  State<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<PaymentSheet> {
  final _amountController = TextEditingController();
  List<dynamic> _gateways = [];
  String? _selectedGateway;
  bool _isLoading = false;
  bool _isFetchingGateways = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Default amount: due amount if due > 0, otherwise monthly bill
    double initialAmount = widget.dueAmount > 0 ? widget.dueAmount : widget.monthlyBill;
    if (initialAmount <= 0) initialAmount = 500;
    _amountController.text = initialAmount.toStringAsFixed(0);

    _gateways = List<dynamic>.from(widget.activeGateways);
    _resolveInitialGateway();

    // Always fetch live from server to guarantee instant sync with webapp gateway settings
    _fetchGatewaysLive();
  }

  void _resolveInitialGateway() {
    if (_gateways.isNotEmpty) {
      final codes = _gateways.map((g) => (g['gatewayCode'] ?? '').toString().toLowerCase()).toList();
      // Keep previously selected if still valid
      if (_selectedGateway != null && codes.contains(_selectedGateway)) {
        return;
      }
      if (codes.contains('bkash')) {
        _selectedGateway = 'bkash';
      } else if (codes.contains('nagad')) {
        _selectedGateway = 'nagad';
      } else if (codes.contains('sslcommerz')) {
        _selectedGateway = 'sslcommerz';
      } else {
        _selectedGateway = codes.first;
      }
    } else {
      _selectedGateway = null;
    }
  }

  Future<void> _fetchGatewaysLive() async {
    if (_gateways.isEmpty) {
      setState(() {
        _isFetchingGateways = true;
      });
    }

    final liveGateways = await ApiService.getActiveGateways();

    if (!mounted) return;

    setState(() {
      _gateways = liveGateways;
      _resolveInitialGateway();
      _isFetchingGateways = false;
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _handleInitiatePayment() async {
    if (_selectedGateway == null) {
      setState(() {
        _error = 'Please select an available payment gateway';
      });
      return;
    }

    final rawAmount = _amountController.text.trim();
    final amount = double.tryParse(rawAmount);

    if (amount == null || amount <= 0) {
      setState(() {
        _error = 'Please enter a valid payment amount';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    final response = await ApiService.initiatePayment(
      amount: amount,
      gatewayCode: _selectedGateway!,
    );

    if (!mounted) return;

    setState(() {
      _isLoading = false;
    });

    if (response['success'] == true && response['data']?['redirectUrl'] != null) {
      final redirectUrl = response['data']['redirectUrl'];
      final gatewayName = response['data']['gatewayName'] ?? _selectedGateway!.toUpperCase();

      // Launch in-app WebView
      final result = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => PaymentWebviewScreen(
            initialUrl: redirectUrl,
            gatewayName: gatewayName,
            amount: amount,
          ),
        ),
      );

      if (result == true && mounted) {
        Navigator.of(context).pop(); // dismiss bottom sheet
        widget.onPaymentSuccess();
      }
    } else {
      setState(() {
        _error = response['message'] ?? 'Failed to initialize payment gateway';
      });
    }
  }

  Widget _buildGatewayTile({
    required String code,
    required String name,
    required Color color,
    required IconData icon,
    String? subtitle,
  }) {
    final isSelected = _selectedGateway == code;
    return InkWell(
      onTap: () {
        setState(() {
          _selectedGateway = code;
        });
      },
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.08) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? color : Colors.black87,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                ],
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle, color: color, size: 24)
            else
              Icon(Icons.radio_button_off, color: Colors.grey.shade400, size: 24),
          ],
        ),
      ),
    );
  }

  List<Widget> _renderEnabledGatewayTiles() {
    if (_isFetchingGateways) {
      return [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24.0),
          child: Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      ];
    }

    if (_gateways.isEmpty) {
      return [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.amber.shade200),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: Colors.amber.shade800, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'No online payment gateways are currently enabled by the administrator.',
                  style: TextStyle(fontSize: 13, color: Colors.amber.shade900),
                ),
              ),
            ],
          ),
        ),
      ];
    }

    final List<Widget> tiles = [];
    final seenCodes = <String>{};

    for (final g in _gateways) {
      final code = (g['gatewayCode'] ?? '').toString().toLowerCase();
      if (seenCodes.contains(code)) continue;
      seenCodes.add(code);

      final displayName = (g['displayName'] ?? '').toString();

      if (code == 'bkash') {
        tiles.add(
          _buildGatewayTile(
            code: 'bkash',
            name: displayName.isNotEmpty ? displayName : 'bKash Checkout',
            color: const Color(0xFFE2136E),
            icon: Icons.account_balance_wallet,
            subtitle: 'Instant recharge & auto-unblock',
          ),
        );
      } else if (code == 'nagad') {
        tiles.add(
          _buildGatewayTile(
            code: 'nagad',
            name: displayName.isNotEmpty ? displayName : 'Nagad Gateway',
            color: const Color(0xFFF7941D),
            icon: Icons.payments,
            subtitle: 'Pay directly with Nagad account',
          ),
        );
      } else if (code == 'sslcommerz') {
        tiles.add(
          _buildGatewayTile(
            code: 'sslcommerz',
            name: displayName.isNotEmpty ? displayName : 'SSLCommerz (Cards & MFS)',
            color: const Color(0xFF1E3A8A),
            icon: Icons.credit_card,
            subtitle: 'Visa, Mastercard, Nexus, Rocket',
          ),
        );
      } else if (code == 'stripe') {
        tiles.add(
          _buildGatewayTile(
            code: 'stripe',
            name: displayName.isNotEmpty ? displayName : 'Stripe International',
            color: const Color(0xFF6366F1),
            icon: Icons.language,
            subtitle: 'International cards & USD',
          ),
        );
      } else {
        tiles.add(
          _buildGatewayTile(
            code: code,
            name: displayName.isNotEmpty ? displayName : code.toUpperCase(),
            color: const Color(0xFF2563EB),
            icon: Icons.payment,
            subtitle: 'Online payment',
          ),
        );
      }
      tiles.add(const SizedBox(height: 8));
    }

    // Remove trailing spacer
    if (tiles.isNotEmpty && tiles.last is SizedBox) {
      tiles.removeLast();
    }

    return tiles;
  }

  Color _getButtonColor() {
    if (_selectedGateway == 'bkash') return const Color(0xFFE2136E);
    if (_selectedGateway == 'nagad') return const Color(0xFFF7941D);
    if (_selectedGateway == 'sslcommerz') return const Color(0xFF1E3A8A);
    return const Color(0xFF2563EB);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag Handle Bar
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Redesigned Clean Header Row (No ugly line/divider underneath)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.shield_outlined, size: 16, color: Color(0xFF10B981)),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Recharge Account',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: const Text(
                        'SECURE',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF16A34A),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
                InkWell(
                  onTap: () => Navigator.of(context).pop(),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.close, size: 18, color: Colors.grey.shade700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Summary Card (Due or Package Rate)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: widget.dueAmount > 0 ? Colors.red.shade50 : Colors.blue.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: widget.dueAmount > 0 ? Colors.red.shade200 : Colors.blue.shade200,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.dueAmount > 0 ? 'Total Due Amount' : 'Monthly Package Rate',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: widget.dueAmount > 0 ? Colors.red.shade800 : Colors.blue.shade800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '৳ ${widget.dueAmount > 0 ? widget.dueAmount.toStringAsFixed(2) : widget.monthlyBill.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: widget.dueAmount > 0 ? Colors.red.shade900 : Colors.blue.shade900,
                        ),
                      ),
                    ],
                  ),
                  Icon(
                    widget.dueAmount > 0 ? Icons.warning_amber_rounded : Icons.verified_outlined,
                    color: widget.dueAmount > 0 ? Colors.red.shade700 : Colors.blue.shade700,
                    size: 30,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Amount Input
            const Text(
              'Enter Amount (৳ BDT)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                prefixText: '৳ ',
                prefixStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
            const SizedBox(height: 10),

            // Quick Amount Chips
            Wrap(
              spacing: 8,
              children: [
                if (widget.dueAmount > 0)
                  ActionChip(
                    label: Text('Full Due (৳${widget.dueAmount.toStringAsFixed(0)})'),
                    onPressed: () {
                      setState(() {
                        _amountController.text = widget.dueAmount.toStringAsFixed(0);
                      });
                    },
                  ),
                if (widget.monthlyBill > 0)
                  ActionChip(
                    label: Text('1 Month (৳${widget.monthlyBill.toStringAsFixed(0)})'),
                    onPressed: () {
                      setState(() {
                        _amountController.text = widget.monthlyBill.toStringAsFixed(0);
                      });
                    },
                  ),
                if (widget.monthlyBill > 0)
                  ActionChip(
                    label: Text('2 Months (৳${(widget.monthlyBill * 2).toStringAsFixed(0)})'),
                    onPressed: () {
                      setState(() {
                        _amountController.text = (widget.monthlyBill * 2).toStringAsFixed(0);
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 18),

            // Payment Methods Header
            const Text(
              'Payment Method',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
            const SizedBox(height: 10),

            // Dynamic Payment Gateways (Only displays enabled ones)
            ..._renderEnabledGatewayTiles(),

            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 22),

            // Action Button
            SizedBox(
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _getButtonColor(),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 1.5,
                ),
                onPressed: (_isLoading || _gateways.isEmpty) ? null : _handleInitiatePayment,
                child: _isLoading
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(Icons.lock_outline, size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Proceed to Pay',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
