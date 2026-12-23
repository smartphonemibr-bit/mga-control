import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/diagnostics_models.dart';
import '../theme/app_theme.dart';

class LatencyChart extends StatelessWidget {
  const LatencyChart({super.key, required this.samples});

  final List<PingSample> samples;

  @override
  Widget build(BuildContext context) {
    if (samples.isEmpty) {
      return Container(
        height: 140,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: const Text(
          'Inicie um teste de ping para ver o gráfico de latência',
          style: TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      );
    }

    return Container(
      height: 150,
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: CustomPaint(
        painter: _LatencyChartPainter(samples),
        size: const Size(double.infinity, double.infinity),
      ),
    );
  }
}

class _LatencyChartPainter extends CustomPainter {
  _LatencyChartPainter(this.samples);

  final List<PingSample> samples;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.7)
      ..strokeWidth = 1;

    for (var i = 0; i <= 3; i++) {
      final y = size.height * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final valid = samples
        .where((s) => s.success && s.latencyMs != null)
        .map((s) => s.latencyMs!)
        .toList();
    final maxVal = valid.isEmpty ? 50.0 : math.max(10.0, valid.reduce(math.max) * 1.25);

    final stepX = samples.length <= 1 ? size.width : size.width / (samples.length - 1);
    final linePath = Path();
    final fillPath = Path();
    bool started = false;
    double lastX = 0;

    final pointOffsets = <(Offset, bool)>[];

    for (var i = 0; i < samples.length; i++) {
      final s = samples[i];
      final x = samples.length == 1 ? size.width / 2 : i * stepX;
      if (s.success && s.latencyMs != null) {
        final norm = (s.latencyMs! / maxVal).clamp(0.0, 1.0);
        final y = size.height - (norm * (size.height - 12)) - 6;
        final offset = Offset(x, y);
        pointOffsets.add((offset, true));
        if (!started) {
          linePath.moveTo(x, y);
          fillPath.moveTo(x, size.height);
          fillPath.lineTo(x, y);
          started = true;
        } else {
          linePath.lineTo(x, y);
          fillPath.lineTo(x, y);
        }
        lastX = x;
      } else {
        pointOffsets.add((Offset(x, size.height - 6), false));
      }
    }

    if (started) {
      fillPath.lineTo(lastX, size.height);
      fillPath.close();

      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.primary.withValues(alpha: 0.32),
            AppColors.primary.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      canvas.drawPath(fillPath, fillPaint);

      final linePaint = Paint()
        ..color = AppColors.primary
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(linePath, linePaint);
    }

    for (final (offset, ok) in pointOffsets) {
      final dotPaint = Paint()
        ..color = ok ? AppColors.primary : AppColors.danger;
      canvas.drawCircle(offset, ok ? 4 : 4.5, dotPaint);
      canvas.drawCircle(
        offset,
        ok ? 2 : 1.5,
        Paint()..color = AppColors.surfaceElevated,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LatencyChartPainter oldDelegate) {
    return oldDelegate.samples != samples;
  }
}
