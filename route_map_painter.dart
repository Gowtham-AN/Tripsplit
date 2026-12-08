import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/route_stop.dart';
import '../../services/destination_guide_service.dart';
import 'editorial_widgets.dart';
import 'google_map_embed_stub.dart'
    if (dart.library.js_interop) 'google_map_embed_web.dart';

/// Topographic schematic route map + optional live Google Maps multi-stop view.
/// Falls back gracefully to the schematic corridor whenever Google Maps is
/// unconfigured, offline, or running in non-web/test environments.
class RouteMapCard extends StatefulWidget {
  final List<RouteStop> stops;
  final String? selectedStopId;
  final ValueChanged<RouteStop>? onSelectStop;

  const RouteMapCard({
    super.key,
    required this.stops,
    this.selectedStopId,
    this.onSelectStop,
  });

  @override
  State<RouteMapCard> createState() => _RouteMapCardState();
}

class _RouteMapCardState extends State<RouteMapCard> {
  bool _showGoogleMap = kIsWeb && AppConfig.hasGoogleMaps;

  @override
  Widget build(BuildContext context) {
    final stops = widget.stops;
    if (stops.isEmpty) {
      return const EmptyStateBox(
        icon: Icons.map_outlined,
        title: 'No route stops yet',
        message: 'Add an origin, intermediate stops, and a destination to preview the route map.',
      );
    }

    final embedUrl = DestinationGuideService.buildGoogleEmbedUrl(stops);
    final canEmbedGoogle = kIsWeb && embedUrl != null;

    return LedgerCard(
      padding: EdgeInsets.zero,
      color: const Color(0xFFFAF8F3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('ROUTE CORRIDOR', style: AppText.labelMicro()),
                    const SizedBox(width: 10),
                    Text(
                      '${stops.length} stops • ${math.max(0, stops.length - 1)} legs',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (canEmbedGoogle)
                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        style: SegmentedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                        segments: const [
                          ButtonSegment(value: true, label: Text('Google Map')),
                          ButtonSegment(value: false, label: Text('Schematic')),
                        ],
                        selected: {_showGoogleMap},
                        onSelectionChanged: (s) => setState(() => _showGoogleMap = s.first),
                      ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                      ),
                      onPressed: () {
                        final link = DestinationGuideService.buildExternalGoogleMapsUrl(stops);
                        Clipboard.setData(ClipboardData(text: link));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Google Maps multi-stop route URL copied')),
                        );
                      },
                      icon: const Icon(Icons.map_outlined, size: 14),
                      label: const Text('Maps Link', style: TextStyle(fontSize: 11.5)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (canEmbedGoogle && _showGoogleMap)
            buildGoogleMapEmbedWidget(embedUrl: embedUrl, height: 260)
          else
            SizedBox(
              height: 220,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final points = _computePositions(constraints.biggest);
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _RouteCanvasPainter(
                            stops: stops,
                            points: points,
                            selectedStopId: widget.selectedStopId,
                          ),
                        ),
                      ),
                      for (int i = 0; i < stops.length; i++)
                        Positioned(
                          left: points[i].dx - 16,
                          top: points[i].dy - 16,
                          child: Tooltip(
                            message: stops[i].name,
                            child: InkWell(
                              onTap: widget.onSelectStop == null
                                  ? null
                                  : () => widget.onSelectStop!(stops[i]),
                              borderRadius: BorderRadius.circular(18),
                              child: SizedBox(
                                width: 32,
                                height: 32,
                                child: Center(
                                  child: _PinDot(
                                    index: i,
                                    total: stops.length,
                                    isSelected: stops[i].id == widget.selectedStopId,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: const BoxDecoration(
              color: AppColors.paper,
              border: Border(top: BorderSide(color: AppColors.border)),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(10)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (int i = 0; i < stops.length; i++) ...[
                    InkWell(
                      onTap: widget.onSelectStop == null
                          ? null
                          : () => widget.onSelectStop!(stops[i]),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: stops[i].id == widget.selectedStopId
                              ? AppColors.terracottaSoft
                              : AppColors.sand,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: stops[i].id == widget.selectedStopId
                                ? AppColors.terracotta
                                : AppColors.border,
                          ),
                        ),
                        child: Text(
                          '${i + 1}. ${stops[i].name}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: stops[i].id == widget.selectedStopId
                                ? AppColors.terracottaDark
                                : AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                    if (i < stops.length - 1) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(
                          stops[i + 1].travelModeFromPrev?.icon ?? Icons.arrow_forward,
                          size: 14,
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Offset> _computePositions(Size size) {
    final stops = widget.stops;
    const padX = 48.0;
    const padY = 40.0;
    final usableW = math.max(80.0, size.width - padX * 2);
    final usableH = math.max(60.0, size.height - padY * 2);

    if (stops.length == 1) {
      return [Offset(size.width / 2, size.height / 2)];
    }

    // Collect coordinates from stop or curated city lookup
    final coords = <(double, double)?>[];
    bool allHaveCoords = true;
    for (final s in stops) {
      final info = DestinationGuideService.getInsight(s.name);
      final lat = s.latitude ?? info.latitude;
      final lon = s.longitude ?? info.longitude;
      if (lat != null && lon != null) {
        coords.add((lat, lon));
      } else {
        allHaveCoords = false;
        coords.add(null);
      }
    }

    if (allHaveCoords) {
      final lats = coords.map((c) => c!.$1).toList();
      final lons = coords.map((c) => c!.$2).toList();
      final minLat = lats.reduce(math.min);
      final maxLat = lats.reduce(math.max);
      final minLon = lons.reduce(math.min);
      final maxLon = lons.reduce(math.max);
      final spanLat = math.max(0.4, maxLat - minLat);
      final spanLon = math.max(0.4, maxLon - minLon);

      return [
        for (final c in coords)
          Offset(
            padX + ((c!.$2 - minLon) / spanLon) * usableW,
            padY + (1.0 - (c.$1 - minLat) / spanLat) * usableH,
          ),
      ];
    }

    // Serpentine editorial fallback when arbitrary custom city names have no coords
    return [
      for (int i = 0; i < stops.length; i++)
        Offset(
          padX + (i / (stops.length - 1)) * usableW,
          padY + (i.isEven ? 0.25 : 0.72) * usableH,
        ),
    ];
  }
}

class _PinDot extends StatelessWidget {
  final int index;
  final int total;
  final bool isSelected;

  const _PinDot({
    required this.index,
    required this.total,
    required this.isSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isEndpoint = index == 0 || index == total - 1;
    final fill = isSelected
        ? AppColors.terracotta
        : (index == 0 ? AppColors.pine : (index == total - 1 ? AppColors.terracotta : AppColors.ink));

    return Container(
      width: isSelected ? 24 : (isEndpoint ? 22 : 18),
      height: isSelected ? 24 : (isEndpoint ? 22 : 18),
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
      alignment: Alignment.center,
      child: Text(
        '${index + 1}',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _RouteCanvasPainter extends CustomPainter {
  final List<RouteStop> stops;
  final List<Offset> points;
  final String? selectedStopId;

  _RouteCanvasPainter({
    required this.stops,
    required this.points,
    this.selectedStopId,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle cartographic grid
    final gridPaint = Paint()
      ..color = const Color(0xFFEBE5D8)
      ..strokeWidth = 1;
    const step = 28.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Leg connectors
    for (int i = 0; i < points.length - 1; i++) {
      final a = points[i];
      final b = points[i + 1];
      final mode = stops[i + 1].travelModeFromPrev ?? TravelMode.car;

      final linePaint = Paint()
        ..color = mode == TravelMode.flight ? AppColors.slateBlue : AppColors.terracotta
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke;

      if (mode == TravelMode.flight || mode == TravelMode.walking) {
        _drawDashedCurve(canvas, a, b, linePaint);
      } else {
        final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2 - 12);
        final path = Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy);
        canvas.drawPath(path, linePaint);
      }
    }

    // Stop labels positioned cleanly without overflowing
    for (int i = 0; i < stops.length; i++) {
      final p = points[i];
      final tp = TextPainter(
        text: TextSpan(
          text: stops[i].name,
          style: TextStyle(
            fontFamily: AppText.uiFont,
            fontSize: 11.5,
            fontWeight: stops[i].id == selectedStopId ? FontWeight.w700 : FontWeight.w600,
            color: AppColors.ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 110);

      final dx = (p.dx - tp.width / 2)
          .clamp(8.0, math.max(8.0, size.width - tp.width - 8))
          .toDouble();
      final placeAbove = p.dy > size.height * 0.65;
      final dy = placeAbove ? p.dy - 18 - tp.height : p.dy + 15;

      final bgRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(dx - 5, dy - 2, tp.width + 10, tp.height + 4),
        const Radius.circular(4),
      );
      canvas.drawRRect(bgRect, Paint()..color = const Color(0xEBF7F5F0));
      tp.paint(canvas, Offset(dx, dy));
    }
  }

  void _drawDashedCurve(Canvas canvas, Offset a, Offset b, Paint paint) {
    final total = (b - a).distance;
    if (total <= 1) return;
    const dash = 6.0;
    const gap = 4.0;
    double progress = 0;
    while (progress < total) {
      final t1 = progress / total;
      final t2 = math.min(1.0, (progress + dash) / total);
      canvas.drawLine(Offset.lerp(a, b, t1)!, Offset.lerp(a, b, t2)!, paint);
      progress += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _RouteCanvasPainter oldDelegate) {
    return oldDelegate.stops != stops || oldDelegate.selectedStopId != selectedStopId;
  }
}
