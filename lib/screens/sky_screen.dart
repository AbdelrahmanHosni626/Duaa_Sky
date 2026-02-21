// lib/screens/sky_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/person.dart';
import '../providers/prayer_provider.dart';
import '../widgets/star_widget.dart';
import 'manage_list_screen.dart';
import 'settings_screen.dart';

class SkyScreen extends StatefulWidget {
  const SkyScreen({super.key});

  @override
  State<SkyScreen> createState() => _SkyScreenState();
}

class _SkyScreenState extends State<SkyScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hudCtrl;
  late final Animation<double> _hudOpacity;

  @override
  void initState() {
    super.initState();
    _hudCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _hudOpacity =
        CurvedAnimation(parent: _hudCtrl, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _hudCtrl.dispose();
    super.dispose();
  }

  // ─── Name reveal dialog ──────────────────────────────────────────────────

  void _showNameDialog(BuildContext context, Person person) {
    final provider = context.read<PrayerProvider>();

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (_, anim, __) => const SizedBox.shrink(),
      transitionBuilder: (ctx, anim, _, __) {
        final curved =
        CurvedAnimation(parent: anim, curve: Curves.elasticOut);
        return ScaleTransition(
          scale: curved,
          child: FadeTransition(
            opacity: anim,
            child: Dialog(
              backgroundColor: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF0D1B3E),
                      Color(0xFF1A2C5A),
                    ],
                  ),
                  border: Border.all(
                    color: Color(
                      person.isSelected ? 0xFFFFD700 : 0xFF4A7FD4,
                    ),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4A7FD4).withOpacity(0.4),
                      blurRadius: 40,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Crescent moon icon
                    Text('☪️',
                        style: TextStyle(
                            fontSize: 36,
                            shadows: [
                              Shadow(
                                blurRadius: 20,
                                color:
                                Colors.white.withOpacity(0.6),
                              )
                            ])),
                    const SizedBox(height: 16),
                    Text(
                      person.isSelected
                          ? 'Prayed for'
                          : 'Pray for',
                      style: GoogleFonts.amiri(
                        color: const Color(0xFF8BAED4),
                        fontSize: 14,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      person.name,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.amiri(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        shadows: [
                          Shadow(
                            blurRadius: 16,
                            color:
                            Colors.white.withOpacity(0.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    if (!person.isSelected)
                      _DialogButton(
                        label: '🤲  Mark as Prayed',
                        onTap: () {
                          provider.selectPerson(person.id);
                          Navigator.pop(ctx);
                        },
                        primary: true,
                      )
                    else
                      _DialogButton(
                        label: '↩  Undo',
                        onTap: () {
                          provider.unselectPerson(person.id);
                          Navigator.pop(ctx);
                        },
                        primary: false,
                      ),
                    const SizedBox(height: 12),
                    _DialogButton(
                      label: 'Close',
                      onTap: () => Navigator.pop(ctx),
                      primary: false,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ─── Quick-pick dialog ───────────────────────────────────────────────────

  void _showQuickPick(BuildContext context) async {
    final provider = context.read<PrayerProvider>();
    final target = provider.dailyTarget;

    if (provider.remainingCount == 0) {
      _showDoneDialog(context);
      return;
    }

    final count = await showDialog<int>(
      context: context,
      builder: (ctx) => _PickCountDialog(
        suggested: target,
        max: provider.remainingCount,
      ),
    );

    if (count == null || count <= 0) return;

    final picked = await provider.selectRandom(count: count);

    if (!mounted) return;
    _showPickedNamesDialog(context, picked);
  }

  void _showPickedNamesDialog(
      BuildContext context, List<Person> picks) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF0D1B3E),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24)),
        title: Text(
          '🌙 Tonight\'s Duaa',
          style: GoogleFonts.amiri(
              color: Colors.white, fontSize: 22),
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: picks
              .map((p) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              '✦  ${p.name}',
              style: GoogleFonts.amiri(
                color: const Color(0xFFE8C87A),
                fontSize: 20,
              ),
            ),
          ))
              .toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Ameen 🤲',
                style: GoogleFonts.amiri(
                    color: const Color(0xFF4A7FD4),
                    fontSize: 16)),
          ),
        ],
      ),
    );
  }

  void _showDoneDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF0D1B3E),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24)),
        title: Text('🎉 Alhamdulillah!',
            style:
            GoogleFonts.amiri(color: Colors.white, fontSize: 22),
            textAlign: TextAlign.center),
        content: Text(
          'You have prayed for everyone on your list!\nMay Allah accept your duaa.',
          style: GoogleFonts.amiri(
              color: const Color(0xFF8BAED4), fontSize: 16),
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Ameen',
                style: GoogleFonts.amiri(
                    color: const Color(0xFFFFD700))),
          ),
        ],
      ),
    );
  }

  void _confirmReset(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0D1B3E),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20)),
        title: Text('Reset Sky?',
            style: GoogleFonts.amiri(color: Colors.white)),
        content: Text(
          'All stars will return to unselected. Your names will remain.',
          style: GoogleFonts.amiri(
              color: const Color(0xFF8BAED4)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel',
                style: GoogleFonts.amiri(
                    color: const Color(0xFF8BAED4))),
          ),
          TextButton(
            onPressed: () {
              context.read<PrayerProvider>().resetAll();
              Navigator.pop(ctx);
            },
            child: Text('Reset',
                style: GoogleFonts.amiri(
                    color: const Color(0xFFE05C5C))),
          ),
        ],
      ),
    );
  }

  // ─── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // ── Background ──────────────────────────────────────────────
          const _NightSkyBackground(),

          // ── Stars ───────────────────────────────────────────────────
          Consumer<PrayerProvider>(
            builder: (ctx, provider, _) {
              final people = provider.people;

              if (people.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('✦',
                          style: TextStyle(
                              fontSize: 48,
                              color: Colors.white
                                  .withOpacity(0.3))),
                      const SizedBox(height: 16),
                      Text(
                        'Your sky is empty.\nAdd names to begin.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.amiri(
                          color:
                          Colors.white.withOpacity(0.45),
                          fontSize: 18,
                          height: 1.7,
                        ),
                      ),
                    ],
                  ),
                );
              }

              return LayoutBuilder(
                builder: (_, constraints) {
                  // Centre each star on its stored relative coordinate.
                  // kStarTapSize (56 px) is the fixed hit-test box from
                  // star_widget.dart — offset by half so posX/Y is the
                  // centre, not the top-left corner.
                  const half = kStarTapSize / 2;
                  final hudHeight = 160.0; // approximate HUD height

                  return Stack(
                    children: people.map((person) {
                      final rawX = person.posX * constraints.maxWidth  - half;
                      final rawY = person.posY * constraints.maxHeight - half;

                      // Clamp so stars never go off screen or under the HUD.
                      final x = rawX.clamp(0.0, constraints.maxWidth  - kStarTapSize);
                      final y = rawY.clamp(0.0, constraints.maxHeight - kStarTapSize - hudHeight);

                      return Positioned(
                        left: x,
                        top:  y,
                        child: StarWidget(
                          person: person,
                          onTap: () =>
                              _showNameDialog(context, person),
                        ),
                      );
                    }).toList(),
                  );
                },
              );
            },
          ),

          // ── HUD ─────────────────────────────────────────────────────
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: FadeTransition(
              opacity: _hudOpacity,
              child: const _HUD(),
            ),
          ),

          // ── Top bar ─────────────────────────────────────────────────
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _TopBar(
              onReset: () => _confirmReset(context),
              onQuickPick: () => _showQuickPick(context),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Night Sky Background ────────────────────────────────────────────────────

class _NightSkyBackground extends StatelessWidget {
  const _NightSkyBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0.0, -0.3),
          radius: 1.4,
          colors: [
            Color(0xFF0A1628), // deep navy center
            Color(0xFF060C18), // near black edges
          ],
        ),
      ),
      child: CustomPaint(
        painter: _StarfieldPainter(),
        child: const SizedBox.expand(),
      ),
    );
  }
}

