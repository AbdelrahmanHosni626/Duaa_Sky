// lib/screens/settings_screen.dart
//
// Shows:
//   • Fajr time fetched from the API + "Scheduled for today/tomorrow" status
//   • Toggle to enable/disable Fajr notifications
//   • "Refresh Prayer Times" button (forces a re-fetch + re-schedule)
//   • Ramadan end date picker (moved here from the HUD gear button)

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../providers/prayer_provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  // ── Date picker (reused from HUD) ─────────────────────────────────────────
  Future<void> _pickTargetDate(
      BuildContext context, PrayerProvider provider) async {
    final now = DateTime.now();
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
            primary:   Color(0xFF4A7FD4),
            onPrimary: Colors.white,
            surface:   Color(0xFF0D1B3E),
            onSurface: Colors.white,
          ),
          dialogTheme: const DialogThemeData(
              backgroundColor: Color(0xFF0D1B3E)),
        ),
        child: child!,
      ),
    );

    if (picked != null) await provider.setTargetDate(picked);
  }

  // ── Helpers ───────────────────────────────────────────────────────────────
  String _formatDate(DateTime d) {
    const m = [
      'Jan','Feb','Mar','Apr','May','Jun',
      'Jul','Aug','Sep','Oct','Nov','Dec'
    ];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF060C18),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A1628),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          'Settings',
          style: GoogleFonts.amiri(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold),
        ),
      ),
      body: Consumer<PrayerProvider>(
        builder: (ctx, provider, _) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ── Section: Fajr Notifications ──────────────────────────────
              _SectionHeader(label: '☪  Fajr Notifications'),
              const SizedBox(height: 10),

              // ── Fajr time card ────────────────────────────────────────────
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Fajr time display
                    Row(
                      children: [
                        _FajrTimeDisplay(
                          fajrTime: provider.fajrTimeString,
                          isLoading: provider.isLoadingFajr,
                        ),
                        const Spacer(),
                        // Enable / disable toggle
                        Switch(
                          value: provider.notifEnabled,
                          activeColor: const Color(0xFF4A7FD4),
                          onChanged: (val) =>
                              provider.setNotificationsEnabled(val),
                        ),
                      ],
                    ),

                    // Status message from last refresh
                    if (provider.fajrStatusMessage != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A1628),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color:
                            const Color(0xFF1E3568),
                          ),
                        ),
                        child: Text(
                          provider.fajrStatusMessage!,
                          style: GoogleFonts.amiri(
                            color: provider.fajrStatusMessage!
                                .contains('Could not')
                                ? const Color(0xFFE05C5C)
                                : const Color(0xFF7ED4A3),
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 14),

                    // What gets scheduled — info row
                    _InfoRow(
                      icon: Icons.notifications_active_rounded,
                      label: '10 min before Fajr',
                      sub: '"Prepare for prayer & your Duaa list"',
                    ),
                    const SizedBox(height: 6),
                    _InfoRow(
                      icon: Icons.notifications_rounded,
                      label: 'At Fajr Adhan',
                      sub: '"Perfect time for Dua. 20 min to Iqamah."',
                    ),

                    const SizedBox(height: 16),

                    // Refresh button
                    SizedBox(
                      width: double.infinity,
                      child: _SettingsButton(
                        icon: provider.isLoadingFajr
                            ? null
                            : Icons.refresh_rounded,
                        label: provider.isLoadingFajr
                            ? 'Fetching prayer times…'
                            : 'Refresh Prayer Times',
                        isLoading: provider.isLoadingFajr,
                        onTap: provider.isLoadingFajr
                            ? null
                            : () => provider.refreshFajrNotifications(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Location is auto-detected via your IP address.',
                      style: GoogleFonts.amiri(
                        color: Colors.white.withOpacity(0.3),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ── Section: Ramadan Pacing ───────────────────────────────────
              _SectionHeader(label: '🌙  Ramadan Pacing'),
              const SizedBox(height: 10),

              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'End Date',
                      style: GoogleFonts.amiri(
                        color: Colors.white.withOpacity(0.5),
                        fontSize: 12,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: () => _pickTargetDate(ctx, provider),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A1628),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: provider.targetDate != null
                                ? const Color(0xFF4A7FD4)
                                .withOpacity(0.5)
                                : const Color(0xFF1E3568),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_month_rounded,
                                size: 16, color: Color(0xFF4A9ED4)),
                            const SizedBox(width: 10),
                            Text(
                              provider.targetDate != null
                                  ? _formatDate(provider.targetDate!)
                                  : 'Tap to set end date',
                              style: GoogleFonts.amiri(
                                color: provider.targetDate != null
                                    ? Colors.white.withOpacity(0.85)
                                    : Colors.white.withOpacity(0.35),
                                fontSize: 16,
                              ),
                            ),
                            const Spacer(),
                            if (provider.targetDate != null)
                              _DaysLeftBadge(
                                  days: provider.daysRemaining),
                            Icon(Icons.edit_rounded,
                                size: 14,
                                color: Colors.white.withOpacity(0.25)),
                          ],
                        ),
                      ),
                    ),

                    if (provider.targetDate != null) ...[
                      const SizedBox(height: 12),
                      _InfoRow(
                        icon: Icons.auto_graph_rounded,
                        label: 'Today\'s goal',
                        sub:
                        '${provider.dailyTarget} name${provider.dailyTarget == 1 ? "" : "s"} — '
                            '${provider.remainingCount} remaining over '
                            '${provider.daysRemaining} day${provider.daysRemaining == 1 ? "" : "s"}',
                      ),
                    ],

                    if (provider.targetDate != null) ...[
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () => provider.clearTargetDate(),
                        child: Text(
                          'Clear end date',
                          style: GoogleFonts.amiri(
                            color: const Color(0xFFE05C5C)
                                .withOpacity(0.7),
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String label;
  const _SectionHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: GoogleFonts.amiri(
        color: Colors.white.withOpacity(0.45),
        fontSize: 13,
        letterSpacing: 1.2,
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1B3E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF1E3568)),
      ),
      child: child,
    );
  }
}

