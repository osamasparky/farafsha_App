import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/network/api_service.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/lamma_theme.dart';
import '../../../core/widgets/game_button.dart';
import '../../../core/widgets/guest_locked_modal.dart';
import '../../../core/widgets/lamma_scaffold.dart';

class GameSetupScreen extends StatefulWidget {
  final String gameId;
  final Map<String, dynamic>? initialGameData;

  const GameSetupScreen({
    super.key,
    required this.gameId,
    this.initialGameData,
  });

  @override
  State<GameSetupScreen> createState() => _GameSetupScreenState();
}

class _GameSetupScreenState extends State<GameSetupScreen> {
  int _playersCount = 4;
  int _roundsCount = 10;
  int _turnSeconds = 20;
  String _difficulty = 'متوسط';
  bool _isCreatingRoom = false;
  Map<String, dynamic>? _game;

  @override
  void initState() {
    super.initState();
    _game = widget.initialGameData;
    _loadGameDetails();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!AuthService.instance.isGameUnlocked(widget.gameId)) {
        if (mounted) {
          context.pop();
          GuestLockedModal.show(context, gameTitle: _title);
        }
      }
    });
  }

  Future<void> _loadGameDetails() async {
    if (_game == null || _game!['cover_image_url'] == null) {
      final data = await ApiService.instance.getGameBySlug(widget.gameId);
      if (mounted && data != null) {
        setState(() {
          _game = data;
        });
      }
    }
  }

  String get _title {
    final apiName = _game?['name']?.toString().trim();
    if (apiName != null && apiName.isNotEmpty) return apiName;
    switch (widget.gameId) {
      case 'amthal-shaabiya':
        return 'أمثال شعبية 📜';
      case 'famous-quotes':
        return 'جمل مشهورة 🎬';
      case 'who-am-i':
        return 'مين أنا؟ 🎭';
      case 'autobus-complete':
        return 'أتوبيس كومبليت 🚌';
      case 'forbidden-words':
      case 'taboo-words':
      case 'taboo':
        return 'ممنوع تقول 🚫';
      case 'two-truths-and-lie':
        return 'حقيقتان وكذبة 🤥';
      case 'speed-trivia':
        return 'سؤال على السريع ⚡';
      case 'acting-drawing':
      case 'drawing':
        return 'تمثيل ورسم 🎨';
      case 'guess-song':
        return 'خمن الأغنية 🎵';
      default:
        return 'إعداد اللعبة';
    }
  }

  String get _subtitle {
    final apiSub = _game?['subtitle']?.toString().trim();
    if (apiSub != null && apiSub.isNotEmpty) return apiSub;
    switch (widget.gameId) {
      case 'amthal-shaabiya':
        return 'كمّل المثل الشعبي المصري الأصيل قبل انتهاء الوقت!';
      case 'famous-quotes':
        return 'اعرف الفيلم أو المسرحية من أشهر الإيفيهات والجمل!';
      case 'who-am-i':
        return 'خمّن الشخصية أو الشيء من التلميحات وأسئلة نعم ولا!';
      case 'autobus-complete':
        return 'أسرع واحد يكتب ولد وبنت وجماد ونبات وحيوان وبلاد!';
      case 'forbidden-words':
      case 'taboo-words':
      case 'taboo':
        return 'اشرح الكلمة لفريقك من غير ما تنطق الكلمات الممنوعة!';
      case 'two-truths-and-lie':
        return 'اكشف الكذبة وسط الحقيقتين واختبر ذكاء صحابك!';
      case 'speed-trivia':
        return 'أسئلة سريعة ومتنوعة في كل المجالات — السرعة بتفرق!';
      default:
        return 'جهّز القعدة واضبط الجولات والوقت وابدأ اللعب!';
    }
  }

  String _getDefaultAssetForSlug(String slug) {
    switch (slug) {
      case 'amthal-shaabiya':
        return 'assets/images/proverb.webp';
      case 'famous-quotes':
        return 'assets/images/popcorn.webp';
      case 'autobus-complete':
        return 'assets/images/proverb.webp';
      case 'who-am-i':
      case 'acting-drawing':
      case 'drawing':
        return 'assets/images/ic-mask.webp';
      case 'forbidden-words':
      case 'taboo-words':
      case 'taboo':
        return 'assets/images/ic-a.webp';
      case 'speed-trivia':
        return 'assets/images/ic-bulb.webp';
      case 'two-truths-and-lie':
        return 'assets/images/ic-dice.webp';
      case 'guess-song':
        return 'assets/images/ic-music.webp';
      default:
        return 'assets/images/proverb.webp';
    }
  }

  String get _targetRoute {
    switch (widget.gameId) {
      case 'famous-quotes':
        return '/game/quotes';
      case 'autobus-complete':
        return '/game/autobus-complete';
      case 'forbidden-words':
      case 'taboo-words':
      case 'taboo':
        return '/game/taboo';
      case 'drawing':
      case 'acting-drawing':
        return '/game/draw';
      default:
        return '/game/amthal';
    }
  }

  void _playLocal() {
    SettingsService.instance.triggerHaptic();
    SoundService.instance.playClick();
    if (!AuthService.instance.isGameUnlocked(widget.gameId)) {
      GuestLockedModal.show(context, gameTitle: _title);
      return;
    }

    context.push('/players', extra: {
      'targetRoute': _targetRoute,
      'gameSlug': widget.gameId,
      'gameTitle': _title,
      'totalRounds': _roundsCount,
      'playersCount': _playersCount,
      'difficulty': _difficulty,
      'durationSeconds': _turnSeconds,
    });
  }

  Future<void> _playOnlineWithFriends() async {
    SettingsService.instance.triggerHaptic();
    SoundService.instance.playClick();
    if (!AuthService.instance.isGameUnlocked(widget.gameId)) {
      GuestLockedModal.show(context, gameTitle: _title);
      return;
    }

    setState(() => _isCreatingRoom = true);
    try {
      final hostName = AuthService.instance.userName.isNotEmpty
          ? AuthService.instance.userName
          : 'مضيف فرفشة';
      final data = await ApiService.instance.createRoom(
        gameSlug: widget.gameId,
        hostName: hostName,
        totalRounds: _roundsCount,
        roundDurationSeconds: _turnSeconds,
        maxPlayers: _playersCount,
      );
      if (!mounted) return;
      context.push(
        '/online-room',
        extra: {
          'code': data['room']['code'],
          'token': data['token'] ?? data['player_token'],
          'playerToken': data['token'] ?? data['player_token'],
          'isHost': true,
          'gameName': _title,
          'totalRounds': _roundsCount,
          'durationSeconds': _turnSeconds,
          'gameSlug': widget.gameId,
          'maxPlayers': _playersCount,
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.toString().replaceFirst('Exception: ', ''),
              style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isCreatingRoom = false);
    }
  }

  Widget _buildHeroBadge() {
    final coverUrl = _game?['cover_image_url']?.toString();
    final defaultAsset = _getDefaultAssetForSlug(widget.gameId);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: (coverUrl != null && coverUrl.isNotEmpty)
                ? Image.network(
                    coverUrl,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Image.asset(
                      defaultAsset,
                      width: 64,
                      height: 64,
                      fit: BoxFit.contain,
                    ),
                  )
                : Image.asset(
                    defaultAsset,
                    width: 64,
                    height: 64,
                    fit: BoxFit.contain,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _game?['category']?.toString() ?? 'لعبة جماعية',
                  style: GoogleFonts.cairo(
                    color: LammaColors.gold300,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cairo(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionChips<T>({
    required String label,
    required List<T> values,
    required T selected,
    required String Function(T) labelBuilder,
    required ValueChanged<T> onSelect,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.cairo(
              color: Colors.white70,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: values.map((val) {
              final active = val == selected;
              return GestureDetector(
                onTap: () {
                  SettingsService.instance.triggerHaptic();
                  SoundService.instance.playClick();
                  onSelect(val);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: active ? const Color(0xFFA35BFF) : Colors.black26,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: active ? LammaColors.gold500 : Colors.white24,
                    ),
                  ),
                  child: Text(
                    labelBuilder(val),
                    style: GoogleFonts.cairo(
                      color: active ? Colors.white : Colors.white70,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LammaScaffold(
      showBokeh: false,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white),
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/home');
                      }
                    },
                  ),
                  Expanded(
                    child: Text(
                      _title,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.cairo(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.info_outline_rounded, color: LammaColors.gold300),
                    onPressed: () => _showRulesSheet(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              Expanded(
                child: ListView(
                  children: [
                    _buildHeroBadge(),

                    _buildOptionChips<int>(
                      label: 'عدد اللاعبين',
                      values: const [2, 3, 4, 6, 8, 10, 12, 14],
                      selected: _playersCount,
                      labelBuilder: (v) => '$v لاعبين',
                      onSelect: (v) => setState(() => _playersCount = v),
                    ),

                    _buildOptionChips<int>(
                      label: 'عدد الجولات',
                      values: const [5, 10, 15, 20],
                      selected: _roundsCount,
                      labelBuilder: (v) => '$v جولة',
                      onSelect: (v) => setState(() => _roundsCount = v),
                    ),

                    _buildOptionChips<int>(
                      label: 'مؤقت الجولة',
                      values: const [15, 20, 30, 45],
                      selected: _turnSeconds,
                      labelBuilder: (v) => '$v ثانية',
                      onSelect: (v) => setState(() => _turnSeconds = v),
                    ),

                    _buildOptionChips<String>(
                      label: 'مستوى الصعوبة',
                      values: const ['سهل', 'متوسط', 'حريف'],
                      selected: _difficulty,
                      labelBuilder: (v) => v,
                      onSelect: (v) => setState(() => _difficulty = v),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),
              GameButton(
                text: 'العب الآن (جهاز واحد) 🎮',
                showArrow: false,
                height: 56,
                onPressed: _playLocal,
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: LammaColors.gold500,
                  side: const BorderSide(color: LammaColors.gold500, width: 1.5),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                ),
                onPressed: _isCreatingRoom ? null : _playOnlineWithFriends,
                icon: _isCreatingRoom
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.group_rounded),
                label: Text(
                  'إنشاء غرفة أونلاين للشلة 👥',
                  style: GoogleFonts.cairo(fontWeight: FontWeight.w900, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRulesSheet(BuildContext context) {
    final instructions = _game?['instructions']?.toString().trim();
    const fallbackRules = '1. اختر عدد اللاعبين والجولات ومستوى الصعوبة.\n'
        '2. جاوب أو نفّذ التحدي قبل انتهاء المؤقت.\n'
        '3. يمكنك اللعب على جهاز واحد بالتناوب أو إنشاء غرفة أونلاين للشلة.\n'
        '4. الفائز هو صاحب أعلى رصيد نقاط في ختام الجولات.';

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: LammaColors.bgDeep,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
          border: Border(top: BorderSide(color: LammaColors.cardBorder, width: 2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Text(
                'قواعد لعبة $_title',
                style: GoogleFonts.cairo(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              (instructions != null && instructions.isNotEmpty) ? instructions : fallbackRules,
              style: GoogleFonts.cairo(
                fontSize: 14,
                color: const Color(0xFFEADFFF),
                height: 1.8,
              ),
            ),
            const SizedBox(height: 20),
            GameButton(
              text: 'فهمت القواعد',
              showArrow: false,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}