/// Ambient background micro-stars (not interactive)
class _StarfieldPainter extends CustomPainter {
  static final List<Offset> _positions = _generatePositions();
  static final List<double> _sizes = _generateSizes();

  static List<Offset> _generatePositions() {
    final rng = Object.hash(42, 200); // deterministic seed
    final r = _SeededRandom(rng);
    return List.generate(
        120, (_) => Offset(r.nextDouble(), r.nextDouble()));
  }

  static List<double> _generateSizes() {
    final r = _SeededRandom(7);
    return List.generate(120, (_) => 0.5 + r.nextDouble() * 1.5);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withOpacity(0.15);
    for (int i = 0; i < _positions.length; i++) {
      canvas.drawCircle(
        Offset(
            _positions[i].dx * size.width,
            _positions[i].dy * size.height),
        _sizes[i],
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

class _SeededRandom {
  int _seed;
  _SeededRandom(this._seed);

  double nextDouble() {
    _seed = (_seed * 1664525 + 1013904223) & 0xFFFFFFFF;
    return _seed / 0xFFFFFFFF;
  }
}

// ─── Top Bar ─────────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  final VoidCallback onReset;
  final VoidCallback onQuickPick;

  const _TopBar({required this.onReset, required this.onQuickPick});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding:
        const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '☪ Duaa Sky',
              style: GoogleFonts.amiri(
                color: Colors.white.withOpacity(0.9),
                fontSize: 22,
                fontWeight: FontWeight.bold,
                shadows: [
                  Shadow(
                      blurRadius: 12,
                      color: const Color(0xFF4A7FD4)
                          .withOpacity(0.8)),
                ],
              ),
            ),
            Row(
              children: [
                _IconBtn(
                    icon: Icons.shuffle_rounded,
                    tooltip: 'Quick Pick',
                    onTap: onQuickPick),
                const SizedBox(width: 8),
                _IconBtn(
                    icon: Icons.refresh_rounded,
                    tooltip: 'Reset',
                    onTap: onReset),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _IconBtn(
      {required this.icon,
        required this.tooltip,
        required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: Colors.white.withOpacity(0.12)),
          ),
          child: Icon(icon,
              color: Colors.white.withOpacity(0.75), size: 18),
        ),
      ),
    );
  }
}

