import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/terreno.dart';
import '../theme/agrovida_theme.dart';

/// A north-up preview of the parcel's saved boundary, without a map background.
class ParcelShapeThumbnail extends StatelessWidget {
  const ParcelShapeThumbnail({super.key, required this.points, this.size = 48})
    : assert(size > 0 && size < double.infinity);

  final List<PuntoBorde> points;
  final double size;

  @override
  Widget build(BuildContext context) {
    final boundary = _projectBoundary(points);

    return Semantics(
      image: true,
      label: boundary == null
          ? 'Parcela sin contorno disponible'
          : 'Contorno de la parcela',
      child: ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          padding: EdgeInsets.all(math.min(7, size * 0.15)),
          decoration: BoxDecoration(
            color: AgroVidaColors.lightGreen,
            borderRadius: BorderRadius.circular(9),
          ),
          child: boundary == null
              ? Icon(
                  Icons.map_outlined,
                  color: AgroVidaColors.muted,
                  size: size * 0.5,
                )
              : CustomPaint(painter: _ParcelShapePainter(boundary)),
        ),
      ),
    );
  }
}

List<Offset>? _projectBoundary(List<PuntoBorde> points) {
  if (points.length < 3 ||
      points.any(
        (point) =>
            !point.latitud.isFinite ||
            !point.longitud.isFinite ||
            point.latitud.abs() > 90 ||
            point.longitud.abs() > 180,
      )) {
    return null;
  }

  final latitude =
      points.fold<double>(0, (sum, point) => sum + point.latitud) /
      points.length;
  final longitudeScale = math.cos(latitude * math.pi / 180);
  final origin = points.first;
  final projected = points
      .map((point) {
        var longitude = point.longitud - origin.longitud;
        longitude -= (longitude / 360).round() * 360;
        return Offset(
          longitude * longitudeScale,
          origin.latitud - point.latitud,
        );
      })
      .toList(growable: false);

  var left = double.infinity;
  var top = double.infinity;
  var right = double.negativeInfinity;
  var bottom = double.negativeInfinity;
  for (final point in projected) {
    left = math.min(left, point.dx);
    top = math.min(top, point.dy);
    right = math.max(right, point.dx);
    bottom = math.max(bottom, point.dy);
  }

  final extent = math.max(right - left, bottom - top);
  if (extent <= 0 || !extent.isFinite) return null;

  // Normalize both axes by the same amount to preserve the parcel's shape.
  final normalized = projected
      .map(
        (point) =>
            Offset((point.dx - left) / extent, (point.dy - top) / extent),
      )
      .toList(growable: false);
  var twiceArea = 0.0;
  for (var i = 0; i < normalized.length; i++) {
    final point = normalized[i];
    final next = normalized[(i + 1) % normalized.length];
    twiceArea += point.dx * next.dy - next.dx * point.dy;
  }
  if (twiceArea.abs() <= 1e-10) return null;

  return List.unmodifiable(normalized);
}

class _ParcelShapePainter extends CustomPainter {
  const _ParcelShapePainter(this.boundary);

  final List<Offset> boundary;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 2.0;
    final available = math.min(size.width, size.height) - strokeWidth;
    if (available <= 0) return;

    final width = boundary.fold<double>(0, (value, p) => math.max(value, p.dx));
    final height = boundary.fold<double>(
      0,
      (value, p) => math.max(value, p.dy),
    );
    final origin = Offset(
      (size.width - width * available) / 2,
      (size.height - height * available) / 2,
    );
    final path = Path();
    for (var i = 0; i < boundary.length; i++) {
      final point = origin + boundary[i] * available;
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = AgroVidaColors.success.withValues(alpha: 0.23)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = AgroVidaColors.success
        ..strokeWidth = strokeWidth
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _ParcelShapePainter oldDelegate) {
    if (oldDelegate.boundary.length != boundary.length) return true;
    for (var i = 0; i < boundary.length; i++) {
      if (oldDelegate.boundary[i] != boundary[i]) return true;
    }
    return false;
  }
}
