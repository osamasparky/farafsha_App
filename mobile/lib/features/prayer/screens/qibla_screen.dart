import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/prayer_service.dart';
import '../../../core/theme/lamma_theme.dart';
import '../../../core/widgets/lamma_scaffold.dart';

class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  final PrayerService _prayer = PrayerService.instance;
  StreamSubscription<CompassEvent>? _compassSub;
  double _deviceHeading = 128.0; // Fallback / simulated heading if no magnetometer

  @override
  void initState() {
    super.initState();
    _prayer.init().then((_) => _prayer.ensureLocationInitialized());
    _prayer.addListener(_onPrayerChanged);
    _compassSub = FlutterCompass.events?.listen((event) {
      if (event.heading != null && mounted) {
        setState(() {
          _deviceHeading = (event.heading! % 360 + 360) % 360;
        });
      }
    });
  }

  @override
  void dispose() {
    _compassSub?.cancel();
    _prayer.removeListener(_onPrayerChanged);
    super.dispose();
  }

  void _onPrayerChanged() {
    if (mounted) setState(() {});
  }

  String _headingCardinal(double deg) {
    if (deg >= 337.5 || deg < 22.5) return 'شمال';
    if (deg < 67.5) return 'شمال شرق';
    if (deg < 112.5) return 'شرق';
    if (deg < 157.5) return 'جنوب شرق';
    if (deg < 202.5) return 'جنوب';
    if (deg < 247.5) return 'جنوب غرب';
    if (deg < 292.5) return 'غرب';
    return 'شمال غرب';
  }

  @override
  Widget build(BuildContext context) {
    final qiblaAngle = _prayer.qiblaDirection;
    final delta = ((qiblaAngle - _deviceHeading + 540) % 360) - 180;
    final absDelta = delta.abs().round();
    final isAligned = absDelta <= 3;

    final guidanceText = isAligned
        ? 'أنت في اتجاه القبلة ✅'
        : (delta > 0 ? 'لف $absDelta° ناحية اليمين' : 'لف $absDelta° ناحية الشمال');

    final distanceKm = _prayer.distanceToMakkahKm.round();

    return LammaScaffold(
      showBokeh: false,
      body: SafeArea(
        child: Column(
          children: [
            // الهيدر
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white),
                    onPressed: () => context.canPop() ? context.pop() : context.go('/prayer-times'),
                  ),
                  Expanded(
                    child: Text(
                      'اتجاه القبلة',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.cairo(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => context.push('/prayer-times'),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.access_time_rounded, color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),

            // شارة الموقع
            GestureDetector(
              onTap: () => _prayer.detectLocationFromGps(),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.location_on_outlined, color: Colors.white70, size: 15),
                    const SizedBox(width: 5),
                    Text(
                      '${_prayer.cityName} • ${_prayer.accuracyLabel}',
                      style: GoogleFonts.cairo(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // شارة التوجيه
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              decoration: BoxDecoration(
                color: isAligned
                    ? const Color(0xFF35B88E).withValues(alpha: 0.22)
                    : Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: isAligned ? const Color(0xFF35B88E) : Colors.white12,
                ),
              ),
              child: Text(
                guidanceText,
                style: GoogleFonts.cairo(
                  color: isAligned ? const Color(0xFF6EF3C5) : Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),

            const SizedBox(height: 16),

            // البوصلة التفاعلية
            Expanded(
              child: Center(
                child: SizedBox(
                  width: 270,
                  height: 270,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // القرص الدوار مع اتجاه الموبايل
                      Transform.rotate(
                        angle: -_deviceHeading * math.pi / 180.0,
                        child: CustomPaint(
                          size: const Size(260, 260),
                          painter: _CompassDialPainter(),
                        ),
                      ),
                      // مؤشر الكعبة باتجاه القبلة النسبي
                      Transform.rotate(
                        angle: (qiblaAngle - _deviceHeading) * math.pi / 180.0,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 34,
                              height: 30,
                              decoration: BoxDecoration(
                                color: const Color(0xFF1A1423),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: LammaColors.gold500, width: 2.5),
                              ),
                              child: Column(
                                children: [
                                  const SizedBox(height: 5),
                                  Container(height: 4, color: LammaColors.gold500),
                                ],
                              ),
                            ),
                            Container(
                              width: 4,
                              height: 68,
                              color: LammaColors.gold500,
                            ),
                            Container(
                              width: 18,
                              height: 18,
                              decoration: const BoxDecoration(
                                color: LammaColors.gold500,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(height: 98),
                          ],
                        ),
                      ),
                      // سهم علوي ثابت يشير لأعلى الموبايل
                      const Positioned(
                        top: 0,
                        child: Icon(Icons.arrow_drop_down_rounded, color: Colors.white, size: 30),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // 3 بطاقات إحصائية
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _buildStatBox(
                    label: 'المسافة لمكة',
                    value: '$distanceKm',
                    sub: 'كم تقريباً',
                    valueColor: Colors.white,
                  ),
                  const SizedBox(width: 8),
                  _buildStatBox(
                    label: 'اتجاه موبايلك',
                    value: '${_deviceHeading.round()}°',
                    sub: _headingCardinal(_deviceHeading),
                    valueColor: Colors.white,
                  ),
                  const SizedBox(width: 8),
                  _buildStatBox(
                    label: 'زاوية القبلة',
                    value: '${qiblaAngle.round()}°',
                    sub: 'من الشمال',
                    valueColor: LammaColors.gold500,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // نصيحة المعايرة
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: LammaColors.gold500.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: LammaColors.gold500.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.waves_rounded, color: LammaColors.gold500, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'لو الاتجاه مش ثابت، حرّك الموبايل على شكل رقم 8 عشان البوصلة تتظبط، وابعد عن أي حاجة معدن.',
                      style: GoogleFonts.cairo(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // أزرار التجربة اليدوية
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white24),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                      ),
                      onPressed: () => setState(() => _deviceHeading = (_deviceHeading + 15) % 360),
                      child: Text('لف يمين (تجربة)', style: GoogleFonts.cairo(fontWeight: FontWeight.w800, fontSize: 13)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white24),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                      ),
                      onPressed: () => setState(() => _deviceHeading = (_deviceHeading - 15 + 360) % 360),
                      child: Text('لف شمال (تجربة)', style: GoogleFonts.cairo(fontWeight: FontWeight.w800, fontSize: 13)),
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

  Widget _buildStatBox({
    required String label,
    required String value,
    required String sub,
    required Color valueColor,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          children: [
            Text(label, style: GoogleFonts.cairo(color: Colors.white60, fontSize: 11, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(value, style: GoogleFonts.cairo(color: valueColor, fontSize: 20, fontWeight: FontWeight.w900)),
            Text(sub, style: GoogleFonts.cairo(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _CompassDialPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final bgPaint = Paint()
      ..color = const Color(0xFF28194A).withValues(alpha: 0.75)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius, bgPaint);

    final ringPaint = Paint()
      ..color = const Color(0xFFFFD27A).withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(center, radius - 4, ringPaint);

    final tickPaint = Paint()
      ..color = Colors.white54
      ..strokeWidth = 1.5;
    final majorTickPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.2;

    for (int i = 0; i < 36; i++) {
      final angle = i * 10 * math.pi / 180;
      final isMajor = i % 3 == 0;
      final inner = radius - (isMajor ? 22 : 14);
      final outer = radius - 8;
      canvas.drawLine(
        Offset(center.dx + inner * math.sin(angle), center.dy - inner * math.cos(angle)),
        Offset(center.dx + outer * math.sin(angle), center.dy - outer * math.cos(angle)),
        isMajor ? majorTickPaint : tickPaint,
      );
    }

    // رسم مؤشر البوصلة للشمال (0°) بدلاً من حرف الشين
    final northR = radius - 42;
    final northCenter = Offset(center.dx, center.dy - northR);
    final northArrow = Path()
      ..moveTo(northCenter.dx, northCenter.dy - 12)
      ..lineTo(northCenter.dx + 8, northCenter.dy + 6)
      ..lineTo(northCenter.dx, northCenter.dy + 2)
      ..lineTo(northCenter.dx - 8, northCenter.dy + 6)
      ..close();
    canvas.drawPath(
      northArrow,
      Paint()
        ..color = const Color(0xFFFF5263)
        ..style = PaintingStyle.fill,
    );

    final cardinals = [
      (label: 'ق', angle: 90.0, color: Colors.white70),
      (label: 'ج', angle: 180.0, color: Colors.white70),
      (label: 'غ', angle: 270.0, color: Colors.white70),
    ];

    for (final c in cardinals) {
      final rad = c.angle * math.pi / 180;
      final r = radius - 42;
      final pos = Offset(center.dx + r * math.sin(rad), center.dy - r * math.cos(rad));
      final tp = TextPainter(
        text: TextSpan(
          text: c.label,
          style: TextStyle(color: c.color, fontSize: 18, fontWeight: FontWeight.w900),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
