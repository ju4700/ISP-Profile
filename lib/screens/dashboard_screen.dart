import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/traffic_graph.dart';
import 'login_screen.dart';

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

  @override
  void initState() {
    super.initState();
    _fetchData();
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

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 18,
                    ),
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
              )
            ],
          ),
        ),
      );
    }

    final data = _clientData!;
    final bool isActive = data['status']?.toString().toLowerCase() == 'active';

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Account'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: AppTheme.textPrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _handleLogout,
            tooltip: 'Logout',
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
                  // Profile Header
                  Card(
                    color: AppTheme.primaryColor,
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        children: [
                          Text(
                            data['name'] ?? 'Unknown User',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.displayLarge?.copyWith(
                              color: Colors.white,
                              fontSize: 24,
                            ),
                          ),
                          if (data['mobile'] != null && data['mobile'].toString().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.phone, color: Colors.white70, size: 16),
                                  const SizedBox(width: 4),
                                  Text(
                                    data['mobile'],
                                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                                  ),
                                ],
                              ),
                            ),
                          if (data['address'] != null && data['address'].toString().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8.0, bottom: 4.0),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      data['address'],
                                      style: const TextStyle(color: Colors.white70, fontSize: 14),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white24,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'ID: ${data['clientId']}',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  Text(
                    'Service Details',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  
                  _buildStatCard(
                    'Status',
                    data['status'] ?? 'Unknown',
                    isActive ? Icons.check_circle : Icons.cancel,
                    isActive ? AppTheme.accentColor : Colors.redAccent,
                  ),
                  const SizedBox(height: 8),
                  
                  _buildStatCard(
                    'Package',
                    data['virtualPackageName'] ?? 'Unknown Package',
                    Icons.speed,
                    AppTheme.primaryColor,
                  ),
                  const SizedBox(height: 8),
                  
                  _buildStatCard(
                    'Monthly Bill',
                    '৳ ${data['billAmount'] ?? 0}',
                    Icons.payments_outlined,
                    Colors.orange,
                  ),
                  const SizedBox(height: 8),
                  
                  _buildStatCard(
                    'Expiry Date',
                    data['expiryDate'] != null 
                        ? data['expiryDate'].toString().split(' ')[0]
                        : 'N/A',
                    Icons.calendar_today,
                    Colors.purple,
                  ),
                  
                  const SizedBox(height: 24),
                  Text(
                    'Technical Details',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  
                  _buildStatCard(
                    'IP Address',
                    data['ipAddress']?.toString().isNotEmpty == true 
                        ? data['ipAddress'] 
                        : 'Dynamic / PPPoE',
                    Icons.router,
                    Colors.blueGrey,
                  ),
                  const SizedBox(height: 8),
                  
                  _buildStatCard(
                    'MAC Address',
                    data['macAddress']?.toString().isNotEmpty == true 
                        ? data['macAddress'] 
                        : 'Not Registered',
                    Icons.devices,
                    Colors.blueGrey,
                  ),
                  
                  const SizedBox(height: 24),
                  
                  if (_sessionData != null) ...[
                    Text(
                      'Live Session Stats',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    _buildStatCard(
                      'Uptime',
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
                    const SizedBox(height: 24),
                  ],
                  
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
