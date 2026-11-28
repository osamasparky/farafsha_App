import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/prayer_service.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/lamma_theme.dart';
import '../../../core/widgets/lamma_scaffold.dart';

class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key});

  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen> {
  final PrayerService _prayer = PrayerService.instance;

  @override
  void initState() {
    super.initState();
    _prayer.init().then((_) => _prayer.ensureLocationInitialized());
    _prayer.addListener(_onPrayerChanged);
  }

  @override
  void dispose() {
    _prayer.removeListener(_onPrayerChanged);
    super.dispose();
  }

  void _onPrayerChanged() {
    if (mounted) setState(() {});
  }

  void _showMethodPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Color(0xFF1D0E38),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: Color(0xFFB98AFF), width: 2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'طريقة الحساب',
              style: GoogleFonts.cairo(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: PrayerService.methods.map((m) {
                  final active = m.key == _prayer.methodKey;
                  return ListTile(
                    title: Text(
                      m.label,
                      style: GoogleFonts.cairo(
                        color: active ? LammaColors.gold500 : Colors.white,
                        fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    trailing: active ? const Icon(Icons.check_circle_rounded, color: LammaColors.gold500) : null,
                    onTap: () async {
                      await _prayer.setCalculationMethod(m.key);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSoundPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Color(0xFF1D0E38),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: Color(0xFFB98AFF), width: 2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'صوت الأذان والتنبيه',
              style: GoogleFonts.cairo(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            ...AdhanSoundOption.values.map((opt) {
              final active = opt == _prayer.adhanSound;
              return ListTile(
                title: Text(
                  opt.label,
                  style: GoogleFonts.cairo(
                    color: active ? LammaColors.gold500 : Colors.white,
                    fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (opt != AdhanSoundOption.silent)
                      IconButton(
                        icon: const Icon(Icons.volume_up_rounded, color: Color(0xFFB98AFF)),
                        onPressed: () => _prayer.playAdhanPreview(opt),
                      ),
                    if (active) const Icon(Icons.check_circle_rounded, color: LammaColors.gold500),
                  ],
                ),
                onTap: () async {
                  await _prayer.setAdhanSound(opt);
                  await _prayer.playAdhanPreview(opt);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  void _showLocationPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Color(0xFF1D0E38),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: Color(0xFFB98AFF), width: 2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'تحديد الموقع',
              style: GoogleFonts.cairo(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.my_location_rounded, color: LammaColors.gold500),
              title: Text(
                'تحديد تلقائي عبر GPS',
                style: GoogleFonts.cairo(color: LammaColors.gold300, fontWeight: FontWeight.w900, fontSize: 14),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                final ok = await _prayer.detectLocationFromGps();
                if (mounted && !ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('تعذر الوصول للـ GPS، يمكنك اختيار المدينة يدوياً', style: GoogleFonts.cairo()),
                      backgroundColor: Colors.orangeAccent,
                    ),
                  );
                }
              },
            ),
            const Divider(color: Colors.white12),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: PrayerService.cityPresets.map((city) {
                  final active = city.name == _prayer.cityName;
                  return ListTile(
                    title: Text(
                      city.name,
                      style: GoogleFonts.cairo(
                        color: active ? LammaColors.gold500 : Colors.white,
                        fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    trailing: active ? const Icon(Icons.check_circle_rounded, color: LammaColors.gold500) : null,
                    onTap: () async {
                      await _prayer.setManualLocation(
                        lat: city.lat,
                        lng: city.lng,
                        city: city.name,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final times = _prayer.getTodayPrayerTimes();
    final next = _prayer.getNextPrayerInfo();
    final cityShort = _prayer.cityName.split('،').first;

    final rows = [
      (prayer: Prayer.fajr, label: 'الفجر', time: times.fajr, canNotify: true),
      (prayer: Prayer.sunrise, label: 'الشروق', time: times.sunrise, canNotify: false),
      (prayer: Prayer.dhuhr, label: 'الظهر', time: times.dhuhr, canNotify: true),
      (prayer: Prayer.asr, label: 'العصر', time: times.asr, canNotify: true),
      (prayer: Prayer.maghrib, label: 'المغرب', time: times.maghrib, canNotify: true),
      (prayer: Prayer.isha, label: 'العشاء', time: times.isha, canNotify: true),
    ];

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
                    onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
                  ),
                  Expanded(
                    child: Text(
                      'مواقيت الصلاة',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.cairo(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      SoundService.instance.playClick();
                      context.push('/qibla');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.explore_outlined, color: Colors.white, size: 16),
                          const SizedBox(width: 5),
                          Text('القبلة', style: GoogleFonts.cairo(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                children: [
                  // كارت الصلاة الجاية
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF6B2AD6), Color(0xFF42188E)],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFB98AFF).withValues(alpha: 0.6), width: 1.5),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.mosque_rounded, color: LammaColors.gold500, size: 28),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'الصلاة الجاية',
                                style: GoogleFonts.cairo(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                '${next.label}  ${_prayer.formatArabicTime(next.time)}',
                                style: GoogleFonts.cairo(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
                              ),
                              Text(
                                '${_prayer.formatRemainingCountdown(next.time)} • $cityShort',
                                style: GoogleFonts.cairo(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // قائمة الصلوات
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      children: List.generate(rows.length, (idx) {
                        final r = rows[idx];
                        final isNext = r.prayer == next.prayer;
                        final isNotified = _prayer.isPrayerNotifyEnabled(r.prayer);

                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: isNext ? LammaColors.gold500.withValues(alpha: 0.14) : Colors.transparent,
                            border: idx < rows.length - 1
                                ? const Border(bottom: BorderSide(color: Colors.white10))
                                : null,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  r.label,
                                  style: GoogleFonts.cairo(
                                    color: isNext ? LammaColors.gold500 : (r.canNotify ? Colors.white : Colors.white54),
                                    fontSize: 15,
                                    fontWeight: isNext ? FontWeight.w900 : FontWeight.w800,
                                  ),
                                ),
                              ),
                              Text(
                                _prayer.formatArabicTime(r.time),
                                style: GoogleFonts.cairo(
                                  color: isNext ? LammaColors.gold500 : Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 12),
                              if (r.canNotify)
                                GestureDetector(
                                  onTap: () {
                                    SettingsService.instance.triggerHaptic();
                                    _prayer.togglePrayerNotify(r.prayer);
                                  },
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: isNotified
                                          ? const Color(0xFF4B258A)
                                          : Colors.white.withValues(alpha: 0.06),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      isNotified ? Icons.notifications_active_rounded : Icons.notifications_off_outlined,
                                      color: isNotified ? Colors.white : Colors.white38,
                                      size: 18,
                                    ),
                                  ),
                                )
                              else
                                const SizedBox(width: 34),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // إعدادات الحساب والصوت
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          onTap: _showMethodPicker,
                          title: Text('طريقة الحساب', style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                          subtitle: Text(_prayer.currentMethodOption.label, style: GoogleFonts.cairo(color: LammaColors.gold300, fontSize: 12, fontWeight: FontWeight.w700)),
                          trailing: const Icon(Icons.chevron_left_rounded, color: Colors.white54),
                        ),
                        const Divider(color: Colors.white10, height: 1),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('العصر', style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: Colors.black26,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  children: [
                                    _buildMadhabChip('الجمهور', !_prayer.isHanafi, () => _prayer.setHanafiMadhab(false)),
                                    _buildMadhabChip('الحنفي', _prayer.isHanafi, () => _prayer.setHanafiMadhab(true)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Divider(color: Colors.white10, height: 1),
                        ListTile(
                          onTap: _showSoundPicker,
                          title: Text('صوت الأذان', style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                          subtitle: Text(_prayer.adhanSound.label, style: GoogleFonts.cairo(color: LammaColors.gold300, fontSize: 12, fontWeight: FontWeight.w700)),
                          trailing: const Icon(Icons.chevron_left_rounded, color: Colors.white54),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // إعدادات التوقف والتنبيه أثناء اللعب
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      children: [
                        SwitchListTile(
                          value: _prayer.pauseGameOnAdhan,
                          activeColor: Colors.white,
                          activeTrackColor: const Color(0xFF8138E8),
                          onChanged: _prayer.setPauseGameOnAdhan,
                          title: Text('وقّف اللعب وقت الأذان', style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                          subtitle: Text(
                            'تظهر رسالة «حي على الصلاة» وتتوقف الجولة لكل اللاعبين',
                            style: GoogleFonts.cairo(color: Colors.white54, fontSize: 11),
                          ),
                        ),
                        const Divider(color: Colors.white10, height: 1),
                        SwitchListTile(
                          value: _prayer.preAdhanReminder10Min,
                          activeColor: Colors.white,
                          activeTrackColor: const Color(0xFF8138E8),
                          onChanged: _prayer.setPreAdhanReminder10Min,
                          title: Text('نبّهني قبل الصلاة بـ 10 دقايق', style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                          subtitle: Text(
                            'عشان تخلّص الدور قبل الأذان',
                            style: GoogleFonts.cairo(color: Colors.white54, fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  GestureDetector(
                    onTap: _showLocationPicker,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Text(
                        'المواقيت بتتحسب على الموبايل من موقعك (${_prayer.cityName})، وتقدر تغيّر الموقع يدوي',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.cairo(
                          color: Colors.white54,
                          fontSize: 11,
                          decoration: TextDecoration.underline,
                        ),
                      ),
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

  Widget _buildMadhabChip(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFA35BFF) : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: GoogleFonts.cairo(
            color: active ? Colors.white : Colors.white60,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
