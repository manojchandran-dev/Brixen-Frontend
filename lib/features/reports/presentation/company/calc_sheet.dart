import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

/// How a line adds to the result: +, −, = (the result so far) or none (a
/// plain fact, e.g. a count).
enum CalcSign { plus, minus, equals, none }

/// One line of a worked-out number: "− Meesho charges  ₹1,170.13".
class CalcLine {
  final String label;
  final String value;
  final String? note;
  final CalcSign sign;
  const CalcLine(
    this.label,
    this.value, {
    this.note,
    this.sign = CalcSign.none,
  });

  const CalcLine.plus(this.label, this.value, {this.note})
    : sign = CalcSign.plus;
  const CalcLine.minus(this.label, this.value, {this.note})
    : sign = CalcSign.minus;
  const CalcLine.equals(this.label, this.value, {this.note})
    : sign = CalcSign.equals;
}

/// A titled group of lines in the sheet, e.g. "How it's worked out".
class CalcSection {
  final String title;
  final List<CalcLine> lines;
  const CalcSection(this.title, this.lines);
}

/// A bottom sheet that shows where a number comes from: the number on top,
/// then [sections] of + / − / = lines, then [extra] widgets (e.g. a list of
/// products) and a [footnote].
Future<void> showCalcSheet(
  BuildContext context, {
  required String title,
  required IconData icon,
  required Color color,
  required String value,
  String? subtitle,
  List<CalcSection> sections = const [],
  List<Widget> extra = const [],
  String? footnote,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.transparent,
  builder: (_) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.7,
    minChildSize: 0.4,
    maxChildSize: 0.95,
    builder: (context, scroll) => Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _Hero(
            title: title,
            icon: icon,
            color: color,
            value: value,
            subtitle: subtitle,
          ),
          for (final s in sections) ...[
            const SizedBox(height: 14),
            _SectionCard(section: s, color: color),
          ],
          for (final w in extra) ...[const SizedBox(height: 14), w],
          if (footnote != null) ...[
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: AppColors.textHint,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    footnote,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    ),
  ),
);

class _Hero extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final String value;
  final String? subtitle;
  const _Hero({
    required this.title,
    required this.icon,
    required this.color,
    required this.value,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: AppColors.accentGradient(color),
      ),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SectionCard extends StatelessWidget {
  final CalcSection section;
  final Color color;
  const _SectionCard({required this.section, required this.color});

  @override
  Widget build(BuildContext context) => CalcCard(
    title: section.title,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final l in section.lines) _LineRow(l, color: color)],
    ),
  );
}

/// A white card with a small heading, for the sheet's sections and lists.
class CalcCard extends StatelessWidget {
  final String title;
  final Widget child;
  const CalcCard({super.key, required this.title, required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title.toUpperCase(),
          style: TextStyle(
            color: AppColors.textHint,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    ),
  );
}

class _LineRow extends StatelessWidget {
  final CalcLine line;
  final Color color;
  const _LineRow(this.line, {required this.color});

  @override
  Widget build(BuildContext context) {
    final eq = line.sign == CalcSign.equals;
    final (mark, markColor) = switch (line.sign) {
      CalcSign.plus => ('+', AppColors.positiveDeep),
      CalcSign.minus => ('−', AppColors.brandDeep),
      CalcSign.equals => ('=', color),
      CalcSign.none => ('', AppColors.textHint),
    };
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 22,
            child: mark.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: AppColors.textHint,
                        shape: BoxShape.circle,
                      ),
                    ),
                  )
                : Text(
                    mark,
                    style: TextStyle(
                      color: markColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      height: 1.05,
                    ),
                  ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.label,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 13.5,
                    fontWeight: eq ? FontWeight.w900 : FontWeight.w600,
                  ),
                ),
                if (line.note != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      line.note!,
                      style: TextStyle(
                        color: AppColors.textHint,
                        fontSize: 11.5,
                        height: 1.3,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            line.value,
            style: TextStyle(
              color: eq ? color : AppColors.ink,
              fontSize: eq ? 15 : 13.5,
              fontWeight: eq ? FontWeight.w900 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
    if (!eq) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(height: 8, color: AppColors.border),
        row,
      ],
    );
  }
}
