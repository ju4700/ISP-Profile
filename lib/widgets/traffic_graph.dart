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

  // User requested colors
  final Color uploadColor = const Color(0xFF3B82F6); // Blue
  final Color downloadColor = const Color(0xFF10B981); // Green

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
      
      // Parse max limit (format: "upload/download" in bps, or just a number, or 0/0)
      double maxLimit = 1.0;
      if (response['data']['maxLimit'] != null) {
        final limitParts = response['data']['maxLimit'].toString().split('/');
        if (limitParts.length == 2) {
          // Extract just the numbers, handling potential 'M' or 'k' suffixes manually or just parsing the raw string if it's already bps
          String rawDownloadLimit = limitParts[1].replaceAll(RegExp(r'[^0-9.]'), '');
          double parsed = double.tryParse(rawDownloadLimit) ?? 1000000;
          
          // If the original string had 'M', it's already in Mbps. If it was just numbers, it's in bps.
          if (limitParts[1].toUpperCase().contains('M')) {
            maxLimit = parsed;
          } else if (limitParts[1].toUpperCase().contains('K')) {
            maxLimit = parsed / 1000;
          } else {
            maxLimit = parsed / 1000000; // Assume bps
          }
        }
      }
      if (maxLimit <= 0) maxLimit = 1.0;

      setState(() {
        _isLoading = false;
        _error = null;
        _currentUpload = uploadMbps;
        _currentDownload = downloadMbps;
        
        _timeCounter += 3;
        _dataPoints.add(TrafficDataPoint(_timeCounter, uploadMbps, downloadMbps));
        
        // Keep last 30 data points exactly like webapp
        if (_dataPoints.length > 30) {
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
            // Header: Legend only
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildLegendPill('Download', _formatSpeed(_currentDownload), downloadColor),
                const SizedBox(width: 12),
                _buildLegendPill('Upload', _formatSpeed(_currentUpload), uploadColor),
              ],
            ),
            
            const SizedBox(height: 16),
            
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
    // Webapp functionality: Wait for at least 2 data points
    if (_dataPoints.length < 2) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(strokeWidth: 2),
            const SizedBox(height: 12),
            Text(
              'Establishing stream...',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade500,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    final double minX = _dataPoints.first.time;
    final double maxX = _dataPoints.last.time > minX + 60 ? _dataPoints.last.time : minX + 60;
    
    // Find the absolute highest value currently in the graph
    double highestDataPoint = 1.0; // minimum scale
    for (var point in _dataPoints) {
      if (point.upload > highestDataPoint) highestDataPoint = point.upload;
      if (point.download > highestDataPoint) highestDataPoint = point.download;
    }

    double maxY = highestDataPoint * 1.1; // 10% padding

    return LineChart(
      LineChartData(
        clipData: const FlClipData.all(),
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
              color: Colors.grey.withValues(alpha: 0.15),
              strokeWidth: 1,
              dashArray: [4, 4],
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
                    style: TextStyle(
                      color: Colors.grey.shade400,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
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
          // Download Line (Green)
          LineChartBarData(
            spots: _dataPoints.map((p) => FlSpot(p.time, p.download)).toList(),
            isCurved: true,
            curveSmoothness: 0.35,
            preventCurveOverShooting: true, // Stops the curve from dipping below 0
            color: downloadColor,
            barWidth: 2.5,
            isStrokeCapRound: true,
            dotData: FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: downloadColor.withValues(alpha: 0.15),
            ),
          ),
          // Upload Line (Blue)
          LineChartBarData(
            spots: _dataPoints.map((p) => FlSpot(p.time, p.upload)).toList(),
            isCurved: true,
            curveSmoothness: 0.35,
            preventCurveOverShooting: true, // Stops the curve from dipping below 0
            color: uploadColor,
            barWidth: 2.5,
            isStrokeCapRound: true,
            dotData: FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: uploadColor.withValues(alpha: 0.15),
            ),
          ),
        ],
      ),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
    );
  }
}
