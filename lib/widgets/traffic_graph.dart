import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class TrafficDataPoint {
  final double time;
  final double upload;
  final double download;

  TrafficDataPoint(this.time, this.upload, this.download);
}

class TrafficGraph extends StatefulWidget {
  const TrafficGraph({super.key});

  @override
  State<TrafficGraph> createState() => _TrafficGraphState();
}

class _TrafficGraphState extends State<TrafficGraph> {
  final List<TrafficDataPoint> _dataPoints = [];
  Timer? _timer;
  double _timeCounter = 0;
  bool _isLoading = true;
  String? _error;
  
  double _currentUpload = 0;
  double _currentDownload = 0;

  @override
  void initState() {
    super.initState();
    _fetchTraffic(); // Initial fetch
    _timer = Timer.periodic(const Duration(seconds: 3), (timer) {
      _fetchTraffic();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetchTraffic() async {
    final response = await ApiService.getTraffic();
    if (!mounted) return;

    if (response['success'] == true) {
      final uploadBps = (response['data']['upload'] ?? 0).toDouble();
      final downloadBps = (response['data']['download'] ?? 0).toDouble();
      
      // Convert to Mbps for display
      final uploadMbps = uploadBps / 1000000;
      final downloadMbps = downloadBps / 1000000;

      setState(() {
        _isLoading = false;
        _error = null;
        _currentUpload = uploadMbps;
        _currentDownload = downloadMbps;
        
        _timeCounter += 3;
        _dataPoints.add(TrafficDataPoint(_timeCounter, uploadMbps, downloadMbps));
        
        // Keep only last 20 points for smooth scrolling
        if (_dataPoints.length > 20) {
          _dataPoints.removeAt(0);
        }
      });
    } else {
      setState(() {
        _error = response['message'] ?? 'Failed to load traffic';
      });
    }
  }

  String _formatSpeed(double mbps) {
    if (mbps < 1) {
      return '${(mbps * 1000).toStringAsFixed(1)} Kbps';
    }
    return '${mbps.toStringAsFixed(2)} Mbps';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Live Bandwidth',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (_isLoading && _dataPoints.isEmpty)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
              ],
            ),
            const SizedBox(height: 16),
            
            // Legend and Current Speed
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildLegendItem(
                  'Download',
                  _formatSpeed(_currentDownload),
                  AppTheme.primaryColor,
                  Icons.arrow_downward,
                ),
                _buildLegendItem(
                  'Upload',
                  _formatSpeed(_currentUpload),
                  AppTheme.accentColor,
                  Icons.arrow_upward,
                ),
              ],
            ),
            
            const SizedBox(height: 24),
            
            // The Graph
            SizedBox(
              height: 200,
              child: _error != null && _dataPoints.isEmpty
                  ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
                  : _buildChart(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(String label, String speed, Color color, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 16),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12)),
            Text(speed, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          ],
        )
      ],
    );
  }

  Widget _buildChart() {
    if (_dataPoints.isEmpty) {
      return const Center(child: Text('Waiting for data...'));
    }

    final double minX = _dataPoints.first.time;
    final double maxX = _dataPoints.last.time > minX + 60 ? _dataPoints.last.time : minX + 60;
    
    // Find max Y for scaling
    double maxY = 1.0; // minimum 1 Mbps scale
    for (var p in _dataPoints) {
      if (p.download > maxY) maxY = p.download;
      if (p.upload > maxY) maxY = p.upload;
    }
    // Add 20% padding to top
    maxY = maxY * 1.2;

    return LineChart(
      LineChartData(
        minX: minX,
        maxX: maxX,
        minY: 0,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: maxY / 4 > 0 ? maxY / 4 : 1,
          getDrawingHorizontalLine: (value) {
            return FlLine(
              color: Colors.grey.withOpacity(0.2),
              strokeWidth: 1,
              dashArray: [5, 5],
            );
          },
        ),
        titlesData: FlTitlesData(
          show: true,
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) {
                if (value == 0) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: Text(
                    value.toStringAsFixed(1),
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 10),
                    textAlign: TextAlign.right,
                  ),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          // Download Line
          LineChartBarData(
            spots: _dataPoints.map((p) => FlSpot(p.time, p.download)).toList(),
            isCurved: true,
            color: AppTheme.primaryColor,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: AppTheme.primaryColor.withOpacity(0.15),
            ),
          ),
          // Upload Line
          LineChartBarData(
            spots: _dataPoints.map((p) => FlSpot(p.time, p.upload)).toList(),
            isCurved: true,
            color: AppTheme.accentColor,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: AppTheme.accentColor.withOpacity(0.1),
            ),
          ),
        ],
      ),
      swapAnimationDuration: const Duration(milliseconds: 500),
      swapAnimationCurve: Curves.easeInOut,
    );
  }
}
