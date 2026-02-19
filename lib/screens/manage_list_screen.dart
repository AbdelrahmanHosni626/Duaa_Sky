// lib/screens/manage_list_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/person.dart';
import '../providers/prayer_provider.dart';

class ManageListScreen extends StatefulWidget {
  const ManageListScreen({super.key});

  @override
  State<ManageListScreen> createState() => _ManageListScreenState();
}

class _ManageListScreenState extends State<ManageListScreen> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _addName(PrayerProvider provider) {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    provider.addPerson(name);
    _controller.clear();
    _focusNode.requestFocus();
  }

  void _showEditDialog(BuildContext context, Person person) {
    final ctrl = TextEditingController(text: person.name);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF0D1B3E),
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('تعديل الاسم',
            style: GoogleFonts.amiri(color: Colors.white)),
        content: _ThemedTextField(
          controller: ctrl,
          hint: 'Name',
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('إلغاء',
                style: GoogleFonts.amiri(
                    color: const Color(0xFF8BAED4))),
          ),
          TextButton(
            onPressed: () {
              context.read<PrayerProvider>().editPerson(
                person.id,
                ctrl.text,
              );
              Navigator.pop(context);
            },
            child: Text('حفظ',
                style: GoogleFonts.amiri(
                    color: const Color(0xFFFFD700))),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, Person person) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF0D1B3E),
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Remove "${person.name}"?',
            style: GoogleFonts.amiri(color: Colors.white)),
        content: Text(
          'This will remove them from your Duaa Sky.',
          style: GoogleFonts.amiri(
              color: const Color(0xFF8BAED4)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel',
                style: GoogleFonts.amiri(
                    color: const Color(0xFF8BAED4))),
          ),
          TextButton(
            onPressed: () {
              context
                  .read<PrayerProvider>()
                  .deletePerson(person.id);
              Navigator.pop(context);
            },
            child: Text('Remove',
                style: GoogleFonts.amiri(
                    color: const Color(0xFFE05C5C))),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF060C18),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A1628),
        elevation: 0,
        iconTheme:
        const IconThemeData(color: Colors.white),
        title: Text(
          'Manage Names',
          style: GoogleFonts.amiri(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          Consumer<PrayerProvider>(
            builder: (_, provider, _) => Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Text(
                  '${provider.totalCount} names',
                  style: GoogleFonts.amiri(
                    color: const Color(0xFF4A7FD4),
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Add input ──────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            color: const Color(0xFF0A1628),
            child: Row(
              children: [
                Expanded(
                  child: _ThemedTextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    hint: 'أدخل اسماً...',
                    onSubmitted: (_) => _addName(
                        context.read<PrayerProvider>()),
                  ),
                ),
                const SizedBox(width: 12),
                Consumer<PrayerProvider>(
                  builder: (_, provider, _) =>
                      GestureDetector(
                        onTap: () => _addName(provider),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            borderRadius:
                            BorderRadius.circular(14),
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFF1E3A6E),
                                Color(0xFF2A50A0)
                              ],
                            ),
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ),
                ),
              ],
            ),
          ),

          const Divider(
              color: Color(0xFF1E3568), height: 1),

          // ── List ────────────────────────────────────────────────────
          Expanded(
            child: Consumer<PrayerProvider>(
              builder: (ctx, provider, _) {
                final people = provider.people;

                if (people.isEmpty) {
                  return Center(
                    child: Text(
                      'لا توجد أسماء بعد. أضف أحداً بالأعلى.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.amiri(
                        color: Colors.white.withValues(alpha: 0.3),
                        fontSize: 17,
                        height: 1.8,
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.symmetric(
                      vertical: 12),
                  itemCount: people.length,
                  separatorBuilder: (_, _) => const Divider(
                    color: Color(0xFF0D1B3E),
                    height: 1,
                    indent: 20,
                    endIndent: 20,
                  ),
                  itemBuilder: (ctx, i) {
                    final person = people[i];
                    return _PersonTile(
                      person: person,
                      onEdit: () =>
                          _showEditDialog(ctx, person),
                      onDelete: () =>
                          _confirmDelete(ctx, person),
                      onToggle: () => person.isSelected
                          ? provider
                          .unselectPerson(person.id)
                          : provider
                          .selectPerson(person.id),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Person Tile ──────────────────────────────────────────────────────────────

class _PersonTile extends StatelessWidget {
  final Person person;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggle;

  const _PersonTile({
    required this.person,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final isDone = person.isSelected;

    return ListTile(
      contentPadding:
      const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: GestureDetector(
        onTap: onToggle,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDone
                ? const Color(0xFFFFD700).withValues(alpha: 0.15)
                : Colors.transparent,
            border: Border.all(
              color: isDone
                  ? const Color(0xFFFFD700)
                  : const Color(0xFF4A7FD4),
              width: 1.5,
            ),
          ),
          child: isDone
              ? const Icon(Icons.check,
              color: Color(0xFFFFD700), size: 16)
              : null,
        ),
      ),
      title: Text(
        person.name,
        style: GoogleFonts.amiri(
          color: isDone
              ? Colors.white.withValues(alpha: 0.4)
              : Colors.white.withValues(alpha: 0.9),
          fontSize: 18,
          decoration: isDone
              ? TextDecoration.lineThrough
              : TextDecoration.none,
          decorationColor:
          const Color(0xFFFFD700).withValues(alpha: 0.5),
        ),
      ),
      subtitle: isDone
          ? Text(
        '✦ تَمّ الدعاء',
        style: GoogleFonts.amiri(
          color: const Color(0xFFFFD700).withValues(alpha: 0.6),
          fontSize: 12,
        ),
      )
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(Icons.edit_outlined,
                color: Colors.white.withValues(alpha: 0.4),
                size: 18),
            onPressed: onEdit,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline,
                color: Color(0xFFE05C5C), size: 18),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

// ─── Themed Text Field ───────────────────────────────────────────────────────

class _ThemedTextField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hint;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;

  const _ThemedTextField({
    required this.controller,
    this.focusNode,
    required this.hint,
    this.autofocus = false,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      style: GoogleFonts.amiri(color: Colors.white, fontSize: 17),
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.amiri(
          color: Colors.white.withValues(alpha: 0.3),
          fontSize: 17,
        ),
        filled: true,
        fillColor: const Color(0xFF0D1B3E),
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
          const BorderSide(color: Color(0xFF1E3568)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
          const BorderSide(color: Color(0xFF1E3568)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
          const BorderSide(color: Color(0xFF4A7FD4)),
        ),
      ),
    );
  }
}