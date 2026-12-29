import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../subjects.dart';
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

/// The night behind every light-particle drawing.
const kNight = Color(0xFF0A0F24);
const kNightText = Color(0xFFC3CBE4);
const kLampLight = Color(0xFFFFC27A);

/// A line icon from assets/icons (24 grid).
class SIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color? color;
  const SIcon(this.name, {super.key, this.size = 20, this.color});

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        'assets/icons/$name.svg',
        width: size,
        height: size,
        excludeFromSemantics: true,
        colorFilter: ColorFilter.mode(color ?? PC.of(context).ink, BlendMode.srcIn),
      );
}

/// A subject's icon in the subject's own tone.
class SubjectIcon extends StatelessWidget {
  final String subject;
  final double size;
  final Color? color;
  const SubjectIcon(this.subject, {super.key, this.size = 20, this.color});

  @override
  Widget build(BuildContext context) {
    final key = subjectNames.containsKey(subject) || subject == 'diger' ? subject : subjectKey(subject);
    return SIcon(key, size: size, color: color ?? subjectTone(key, dark: PC.of(context).dark));
  }
}

/// A paper lantern: lit once the day's work is finished.
class Lamp extends StatelessWidget {
  final bool lit;
  final double width;
  const Lamp({super.key, required this.lit, this.width = 24});

  @override
  Widget build(BuildContext context) => Semantics(
        label: lit ? 'Yanan fener' : 'Sönük fener',
        child: AnimatedSwitcher(
          duration: MediaQuery.of(context).disableAnimations ? Duration.zero : const Duration(milliseconds: 420),
          child: Image.asset(
            'assets/lights/lantern_${lit ? 'lit' : 'dim'}.png',
            key: ValueKey(lit),
            width: width,
            height: width * 1.5,
            excludeFromSemantics: true,
          ),
        ),
      );
}

/// A topic's light-particle drawing on the night, fading into it at both sides.
class ArtBanner extends StatelessWidget {
  final String art;
  final double height;
  const ArtBanner(this.art, {super.key, this.height = 184});

  @override
  Widget build(BuildContext context) {
    final portrait = artIsPortrait(art);
    return Container(
      height: height,
      color: kNight,
      alignment: Alignment.center,
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (r) => const LinearGradient(
          colors: [Colors.transparent, Colors.black, Colors.black, Colors.transparent],
          stops: [0, 0.2, 0.8, 1],
        ).createShader(r),
        child: Image.asset(
          artAsset(art),
          width: portrait ? height * 1.3 : height * 1.56,
          height: height,
          fit: BoxFit.cover,
          alignment: portrait ? const Alignment(0, -0.68) : Alignment.center,
          excludeFromSemantics: true,
        ),
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  final String kicker;
  final String title;
  final Widget? trailing;
  const PageHeader({super.key, required this.kicker, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(kicker, style: T.body(context, color: PC.of(context).muted)),
                const SizedBox(height: 2),
                Text(title, style: T.display(context, size: 28, weight: FontWeight.w600)),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Title row of a page opened from another page, with the way back.
class SubHeader extends StatelessWidget {
  final String title;
  const SubHeader(this.title, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 12),
        child: Row(
          children: [
            Transform.translate(
              offset: const Offset(-10, 0),
              child: BoxButton(icon: 'left', label: 'Geri', border: false, onTap: () => Navigator.of(context).pop()),
            ),
            Expanded(child: Text(title, style: T.display(context, size: 28, weight: FontWeight.w600))),
          ],
        ),
      );
}

/// White card with one hairline, no title.
class Paper extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  const Paper({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 14), this.radius = 18});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: c.line),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// The page's main action.
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool outlined;
  const PrimaryButton(this.label, {super.key, this.onTap, this.outlined = false});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final style = ButtonStyle(
      backgroundColor: WidgetStatePropertyAll(outlined ? Colors.transparent : (onTap == null ? c.line2 : c.ink)),
      foregroundColor: WidgetStatePropertyAll(outlined ? c.ink : c.onPrimary),
      minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: outlined ? 16 : 20)),
      elevation: const WidgetStatePropertyAll(0),
      side: WidgetStatePropertyAll(outlined ? BorderSide(color: c.line2) : BorderSide.none),
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
      textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600)),
    );
    return FilledButton(style: style, onPressed: onTap, child: Text(label));
  }
}

/// A quiet action in text.
class LinkButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final String? icon;
  final Color? color;
  final double size;
  const LinkButton(this.label, {super.key, this.onTap, this.icon, this.color, this.size = 14});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[SIcon(icon!, size: 14, color: color ?? c.sl), const SizedBox(width: 4)],
              Text(label, style: T.body(context, size: size, color: color ?? c.sl, weight: FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A 44 px square button with a line icon or a short text.
class BoxButton extends StatelessWidget {
  final String? icon;
  final String? text;
  final String label;
  final VoidCallback? onTap;
  final bool border;
  const BoxButton({super.key, this.icon, this.text, required this.label, this.onTap, this.border = true});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final r = BorderRadius.circular(12);
    return Semantics(
      container: true,
      button: true,
      label: label,
      child: Material(
        color: border ? c.paper : Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: r, side: border ? BorderSide(color: c.line2) : BorderSide.none),
        child: InkWell(
          borderRadius: r,
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: ExcludeSemantics(
                child: icon != null
                    ? SIcon(icon!, size: text == null ? 18 : 16, color: border ? c.ink : c.sl)
                    : Text(text ?? '', style: T.body(context, weight: FontWeight.w600)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A short message at the bottom with a way back.
void showUndo(BuildContext context, String text, VoidCallback undo) {
  final c = PC.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      persist: false,
      action: SnackBarAction(label: 'Geri al', textColor: c.dark ? c.bg : kLampLight, onPressed: undo),
    ));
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
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(18),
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
                Text(title, style: T.display(context, size: 20)),
                const SizedBox(width: 10),
                Expanded(
                  child: aside == null
                      ? const SizedBox.shrink()
                      : Text(aside!,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(context, size: 12, color: c.muted)),
                ),
                if (action != null) Transform.translate(offset: const Offset(6, 0), child: action),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Material(type: MaterialType.transparency, child: child),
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

/// The round tick of a task, with a 44 px touch area.
class RoundCheck extends StatelessWidget {
  final bool value;
  final VoidCallback onTap;
  final String label;
  const RoundCheck({super.key, required this.value, required this.onTap, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Semantics(
      container: true,
      button: true,
      checked: value,
      label: label,
      child: InkResponse(
        radius: 24,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: value ? c.ok : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(color: value ? c.ok : c.line2, width: 1.5),
              ),
              child: value ? SIcon('check', size: 15, color: c.paper) : null,
            ),
          ),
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

Future<String?> askText(BuildContext context,
    {required String title, String initial = '', String? hint, String ok = 'Kaydet', bool number = false}) {
  final ctl = TextEditingController(text: initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: initial.length);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: T.display(ctx, size: 19)),
      content: TextField(
        controller: ctl,
        autofocus: true,
        keyboardType: number ? TextInputType.number : null,
        inputFormatters:
            number ? [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)] : null,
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
