import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/format_rupiah.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? topAccentColor;
  final Color? backgroundColor;
  final Color? borderColor;
  final double radius;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.topAccentColor,
    this.backgroundColor,
    this.borderColor,
    this.radius = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (topAccentColor != null)
            Container(
              height: 6,
              decoration: BoxDecoration(
                color: topAccentColor,
              ),
            ),
          Padding(
            padding: padding,
            child: child,
          ),
        ],
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  final String label;
  final Color textColor;
  final Color bgColor;
  final Color borderColor;
  final bool showDot;
  final Color? dotColor;

  const StatusPill({
    super.key,
    required this.label,
    required this.textColor,
    required this.bgColor,
    required this.borderColor,
    this.showDot = false,
    this.dotColor,
  });

  factory StatusPill.green(String label, {bool showDot = true}) => StatusPill(
        label: label,
        textColor: AppColors.green,
        bgColor: AppColors.greenBg,
        borderColor: AppColors.greenBorder,
        showDot: showDot,
        dotColor: AppColors.greenChart,
      );

  factory StatusPill.red(String label, {bool showDot = true}) => StatusPill(
        label: label,
        textColor: AppColors.redDark,
        bgColor: AppColors.redBg,
        borderColor: AppColors.redBorder,
        showDot: showDot,
        dotColor: AppColors.red,
      );

  factory StatusPill.amber(String label, {bool showDot = false}) => StatusPill(
        label: label,
        textColor: AppColors.amber,
        bgColor: AppColors.amberBg,
        borderColor: AppColors.amberBorder,
        showDot: showDot,
        dotColor: AppColors.amber,
      );

  factory StatusPill.purple(String label) => const StatusPill(
        label: '',
        textColor: AppColors.purple,
        bgColor: AppColors.purpleLight,
        borderColor: AppColors.purpleBorder,
      )._withLabel(label);

  factory StatusPill.neutral(String label) => StatusPill(
        label: label,
        textColor: AppColors.slate700,
        bgColor: AppColors.borderLight,
        borderColor: AppColors.border,
      );

  StatusPill _withLabel(String l) => StatusPill(
        label: l,
        textColor: textColor,
        bgColor: bgColor,
        borderColor: borderColor,
        showDot: showDot,
        dotColor: dotColor,
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: dotColor ?? textColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class SmallPillButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color bgColor;
  final Color textColor;
  final Color borderColor;

  const SmallPillButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.bgColor = Colors.white,
    this.textColor = AppColors.ink,
    this.borderColor = AppColors.border,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: textColor),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RupiahInputBox extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final Color? borderColor;
  final ValueChanged<String>? onChanged;

  const RupiahInputBox({
    super.key,
    required this.controller,
    this.hint = '0',
    this.borderColor,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor ?? AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.payments_outlined, size: 20, color: AppColors.muted),
          const SizedBox(width: 10),
          const Text(
            'Rp',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              inputFormatters: [IdrInputFormatter()],
              onChanged: onChanged,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
              decoration: InputDecoration(
                hintText: hint,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: const Text(
              'IDR',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.slate700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
