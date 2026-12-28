import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

class Kicker extends StatelessWidget {
  final String text;
  final Color? color;
  const Kicker(this.text, {super.key, this.color});
  @override
  Widget build(BuildContext context) => Text(text, style: T.kicker(context).copyWith(color: color));
}

/// Turkish upper case: i → İ, ı → I.
String trUpper(String s) => s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

class PageHeader extends StatelessWidget {
  final String kicker;
  final String title;
  final Widget? trailing;
  const PageHeader({super.key, required this.kicker, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(kicker, style: T.body(context, color: PC.of(context).muted)),
                const SizedBox(height: 2),
                Text(title, style: T.display(context, size: 34)),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// A section: a white paper card with one hairline, flat at rest (General Academic).
class Section extends StatelessWidget {
  final String title;
  final String? aside;
  final Widget child;
  final Widget? action;
  const Section({super.key, required this.title, required this.child, this.aside, this.action});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(child: Text(title, style: T.display(context, size: 20))),
                if (aside != null) ...[
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(aside!,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(context, size: 12, color: c.muted)),
                  ),
                ],
                const Spacer(),
                if (action != null) action!,
              ],
            ),
          ),
          const SizedBox(height: 2),
          child,
        ],
      ),
    );
  }
}

/// Rows divided by hairlines.
class HairList extends StatelessWidget {
  final List<Widget> children;
  const HairList({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Column(
      children: [
        for (var i = 0; i < children.length; i++)
          Container(
            decoration: BoxDecoration(
              border: i == children.length - 1 ? null : Border(bottom: BorderSide(color: c.line)),
            ),
            child: children[i],
          ),
      ],
    );
  }
}

class Track extends StatelessWidget {
  final double value;
  final Color? color;
  const Track({super.key, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        height: 6,
        child: Stack(
          children: [
            Container(color: c.surface2),
            FractionallySizedBox(
              widthFactor: value.clamp(0.0, 1.0),
              child: Container(color: color ?? c.ink),
            ),
          ],
        ),
      ),
    );
  }
}

class CheckSquare extends StatelessWidget {
  final bool value;
  final VoidCallback onTap;
  final double size;
  const CheckSquare({super.key, required this.value, required this.onTap, this.size = 24});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: value ? c.ok : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: value ? c.ok : c.line2, width: 1.5),
          ),
          child: value ? Icon(Icons.check_rounded, size: size - 6, color: c.bg) : null,
        ),
      ),
    );
  }
}

class LevelBadge extends StatelessWidget {
  final String level;
  const LevelBadge(this.level, {super.key});

  @override
  Widget build(BuildContext context) {
    if (level.isEmpty) return const SizedBox.shrink();
    final c = PC.of(context);
    final hl = level == 'HL';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: hl ? c.ink : Colors.transparent,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: c.ink, width: 1),
      ),
      child: Text(level, style: T.mono(context, size: 10, color: hl ? c.bg : c.ink, weight: FontWeight.w600)),
    );
  }
}

class StatusPill extends StatelessWidget {
  final String label;
  final Color dot;
  final bool strong;
  const StatusPill({super.key, required this.label, required this.dot, this.strong = false});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), border: Border.all(color: c.line)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label, style: T.body(context, size: 12, color: strong ? c.ink : c.muted, weight: FontWeight.w500)),
        ],
      ),
    );
  }
}

/// A small number field. Commits on every change.
class NumField extends StatefulWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final double width;
  final Color? borderColor;
  const NumField({super.key, required this.value, required this.onChanged, this.width = 52, this.borderColor});

  @override
  State<NumField> createState() => _NumFieldState();
}

class _NumFieldState extends State<NumField> {
  late final TextEditingController _ctl = TextEditingController(text: '${widget.value}');
  final _focus = FocusNode();

  @override
  void didUpdateWidget(covariant NumField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && _ctl.text != '${widget.value}') _ctl.text = '${widget.value}';
  }

  @override
  void dispose() {
    _ctl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return SizedBox(
      width: widget.width,
      height: 36,
      child: TextField(
        controller: _ctl,
        focusNode: _focus,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
        style: T.mono(context, size: 15, color: c.ink, weight: FontWeight.w600),
        onTap: () => _ctl.selection = TextSelection(baseOffset: 0, extentOffset: _ctl.text.length),
        onChanged: (v) => widget.onChanged(int.tryParse(v) ?? 0),
        decoration: InputDecoration(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 9),
          filled: true,
          fillColor: c.paper,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: widget.borderColor ?? c.line2),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: c.ink, width: 1.4),
          ),
        ),
      ),
    );
  }
}

class GhostButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool soft;
  final IconData? icon;
  const GhostButton({super.key, required this.label, this.onTap, this.soft = true, this.icon});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Material(
      color: soft ? c.surface2 : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: soft
              ? null
              : BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: c.line2)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 16, color: c.ink), const SizedBox(width: 6)],
              Text(label, style: T.body(context, size: 14, weight: FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}

IconData subjectIcon(String key) {
  switch (key) {
    case 'chemistry':
    case 'Kimya':
      return Icons.science_outlined;
    case 'math':
    case 'Matematik AA':
      return Icons.functions_rounded;
    case 'physics':
    case 'Fizik':
    case 'EE':
      return Icons.bolt_outlined;
    case 'politics':
    case 'Global Politics':
      return Icons.public_outlined;
    case 'English B':
    case 'Turkish A':
      return Icons.menu_book_outlined;
    case 'TOK':
      return Icons.psychology_alt_outlined;
    case 'TYT':
      return Icons.edit_note_rounded;
    default:
      return Icons.circle_outlined;
  }
}

Future<String?> askText(BuildContext context,
    {required String title, String initial = '', String? hint, String ok = 'Kaydet'}) {
  final ctl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: T.display(ctx, size: 19)),
      content: TextField(
        controller: ctl,
        autofocus: true,
        decoration: fieldDeco(ctx, hint: hint),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: Text(ok)),
      ],
    ),
  );
}
