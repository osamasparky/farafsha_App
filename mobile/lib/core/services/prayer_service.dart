import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:adhan/adhan.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

enum AdhanSoundOption {
  calm('calm', 'تنبيه هادي'),
  makkah('makkah', 'أذان مكة'),
  egypt('egypt', 'أذان مصر'),
  silent('silent', 'صامت');

  final String key;
  final String label;
  const AdhanSoundOption(this.key, this.label);

  static AdhanSoundOption fromKey(String? key) {
    return AdhanSoundOption.values.firstWhere(
      (e) => e.key == key,
      orElse: () => AdhanSoundOption.calm,
    );
  }
}

class PrayerMethodOption {
  final String key;
  final String label;
  final CalculationMethod method;
  const PrayerMethodOption(this.key, this.label, this.method);
}

class CityPreset {
  final String name;
  final double lat;
  final double lng;
  const CityPreset(this.name, this.lat, this.lng);
}

class PrayerEventAlert {
  final String title;
  final String body;
  final bool isAdhan;
  final bool shouldPauseGame;
  const PrayerEventAlert({
    required this.title,
    required this.body,
    required this.isAdhan,
    required this.shouldPauseGame,
  });
}

class PrayerService extends ChangeNotifier {
  static final PrayerService instance = PrayerService._internal();
  PrayerService._internal();

  static const List<PrayerMethodOption> methods = [
    PrayerMethodOption('egyptian', 'الهيئة المصرية العامة للمساحة', CalculationMethod.egyptian),
    PrayerMethodOption('umm_al_qura', 'أم القرى (مكة المكرمة)', CalculationMethod.umm_al_qura),
    PrayerMethodOption('muslim_world_league', 'رابطة العالم الإسلامي', CalculationMethod.muslim_world_league),
    PrayerMethodOption('dubai', 'دبي / الإمارات', CalculationMethod.dubai),
    PrayerMethodOption('kuwait', 'الكويت', CalculationMethod.kuwait),
    PrayerMethodOption('qatar', 'قطر', CalculationMethod.qatar),
    PrayerMethodOption('turkey', 'تركيا (ديانت)', CalculationMethod.turkey),
    PrayerMethodOption('karachi', 'جامعة كراتشي', CalculationMethod.karachi),
    PrayerMethodOption('north_america', 'أمريكا الشمالية (ISNA)', CalculationMethod.north_america),
  ];

  static const List<CityPreset> cityPresets = [
    CityPreset('القاهرة، مصر', 30.0444, 31.2357),
    CityPreset('الإسكندرية، مصر', 31.2001, 29.9187),
    CityPreset('الرياض، السعودية', 24.7136, 46.6753),
    CityPreset('مكة المكرمة، السعودية', 21.4225, 39.8262),
    CityPreset('دبي، الإمارات', 25.2048, 55.2708),
    CityPreset('عمان، الأردن', 31.9454, 35.9284),
    CityPreset('الكويت', 29.3759, 47.9774),
    CityPreset('الدوحة، قطر', 25.2854, 51.5310),
    CityPreset('الرباط، المغرب', 34.0209, -6.8416),
  ];

  final AudioPlayer _audioPlayer = AudioPlayer();
  final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  bool _notificationsReady = false;
  final StreamController<PrayerEventAlert> _alertController =
      StreamController<PrayerEventAlert>.broadcast();
  Stream<PrayerEventAlert> get alertStream => _alertController.stream;

  Timer? _ticker;
  bool _initialized = false;
  bool _isLocating = false;
  bool _hasAutoLocated = false;
  String? _lastTriggeredKey;

  double _latitude = 30.0444;
  double _longitude = 31.2357;
  double? _apiQiblaDirection;
  String _cityName = 'القاهرة، مصر';
  String _accuracyLabel = 'دقة الموقع عالية';
  String _methodKey = 'umm_al_qura';
  bool _isHanafi = false;
  AdhanSoundOption _adhanSound = AdhanSoundOption.calm;
  bool _pauseGameOnAdhan = true;
  bool _preAdhanReminder10Min = true;
  final Map<Prayer, bool> _prayerNotifs = {
    Prayer.fajr: true,
    Prayer.dhuhr: true,
    Prayer.asr: true,
    Prayer.maghrib: true,
    Prayer.isha: false,
  };