class _FajrTimeDisplay extends StatelessWidget {
  final String? fajrTime;
  final bool isLoading;
  const _FajrTimeDisplay({this.fajrTime, required this.isLoading});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Fajr Prayer',
          style: GoogleFonts.amiri(
              color: Colors.white.withOpacity(0.45),
              fontSize: 12,
              letterSpacing: 1),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            if (isLoading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFF4A7FD4),
                ),
              )
            else
              Text(
                fajrTime ?? '--:--',
                style: GoogleFonts.amiri(
                  color: fajrTime != null
                      ? const Color(0xFFFFD700)
                      : Colors.white.withOpacity(0.3),
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String sub;
  const _InfoRow(
      {required this.icon, required this.label, required this.sub});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF4A9ED4)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.amiri(
                    color: Colors.white.withOpacity(0.75),
                    fontSize: 13),
              ),
              Text(
                sub,
                style: GoogleFonts.amiri(
                    color: Colors.white.withOpacity(0.35),
                    fontSize: 12,
                    fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsButton extends StatelessWidget {
  final IconData? icon;
  final String label;
  final VoidCallback? onTap;
  final bool isLoading;
  const _SettingsButton({
    this.icon,
    required this.label,
    this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding:
        const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: onTap != null
              ? const LinearGradient(
            colors: [Color(0xFF1E3A6E), Color(0xFF2A50A0)],
          )
              : null,
          color: onTap == null
              ? Colors.white.withOpacity(0.05)
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            else if (icon != null)
              Icon(icon, color: Colors.white, size: 16),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.amiri(
                color: onTap != null
                    ? Colors.white
                    : Colors.white.withOpacity(0.35),
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DaysLeftBadge extends StatelessWidget {
  final int days;
  const _DaysLeftBadge({required this.days});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding:
      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFF4A7FD4).withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: const Color(0xFF4A7FD4).withOpacity(0.4)),
      ),
      child: Text(
        '${days}d left',
        style: GoogleFonts.amiri(
            color: const Color(0xFF4A9ED4),
            fontSize: 12,
            fontWeight: FontWeight.bold),
      ),
    );
  }
}