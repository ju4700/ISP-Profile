import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/api_service.dart';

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

  // Web app colors
  final Color txColor = const Color(0xFF3B82F6); // Blue
  final Color rxColor = const Color(0xFF10B981); // Green

  @override
  void initState() {
    super.initState();
    _fetchTraffic();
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
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: Colors.grey.withOpacity(0.2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header: Title & Legend
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 12,
              children: [
                // Left side: Title and LIVE badge
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.show_chart, color: txColor, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'LIVE BANDWIDTH',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.blueGrey.shade700,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: Colors.green,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Text(
                            'LIVE',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                // Right side: Legend (Download/Upload)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildLegendPill('Download', _formatSpeed(_currentDownload), txColor),
                    const SizedBox(width: 12),
                    _buildLegendPill('Upload', _formatSpeed(_currentUpload), rxColor),
                  ],
                ),
              ],
            ),
            
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16.0),
              child: Divider(height: 1, thickness: 1),
            ),
            
            // The Graph
            SizedBox(
              height: 180,
              child: _error != null && _dataPoints.isEmpty
                  ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
                  : _buildChart(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendPill(String label, String speed, Color color) {
    return Row(
      children: [
        Container(
          width: 16,
          height: 6,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade500),
        ),
        const SizedBox(width: 4),
        Text(
          speed,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
        ),
      ],
    );
  }

  Widget _buildChart() {
    if (_dataPoints.isEmpty) {
      return const Center(child: Text('Waiting for data...'));
    }

    final double minX = _dataPoints.first.time;
    final double maxX = _dataPoints.last.time > minX + 60 ? _dataPoints.last.time : minX + 60;
    
    double maxY = 1.0; // minimum scale
    for (var p in _dataPoints) {
      if (p.download > maxY) maxY = p.download;
      if (p.upload > maxY) maxY = p.upload;
    }
    // Add small padding to top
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
              color: Colors.grey.withOpacity(0.15),
              strokeWidth: 1,
              dashArray: [4, 4], // Dashed line like webapp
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
                if (value == 0 || value == maxY) return const SizedBox.shrink();
                
                String label;
                if (value < 1) {
                  label = '${(value * 1000).toInt()}K';
                } else {
                  label = '${value.toStringAsFixed(1)}M';
                }

                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: Text(
                    label,
                    style: TextStyle(color: Colors.grey.shade400, fontSize: 10),
                    textAlign: TextAlign.right,
                  ),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(enabled: false),
        lineBarsData: [
          // TX Line (Download from client perspective)
          LineChartBarData(
            spots: _dataPoints.map((p) => FlSpot(p.time, p.download)).toList(),
            isCurved: true,
            curveSmoothness: 0.35, // Smooth wave
            color: txColor,
            barWidth: 2.5,
            isStrokeCapRound: true,
            dotData: FlDotData(show: false),
            belowBarData: BarAreaData(show: false), // No fill like webapp
          ),
          // RX Line (Upload from client perspective)
          LineChartBarData(
            spots: _dataPoints.map((p) => FlSpot(p.time, p.upload)).toList(),
            isCurved: true,
            curveSmoothness: 0.35, // Smooth wave
            color: rxColor,
            barWidth: 2.5,
            isStrokeCapRound: true,
            dotData: FlDotData(show: false),
            belowBarData: BarAreaData(show: false), // No fill like webapp
          ),
        ],
      ),
      swapAnimationDuration: const Duration(milliseconds: 500),
      swapAnimationCurve: Curves.easeInOut,
    );
  }
}