// ─── Fajr Time Pill ──────────────────────────────────────────────────────────
// Compact widget shown inside the HUD when a Fajr time has been fetched.

class _FajrTimePill extends StatelessWidget {
  final String fajrTime;
  final bool isLoading;

  const _FajrTimePill({
    required this.fajrTime,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: const Color(0xFF0A1628),
        border: Border.all(
          color: const Color(0xFFFFD700).withOpacity(0.25),
        ),
      ),
      child: Row(
        children: [
          const Text('🌙', style: TextStyle(fontSize: 14)),
          const SizedBox(width: 8),
          Text(
            'Fajr alarm',
            style: GoogleFonts.amiri(
              color: Colors.white.withOpacity(0.5),
              fontSize: 12,
            ),
          ),
          const Spacer(),
          if (isLoading)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 1.5,
                color: Color(0xFFFFD700),
              ),
            )
          else
            Text(
              fajrTime,
              style: GoogleFonts.amiri(
                color: const Color(0xFFFFD700),
                fontSize: 14,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
        ],
      ),
    );
  }
}

// ─── HUD ─────────────────────────────────────────────────────────────────────

class _HUD extends StatelessWidget {
  const _HUD();

  // ── Date picker ────────────────────────────────────────────────────────────
  Future<void> _pickTargetDate(
      BuildContext context, PrayerProvider provider) async {
    final now = DateTime.now();

    // Default opening view: current target date, or 30 days out as a hint.
    final initial = provider.targetDate ??
        DateTime(now.year, now.month, now.day + 30);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: now,
      lastDate: DateTime(now.year + 2),
      helpText: 'SET RAMADAN END DATE',
      confirmText: 'SET DATE',
      cancelText: 'CANCEL',
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(
            primary:    Color(0xFF4A7FD4),
            onPrimary:  Colors.white,
            surface:    Color(0xFF0D1B3E),
            onSurface:  Colors.white,
            secondary:  Color(0xFFFFD700),
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF4A7FD4),
            ),
          ),
          dialogTheme: const DialogThemeData(
            backgroundColor: Color(0xFF0D1B3E),
          ),
        ),
        child: child!,
      ),
    );

    if (picked != null) {
      await provider.setTargetDate(picked);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Consumer<PrayerProvider>(
      builder: (ctx, provider, _) {
        final progress = provider.totalCount == 0
            ? 0.0
            : provider.doneCount / provider.totalCount;

        final hasTarget = provider.targetDate != null;
        final targetLabel = hasTarget
            ? _formatDate(provider.targetDate!)
            : 'Not set';

        return Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: const Color(0xFF060C18).withOpacity(0.85),
            border: Border.all(color: const Color(0xFF1E3568)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF4A7FD4).withOpacity(0.15),
                blurRadius: 24,
                spreadRadius: 0,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Target date banner ──────────────────────────────────────
              GestureDetector(
                onTap: () => _pickTargetDate(ctx, provider),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: const Color(0xFF0D1B3E),
                    border: Border.all(
                      color: hasTarget
                          ? const Color(0xFF4A7FD4).withOpacity(0.5)
                          : const Color(0xFF1E3568),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_month_rounded,
                        size: 15,
                        color: hasTarget
                            ? const Color(0xFF4A9ED4)
                            : Colors.white.withOpacity(0.35),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          hasTarget
                              ? 'Finish by $targetLabel'
                              : 'Tap to set Ramadan end date',
                          style: GoogleFonts.amiri(
                            color: hasTarget
                                ? Colors.white.withOpacity(0.8)
                                : Colors.white.withOpacity(0.35),
                            fontSize: 13,
                          ),
                        ),
                      ),
                      // Days-remaining badge
                      if (hasTarget)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF4A7FD4)
                                .withOpacity(0.18),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFF4A7FD4)
                                  .withOpacity(0.4),
                            ),
                          ),
                          child: Text(
                            '${provider.daysRemaining}d left',
                            style: GoogleFonts.amiri(
                              color: const Color(0xFF4A9ED4),
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.edit_rounded,
                        size: 13,
                        color: Colors.white.withOpacity(0.25),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // ── Fajr time chip (compact, shown when available) ────────
              if (provider.fajrTimeString != null)
                _FajrTimePill(
                  fajrTime: provider.fajrTimeString!,
                  isLoading: provider.isLoadingFajr,
                ),

              if (provider.fajrTimeString != null)
                const SizedBox(height: 10),

              // ── Stat chips ────────────────────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _StatChip(
                    label: 'Remaining',
                    value: '${provider.remainingCount}',
                    color: const Color(0xFF4A9ED4),
                  ),
                  _StatChip(
                    label: 'Done',
                    value: '${provider.doneCount}',
                    color: const Color(0xFFFFD700),
                  ),
                  _StatChip(
                    label: "Today's Goal",
                  value: '${provider.dailyTarget}',
                    color: const Color(0xFF7ED4A3),
                    // Pulse the chip when there's a real target set.
                    highlight: hasTarget && provider.remainingCount > 0,
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // ── Progress bar ──────────────────────────────────────────
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  backgroundColor: const Color(0xFF1E3568),
                  valueColor: const AlwaysStoppedAnimation(
                      Color(0xFFFFD700)),
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: 14),

              // ── Action buttons ────────────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: _HUDButton(
                      label: '✚  Manage Names',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ManageListScreen(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Settings icon button — opens the full Settings screen.
                  GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SettingsScreen(),
                      ),
                    ),
                    child: Container(
                      height: 44,
                      width: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: const Color(0xFF1E3568)),
                      ),
                      child: const Icon(
                        Icons.settings_rounded,
                        color: Color(0xFF4A9ED4),
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// Format a DateTime as "28 Mar 2025" for the banner.
  String _formatDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  /// When true, the value gets a subtle glow ring to draw attention.
  final bool highlight;

  const _StatChip({
    required this.label,
    required this.value,
    required this.color,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: highlight
              ? const EdgeInsets.symmetric(horizontal: 10, vertical: 2)
              : EdgeInsets.zero,
          decoration: highlight
              ? BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: color.withOpacity(0.35),
            ),
            color: color.withOpacity(0.08),
          )
              : null,
          child: Text(
            value,
            style: GoogleFonts.amiri(
              color: color,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.amiri(
            color: Colors.white.withOpacity(0.5),
            fontSize: 11,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}

class _HUDButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool secondary;

  const _HUDButton({
    required this.label,
    required this.onTap,
    this.secondary = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: secondary
              ? null
              : const LinearGradient(
            colors: [Color(0xFF1E3A6E), Color(0xFF2A50A0)],
          ),
          border: secondary
              ? Border.all(color: const Color(0xFF1E3568))
              : null,
          color: secondary ? Colors.transparent : null,
        ),
        child: Center(
          child: Text(
            label,
            style: GoogleFonts.amiri(
              color: secondary
                  ? Colors.white.withOpacity(0.6)
                  : Colors.white,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Dialog button ───────────────────────────────────────────────────────────

class _DialogButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool primary;

  const _DialogButton({
    required this.label,
    required this.onTap,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: primary
              ? const LinearGradient(
            colors: [Color(0xFF1E3A6E), Color(0xFF2A50A0)],
          )
              : null,
          border: primary
              ? null
              : Border.all(
              color: Colors.white.withOpacity(0.12)),
        ),
        child: Center(
          child: Text(
            label,
            style: GoogleFonts.amiri(
              color: primary
                  ? Colors.white
                  : Colors.white.withOpacity(0.55),
              fontSize: 16,
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Quick Pick Count Dialog ──────────────────────────────────────────────────

class _PickCountDialog extends StatefulWidget {
  final int suggested;
  final int max;

  const _PickCountDialog(
      {required this.suggested, required this.max});

  @override
  State<_PickCountDialog> createState() => __PickCountDialogState();
}

class __PickCountDialogState extends State<_PickCountDialog> {
  late int _count;

  @override
  void initState() {
    super.initState();
    _count = widget.suggested.clamp(1, widget.max);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF0D1B3E),
      shape:
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text('Tonight\'s Duaa',
          style: GoogleFonts.amiri(color: Colors.white, fontSize: 22),
          textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'How many names to pray for?',
            style: GoogleFonts.amiri(
                color: const Color(0xFF8BAED4), fontSize: 15),
          ),
          const SizedBox(height: 16),
          Text(
            '$_count',
            style: GoogleFonts.amiri(
              color: const Color(0xFFFFD700),
              fontSize: 52,
            ),
          ),
          Slider(
            value: _count.toDouble(),
            min: 1,
            max: widget.max.toDouble(),
            divisions: widget.max > 1 ? widget.max - 1 : 1,
            activeColor: const Color(0xFF4A7FD4),
            onChanged: (v) => setState(() => _count = v.round()),
          ),
          Text(
            'Suggested: ${widget.suggested}',
            style: GoogleFonts.amiri(
                color: const Color(0xFF7ED4A3), fontSize: 12),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel',
              style: GoogleFonts.amiri(
                  color: const Color(0xFF8BAED4))),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _count),
          child: Text('Open Stars 🌟',
              style: GoogleFonts.amiri(
                  color: const Color(0xFFFFD700))),
        ),
      ],
    );
  }
}