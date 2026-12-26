import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/format_rupiah.dart';
import 'ui_kit.dart';

class ChartPoint {
  final String label;
  final double value;
  const ChartPoint(this.label, this.value);
}

class LineChartCard extends StatelessWidget {
  final String title;
  final String? badge;
  final String? subtitle;
  final List<ChartPoint> points;
  final Color lineColor;
  final Widget? headerExtra;

  const LineChartCard({
    super.key,
    required this.title,
    this.badge,
    this.subtitle,
    required this.points,
    this.lineColor = AppColors.greenChart,
    this.headerExtra,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: AppTheme.mono(size: 11)),
                    ],
                  ],
                ),
              ),
              if (badge != null) StatusPill.neutral(badge!),
            ],
          ),
          if (headerExtra != null) ...[
            const SizedBox(height: 10),
            headerExtra!,
          ],
          const SizedBox(height: 14),
          Container(
            height: 200,
            padding: const EdgeInsets.fromLTRB(8, 12, 12, 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: points.isEmpty
                ? const Center(
                    child: Text('Belum ada data grafik',
                        style: TextStyle(color: AppColors.muted, fontSize: 12)),
                  )
                : _ChartBody(points: points, lineColor: lineColor),
          ),
        ],
      ),
    );
  }
}

class _ChartBody extends StatelessWidget {
  final List<ChartPoint> points;
  final Color lineColor;
  const _ChartBody({required this.points, required this.lineColor});

  @override
  Widget build(BuildContext context) {
    final values = points.map((p) => p.value).toList();
    final minVal = math.min(0.0, values.reduce(math.min));
    final maxVal = math.max(1.0, values.reduce(math.max));
    final midVal = (minVal + maxVal) / 2;

    final firstLabel = points.first.label;
    final midLabel = points[points.length ~/ 2].label;
    final lastLabel = points.last.label;

    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              SizedBox(
                width: 64,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(_shortRp(maxVal), style: const TextStyle(fontSize: 10, color: AppColors.muted)),
                    Text(_shortRp(midVal), style: const TextStyle(fontSize: 10, color: AppColors.muted)),
                    Text(_shortRp(minVal), style: const TextStyle(fontSize: 10, color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CustomPaint(
                  painter: _LinePainter(
                    values: values,
                    minVal: minVal,
                    maxVal: maxVal,
                    lineColor: lineColor,
                  ),
                  size: Size.infinite,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: 72),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(firstLabel, style: const TextStyle(fontSize: 10, color: AppColors.muted)),
              Text(midLabel, style: const TextStyle(fontSize: 10, color: AppColors.muted)),
              Text(lastLabel, style: const TextStyle(fontSize: 10, color: AppColors.muted)),
            ],
          ),
        ),
      ],
    );
  }

  String _shortRp(double val) {
    if (val.abs() >= 1000000000) {
      return 'Rp.${(val / 1000000000).toStringAsFixed(1)}M';
    }
    if (val.abs() >= 1000000) {
      return 'Rp.${(val / 1000000).toStringAsFixed(1)}jt';
    }
    if (val.abs() >= 1000) {
      return 'Rp.${(val / 1000).toStringAsFixed(0)}rb';
    }
    return formatRupiah(val);
  }
}

class _LinePainter extends CustomPainter {
  final List<double> values;
  final double minVal;
  final double maxVal;
  final Color lineColor;

  _LinePainter({
    required this.values,
    required this.minVal,
    required this.maxVal,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = AppColors.borderLight
      ..strokeWidth = 1;

    for (int i = 0; i <= 2; i++) {
      final y = size.height * (i / 2);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (values.isEmpty) return;
    final range = (maxVal - minVal).abs() < 1e-6 ? 1.0 : (maxVal - minVal);
    final coords = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      final x = values.length == 1 ? size.width / 2 : size.width * (i / (values.length - 1));
      final norm = (values[i] - minVal) / range;
      final y = size.height - (norm * (size.height - 12)) - 6;
      coords.add(Offset(x, y));
    }

    final fillPath = Path()..moveTo(coords.first.dx, size.height);
    for (final c in coords) {
      fillPath.lineTo(c.dx, c.dy);
    }
    fillPath.lineTo(coords.last.dx, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [lineColor.withValues(alpha: 0.22), lineColor.withValues(alpha: 0.0)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final linePath = Path()..moveTo(coords.first.dx, coords.first.dy);
    for (int i = 1; i < coords.length; i++) {
      linePath.lineTo(coords.iOrLast(i).dx, coords.iOrLast(i).dy);
    }
    final linePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, linePaint);

    final dotFill = Paint()..color = Colors.white;
    final dotStroke = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final c in coords) {
      canvas.drawCircle(c, 3.2, dotFill);
      canvas.drawCircle(c, 3.2, dotStroke);
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.lineColor != lineColor;
}

extension on List<Offset> {
  Offset iOrLast(int i) => i < length ? this[i] : last;
}