  double get latitude => _latitude;
  double get longitude => _longitude;
  String get cityName => _cityName;
  String get accuracyLabel => _accuracyLabel;
  bool get isLocating => _isLocating;
  String get methodKey => _methodKey;
  bool get isHanafi => _isHanafi;
  AdhanSoundOption get adhanSound => _adhanSound;
  bool get pauseGameOnAdhan => _pauseGameOnAdhan;
  bool get preAdhanReminder10Min => _preAdhanReminder10Min;

  PrayerMethodOption get currentMethodOption =>
      methods.firstWhere((m) => m.key == _methodKey, orElse: () => methods.first);

  bool isPrayerNotifyEnabled(Prayer p) => _prayerNotifs[p] ?? false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    final prefs = await SharedPreferences.getInstance();
    _latitude = prefs.getDouble('prayer_lat') ?? 30.0444;
    _longitude = prefs.getDouble('prayer_lng') ?? 31.2357;
    _apiQiblaDirection = prefs.getDouble('prayer_api_qibla');
    _cityName = prefs.getString('prayer_city') ?? 'القاهرة، مصر';
    _accuracyLabel = prefs.getString('prayer_accuracy') ?? 'دقة الموقع عالية';
    _methodKey = prefs.getString('prayer_method') ?? 'umm_al_qura';
    _isHanafi = prefs.getBool('prayer_hanafi') ?? false;
    _adhanSound = AdhanSoundOption.fromKey(prefs.getString('prayer_sound'));
    _pauseGameOnAdhan = prefs.getBool('prayer_pause_game') ?? true;
    _preAdhanReminder10Min = prefs.getBool('prayer_pre_10m') ?? true;

    for (final p in _prayerNotifs.keys.toList()) {
      final saved = prefs.getBool('prayer_notify_${p.name}');
      if (saved != null) {
        _prayerNotifs[p] = saved;
      }
    }

