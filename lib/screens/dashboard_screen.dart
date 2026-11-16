import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/traffic_graph.dart';
import 'login_screen.dart';
import 'payment_sheet.dart';
import 'payment_history_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _clientData;
  Map<String, dynamic>? _sessionData;
  String? _error;
  String _companyName = 'StreamNet';

  @override
  void initState() {
    super.initState();
    _loadCachedCompanyName();
    _fetchData();
  }

  Future<void> _loadCachedCompanyName() async {
    final cached = await ApiService.getCachedCompanyName();
    if (mounted) {
      setState(() {
        _companyName = cached;
      });
    }
  }

  Future<void> _fetchData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final response = await ApiService.getMe();
    final sessionResponse = await ApiService.getSessionStats();

    if (!mounted) return;

    if (response['success'] == true) {
      setState(() {
        _clientData = response['data']['client'];
        final serverCompanyName = (_clientData!['companyName'] ?? '').toString().trim();
        if (serverCompanyName.isNotEmpty) {
          _companyName = serverCompanyName;
        }
        if (sessionResponse['success'] == true) {
          _sessionData = sessionResponse['data'];
        }
        _isLoading = false;
      });
    } else {
      setState(() {
        _error = response['message'] ?? 'Failed to load data';
        _isLoading = false;
      });
    }
  }

  String _formatBytesToMB(dynamic bytes) {
    if (bytes == null) return '0.00 MB';
    double val = bytes is num ? bytes.toDouble() : double.tryParse(bytes.toString()) ?? 0.0;
    return '${(val / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  Future<void> _handleLogout() async {
    await ApiService.logout();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    try {
      if (await canLaunchUrl(launchUri)) {
        await launchUrl(launchUri);
      } else {
        _showToast('Cannot launch dialer for $phoneNumber');
      }
    } catch (_) {
      _showToast('Unable to open phone app');
    }
  }

  Future<void> _openWhatsApp(String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final Uri uri = Uri.parse('https://wa.me/$cleanPhone');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        _showToast('WhatsApp is not installed');
      }
    } catch (_) {
      _showToast('Unable to open WhatsApp');
    }
  }

  void _showToast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  void _openPaymentSheet() {
    if (_clientData == null) return;

    final dueAmount = (_clientData!['dueAmount'] ?? 0).toDouble();
    final monthlyBill = (_clientData!['billAmount'] ?? 0).toDouble();
    final activeGateways = _clientData!['activeGateways'] as List<dynamic>? ?? [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PaymentSheet(
        dueAmount: dueAmount,
        monthlyBill: monthlyBill,
        activeGateways: activeGateways,
        onPaymentSuccess: () {
          _fetchData();
        },
      ),
    );
  }

  Widget _buildDueHeroCard(Map<String, dynamic> data) {
    final double dueAmount = (data['dueAmount'] ?? 0).toDouble();
    final double advanceAmount = (data['advanceAmount'] ?? 0).toDouble();
    final bool isExpired = data['isExpired'] == true;
    final int daysRemaining = data['daysRemaining'] is num ? (data['daysRemaining'] as num).toInt() : 0;
    final String? formattedExpiry = data['formattedExpiry'];

    Color cardBg;
    Color accentColor;
    String statusTitle;
    String statusSubtitle;
    IconData statusIcon;

    if (isExpired) {
      cardBg = const Color(0xFFFEF2F2);
      accentColor = const Color(0xFFDC2626);
      statusTitle = 'Subscription Expired';
      statusSubtitle = 'Recharge now to instantly reactivate your broadband.';
      statusIcon = Icons.warning_rounded;
    } else if (dueAmount > 0) {
      cardBg = const Color(0xFFFFFBEB);
      accentColor = const Color(0xFFD97706);
      statusTitle = 'Bill Payment Due';
      statusSubtitle = formattedExpiry != null
          ? 'Expires on $formattedExpiry ($daysRemaining days remaining)'
          : 'Payment is pending for this billing cycle.';
      statusIcon = Icons.alarm;
    } else if (advanceAmount > 0) {
      cardBg = const Color(0xFFF0FDF4);
      accentColor = const Color(0xFF16A34A);
      statusTitle = 'Advance Balance Active';
      statusSubtitle = formattedExpiry != null
          ? 'Account in good standing. Expiry: $formattedExpiry'
          : 'Your account has advance credit.';
      statusIcon = Icons.verified_user_rounded;
    } else {
      cardBg = const Color(0xFFEFF6FF);
      accentColor = const Color(0xFF2563EB);
      statusTitle = 'Account Fully Paid';
      statusSubtitle = formattedExpiry != null
          ? 'Next renewal: $formattedExpiry'
          : 'No outstanding bills pending.';
      statusIcon = Icons.check_circle_rounded;
    }

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: accentColor.withValues(alpha: 0.3), width: 1.5),
      ),
      color: cardBg,
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(statusIcon, color: accentColor, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        statusTitle,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: accentColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        statusSubtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dueAmount > 0
                            ? 'Total Due Amount'
                            : advanceAmount > 0
                                ? 'Advance Credit'
                                : 'Current Balance',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '৳ ${dueAmount > 0 ? dueAmount.toStringAsFixed(2) : advanceAmount > 0 ? advanceAmount.toStringAsFixed(2) : '0.00'}',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: dueAmount > 0
                              ? const Color(0xFFDC2626)
                              : advanceAmount > 0
                                  ? const Color(0xFF16A34A)
                                  : Colors.black87,
                        ),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: dueAmount > 0 || isExpired
                          ? const Color(0xFFE2136E) // bKash Pink for urgent action
                          : const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      elevation: 1,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _openPaymentSheet,
                    icon: const Icon(Icons.payment, size: 18),
                    label: Text(
                      dueAmount > 0 || isExpired ? 'Pay Now' : 'Recharge',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionRow(Map<String, dynamic> data) {
    final supportPhone = data['supportPhone']?.toString() ?? '09638000000';
    final whatsapp = data['whatsappSupport']?.toString() ?? '+8801700000000';

    return Row(
      children: [
        Expanded(
          child: _buildActionTile(
            title: 'Pay Bill',
            icon: Icons.credit_card,
            color: const Color(0xFFE2136E),
            onTap: _openPaymentSheet,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildActionTile(
            title: 'Invoices',
            icon: Icons.receipt_long,
            color: const Color(0xFF2563EB),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PaymentHistoryScreen()),
              );
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildActionTile(
            title: 'Helpline',
            icon: Icons.call,
            color: const Color(0xFF10B981),
            onTap: () => _makePhoneCall(supportPhone),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildActionTile(
            title: 'WhatsApp',
            icon: Icons.chat,
            color: const Color(0xFF25D366),
            onTap: () => _openWhatsApp(whatsapp),
          ),
        ),
      ],
    );
  }

  Widget _buildActionTile({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black87),
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
              const SizedBox(height: 16),
              Text(_error!, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _fetchData,
                child: const Text('Retry'),
              ),
              TextButton(
                onPressed: _handleLogout,
                child: const Text('Logout'),
              ),
            ],
          ),
        ),
      );
    }

    final data = _clientData!;
    final bool isActive = data['status']?.toString().toLowerCase() == 'active';

    return Scaffold(
      appBar: AppBar(
        title: Text(_companyName, style: const TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long_outlined),
            tooltip: 'Payment Invoices',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PaymentHistoryScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: _handleLogout,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Profile Header Card
                  Card(
                    color: AppTheme.primaryColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        children: [
                          Text(
                            data['name'] ?? 'Subscriber',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (data['mobile'] != null && data['mobile'].toString().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6.0),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.phone, color: Colors.white70, size: 14),
                                  const SizedBox(width: 4),
                                  Text(
                                    data['mobile'],
                                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                          if (data['address'] != null && data['address'].toString().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4.0),
                              child: Text(
                                data['address'],
                                style: const TextStyle(color: Colors.white70, fontSize: 12),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white24,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              'Client ID: ${data['clientId']}',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Due / Balance Hero Card
                  _buildDueHeroCard(data),
                  const SizedBox(height: 16),

                  // Quick Action Buttons (Pay Bill, Invoices, Helpline, WhatsApp)
                  _buildQuickActionRow(data),
                  const SizedBox(height: 20),

                  // Service Overview
                  const Text(
                    'Package & Connection',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),

                  _buildStatCard(
                    'Connection Status',
                    data['status'] ?? 'Unknown',
                    isActive ? Icons.check_circle : Icons.cancel,
                    isActive ? AppTheme.accentColor : Colors.redAccent,
                  ),
                  const SizedBox(height: 8),

                  _buildStatCard(
                    'Internet Package',
                    data['virtualPackageName'] ?? 'Broadband Plan',
                    Icons.speed,
                    AppTheme.primaryColor,
                  ),
                  const SizedBox(height: 8),

                  _buildStatCard(
                    'Monthly Package Bill',
                    '৳ ${data['billAmount'] ?? 0}',
                    Icons.payments_outlined,
                    Colors.orange,
                  ),
                  const SizedBox(height: 8),

                  _buildStatCard(
                    'Current Expiry Date',
                    data['formattedExpiry'] ?? (data['expiryDate'] != null ? data['expiryDate'].toString().split(' ')[0] : 'N/A'),
                    Icons.calendar_today,
                    Colors.purple,
                  ),

                  const SizedBox(height: 20),
                  const Text(
                    'Technical Details',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),

                  _buildStatCard(
                    'Assigned IP',
                    data['ipAddress']?.toString().isNotEmpty == true ? data['ipAddress'] : 'Dynamic PPPoE IP',
                    Icons.router,
                    Colors.blueGrey,
                  ),
                  const SizedBox(height: 8),

                  _buildStatCard(
                    'MAC Address',
                    data['macAddress']?.toString().isNotEmpty == true ? data['macAddress'] : 'Auto-detected',
                    Icons.devices,
                    Colors.blueGrey,
                  ),

                  const SizedBox(height: 20),

                  if (_sessionData != null) ...[
                    const Text(
                      'Live Session Statistics',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    _buildStatCard(
                      'Session Uptime',
                      _sessionData!['uptime']?.toString() ?? 'N/A',
                      Icons.timer,
                      Colors.teal,
                    ),
                    const SizedBox(height: 8),
                    _buildStatCard(
                      'Total Downloaded',
                      _formatBytesToMB(_sessionData!['downloadBytes']),
                      Icons.download,
                      Colors.blue,
                    ),
                    const SizedBox(height: 8),
                    _buildStatCard(
                      'Total Uploaded',
                      _formatBytesToMB(_sessionData!['uploadBytes']),
                      Icons.upload,
                      Colors.green,
                    ),
                    const SizedBox(height: 20),
                  ],

                  // Real-time Traffic Graph
                  const TrafficGraph(),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