    notifyListeners();
    await _initLocalNotifications();
    await rescheduleAllNotifications();
    _startTicker();
  }

  Future<void> _initLocalNotifications() async {
    if (_notificationsReady) return;
    try {
      tzdata.initializeTimeZones();
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings();
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );
      await _notifications.initialize(initSettings);

      final androidPlugin = _notifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.requestNotificationsPermission();
        await androidPlugin.requestExactAlarmsPermission();
      }
      _notificationsReady = true;
    } catch (e) {
      debugPrint('⚠️ Local notifications init error: $e');
    }
  }

  Future<void> rescheduleAllNotifications() async {
    if (!_notificationsReady) return;
    try {
      await _notifications.cancelAll();
      final now = DateTime.now();

      final soundResource = switch (_adhanSound) {
        AdhanSoundOption.makkah => 'azan_makkah',
        AdhanSoundOption.egypt => 'azan_egypt',
        AdhanSoundOption.calm => 'azan_calm',
        AdhanSoundOption.silent => null,
      };
      final channelId = 'farfasha_adhan_${_adhanSound.key}';
      final channelName = 'أذان فرفشة (${_adhanSound.label})';

      for (int dayOffset = 0; dayOffset < 2; dayOffset++) {
        final date = now.add(Duration(days: dayOffset));
        final times = getTodayPrayerTimes(date);
        final entries = [
          (idBase: 100, prayer: Prayer.fajr, label: 'الفجر', time: times.fajr),
          (idBase: 200, prayer: Prayer.dhuhr, label: 'الظهر', time: times.dhuhr),
          (idBase: 300, prayer: Prayer.asr, label: 'العصر', time: times.asr),
          (idBase: 400, prayer: Prayer.maghrib, label: 'المغرب', time: times.maghrib),
          (idBase: 500, prayer: Prayer.isha, label: 'العشاء', time: times.isha),
        ];

        for (final entry in entries) {
          if (!isPrayerNotifyEnabled(entry.prayer)) continue;

          if (entry.time.isAfter(now)) {
            final tzTime = tz.TZDateTime.fromMillisecondsSinceEpoch(
              tz.UTC,
              entry.time.toUtc().millisecondsSinceEpoch,
            );
            await _notifications.zonedSchedule(
              entry.idBase + dayOffset,
              'حي على الصلاة 🕌',
              'حان الآن موعد أذان ${entry.label} (${formatArabicTime(entry.time)})',
              tzTime,
              NotificationDetails(
                android: AndroidNotificationDetails(
                  channelId,
                  channelName,
                  channelDescription: 'تنبيهات مواقيت الصلاة والأذان',
                  importance: Importance.max,
                  priority: Priority.max,
                  playSound: soundResource != null,
                  sound: soundResource != null
                      ? RawResourceAndroidNotificationSound(soundResource)
                      : null,
                ),
                iOS: DarwinNotificationDetails(
                  presentAlert: true,
                  presentSound: soundResource != null,
                ),
              ),
              androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
            );
          }

          if (_preAdhanReminder10Min) {
            final preTime = entry.time.subtract(const Duration(minutes: 10));
            if (preTime.isAfter(now)) {
              final tzPre = tz.TZDateTime.fromMillisecondsSinceEpoch(
                tz.UTC,
                preTime.toUtc().millisecondsSinceEpoch,
              );
              await _notifications.zonedSchedule(
                entry.idBase + 50 + dayOffset,
                'تنبيه قبل الصلاة ⏰',
                'متبقي 10 دقائق على أذان ${entry.label} — خلّص الدور قبل الأذان!',
                tzPre,
                const NotificationDetails(
                  android: AndroidNotificationDetails(
                    'farfasha_pre_adhan',
                    'تنبيه قبل الأذان',
                    channelDescription: 'تذكير قبل موعد الصلاة بـ 10 دقائق',
                    importance: Importance.high,
                    priority: Priority.high,
                  ),
                  iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
                ),
                androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
                uiLocalNotificationDateInterpretation:
                    UILocalNotificationDateInterpretation.absoluteTime,
              );
            }
          }
        }
      }
    } catch (e) {
      debugPrint('⚠️ Schedule prayer notifications error: $e');
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 25), (_) {
      _checkPrayerAlerts();
      notifyListeners();
    });
  }

  PrayerTimes getTodayPrayerTimes([DateTime? date]) {
    final coords = Coordinates(_latitude, _longitude);
    final params = currentMethodOption.method.getParameters();
    params.madhab = _isHanafi ? Madhab.hanafi : Madhab.shafi;
    final target = date ?? DateTime.now();
    return PrayerTimes(coords, DateComponents.from(target), params);
  }

  double get qiblaDirection {
    if (_apiQiblaDirection != null) return _apiQiblaDirection!;
    final coords = Coordinates(_latitude, _longitude);
    return Qibla(coords).direction;
  }

  Future<void> ensureLocationInitialized() async {
    if (_hasAutoLocated) return;
    _hasAutoLocated = true;
    await detectLocationFromGps();
    await fetchApiQiblaDirection();
  }

  Future<void> fetchApiQiblaDirection() async {
    try {
      final uri = Uri.parse('https://api.aladhan.com/v1/qibla/$_latitude/$_longitude');
      final res = await http.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final dir = (body['data']?['direction'] as num?)?.toDouble();
        if (dir != null) {
          _apiQiblaDirection = dir;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setDouble('prayer_api_qibla', dir);
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('⚠️ Qibla API fallback to local calculation: $e');
    }
  }

  double get distanceToMakkahKm {
    const makkahLat = 21.4225;
    const makkahLng = 39.8262;
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(makkahLat - _latitude);
    final dLon = _degToRad(makkahLng - _longitude);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(_latitude)) *
            math.cos(_degToRad(makkahLat)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  double _degToRad(double deg) => deg * math.pi / 180.0;

  ({Prayer prayer, String label, DateTime time}) getNextPrayerInfo() {
    final now = DateTime.now();
    final today = getTodayPrayerTimes(now);
    final candidates = [
      (prayer: Prayer.fajr, label: 'الفجر', time: today.fajr),
      (prayer: Prayer.dhuhr, label: 'الظهر', time: today.dhuhr),
      (prayer: Prayer.asr, label: 'العصر', time: today.asr),
      (prayer: Prayer.maghrib, label: 'المغرب', time: today.maghrib),
      (prayer: Prayer.isha, label: 'العشاء', time: today.isha),
    ];

    for (final c in candidates) {
      if (c.time.isAfter(now)) {
        return c;
      }
    }

    final tomorrow = getTodayPrayerTimes(now.add(const Duration(days: 1)));
    return (prayer: Prayer.fajr, label: 'الفجر', time: tomorrow.fajr);
  }

  String formatArabicTime(DateTime dt) {
    final hour24 = dt.hour;
    final minute = dt.minute.toString().padLeft(2, '0');
    final isPm = hour24 >= 12;
    final hour12 = hour24 == 0 ? 12 : (hour24 > 12 ? hour24 - 12 : hour24);
    return '$hour12:$minute ${isPm ? 'م' : 'ص'}';
  }

  String formatRemainingCountdown(DateTime target) {
    final diff = target.difference(DateTime.now());
    if (diff.isNegative) return 'الآن';
    final hours = diff.inHours;
    final minutes = diff.inMinutes % 60;
    if (hours > 0 && minutes > 0) {
      return 'فاضل $hours ساعة و $minutes دقيقة';
    } else if (hours > 0) {
      return 'فاضل $hours ساعة';
    } else if (minutes > 0) {
      return 'فاضل $minutes دقيقة';
    }
    return 'أقل من دقيقة';
  }

  Future<bool> detectLocationFromGps() async {
    _isLocating = true;
    notifyListeners();
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _isLocating = false;
        notifyListeners();
        return false;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _isLocating = false;
        notifyListeners();
        return false;
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );

      String resolvedCity = _cityName;
      try {
        final placemarks = await placemarkFromCoordinates(pos.latitude, pos.longitude);
        if (placemarks.isNotEmpty) {
          final p = placemarks.first;
          final locality = p.locality?.isNotEmpty == true
              ? p.locality!
              : (p.administrativeArea ?? '');
          final country = p.country ?? '';
          final combined = [locality, country].where((s) => s.isNotEmpty).join('، ');
          if (combined.isNotEmpty) resolvedCity = combined;
        }
      } catch (_) {}

      final accLabel = pos.accuracy <= 50 ? 'دقة الموقع عالية' : 'دقة الموقع متوسطة';
      await setManualLocation(
        lat: pos.latitude,
        lng: pos.longitude,
        city: resolvedCity,
        accuracyLabel: accLabel,
      );
      _isLocating = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('⚠️ GPS location error: $e');
      _isLocating = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> setManualLocation({
    required double lat,
    required double lng,
    required String city,
    String accuracyLabel = 'موقع محدد يدوياً',
  }) async {
    _latitude = lat;
    _longitude = lng;
    _apiQiblaDirection = null;
    _cityName = city;
    _accuracyLabel = accuracyLabel;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('prayer_lat', lat);
    await prefs.setDouble('prayer_lng', lng);
    await prefs.remove('prayer_api_qibla');
    await prefs.setString('prayer_city', city);
    await prefs.setString('prayer_accuracy', accuracyLabel);
    notifyListeners();
    unawaited(fetchApiQiblaDirection());
    unawaited(rescheduleAllNotifications());
  }

  Future<void> setCalculationMethod(String key) async {
    _methodKey = key;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('prayer_method', key);
    notifyListeners();
    unawaited(rescheduleAllNotifications());
  }

  Future<void> setHanafiMadhab(bool hanafi) async {
    _isHanafi = hanafi;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('prayer_hanafi', hanafi);
    notifyListeners();
    unawaited(rescheduleAllNotifications());
  }

  Future<void> setAdhanSound(AdhanSoundOption option) async {
    _adhanSound = option;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('prayer_sound', option.key);
    notifyListeners();
    unawaited(rescheduleAllNotifications());
  }

  Future<void> setPauseGameOnAdhan(bool value) async {
    _pauseGameOnAdhan = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('prayer_pause_game', value);
    notifyListeners();
  }

  Future<void> setPreAdhanReminder10Min(bool value) async {
    _preAdhanReminder10Min = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('prayer_pre_10m', value);
    notifyListeners();
    unawaited(rescheduleAllNotifications());
  }

  Future<void> togglePrayerNotify(Prayer prayer) async {
    final next = !(_prayerNotifs[prayer] ?? false);
    _prayerNotifs[prayer] = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('prayer_notify_${prayer.name}', next);
    notifyListeners();
    unawaited(rescheduleAllNotifications());
  }

  Future<void> playAdhanPreview([AdhanSoundOption? overrideOption]) async {
    final option = overrideOption ?? _adhanSound;
    await _audioPlayer.stop();
    if (option == AdhanSoundOption.silent) return;

    try {
      if (option == AdhanSoundOption.calm) {
        await _audioPlayer.play(AssetSource('audio/win.wav'));
      } else if (option == AdhanSoundOption.makkah) {
        await _audioPlayer.play(AssetSource('audio/azan_makkah.mp3'));
      } else if (option == AdhanSoundOption.egypt) {
        await _audioPlayer.play(AssetSource('audio/azan_egypt.mp3'));
      }
    } catch (_) {
      // Fallback offline tone
      try {
        await _audioPlayer.play(AssetSource('audio/win.wav'));
      } catch (_) {}
    }
  }

  Future<void> stopAdhanAudio() async {
    await _audioPlayer.stop();
  }

  void _checkPrayerAlerts() {
    final now = DateTime.now();
    final today = getTodayPrayerTimes(now);
    final entries = [
      (prayer: Prayer.fajr, label: 'الفجر', time: today.fajr),
      (prayer: Prayer.dhuhr, label: 'الظهر', time: today.dhuhr),
      (prayer: Prayer.asr, label: 'العصر', time: today.asr),
      (prayer: Prayer.maghrib, label: 'المغرب', time: today.maghrib),
      (prayer: Prayer.isha, label: 'العشاء', time: today.isha),
    ];

    for (final item in entries) {
      if (!isPrayerNotifyEnabled(item.prayer)) continue;
      final dateKey = '${now.year}-${now.month}-${now.day}-${item.prayer.name}';
      final diffSeconds = now.difference(item.time).inSeconds;

      // Adhan time window (within 0..55 seconds after adhan)
      if (diffSeconds >= 0 && diffSeconds < 55) {
        final key = 'adhan:$dateKey';
        if (_lastTriggeredKey != key) {
          _lastTriggeredKey = key;
          playAdhanPreview();
          _alertController.add(PrayerEventAlert(
            title: 'حي على الصلاة 🕌',
            body: 'حان الآن موعد أذان ${item.label} (${formatArabicTime(item.time)})',
            isAdhan: true,
            shouldPauseGame: _pauseGameOnAdhan,
          ));
        }
      }

      // 10-minute pre-adhan reminder
      if (_preAdhanReminder10Min) {
        final preTarget = item.time.subtract(const Duration(minutes: 10));
        final preDiff = now.difference(preTarget).inSeconds;
        if (preDiff >= 0 && preDiff < 55) {
          final key = 'pre10:$dateKey';
          if (_lastTriggeredKey != key) {
            _lastTriggeredKey = key;
            _alertController.add(PrayerEventAlert(
              title: 'تنبيه قبل الصلاة ⏰',
              body: 'متبقي 10 دقائق على أذان ${item.label} — خلّص الدور قبل الأذان!',
              isAdhan: false,
              shouldPauseGame: false,
            ));
          }
        }
      }
    }
  }
}
