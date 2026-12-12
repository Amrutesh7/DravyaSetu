import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/app.dart';

class PageFrame extends StatelessWidget {
  const PageFrame({
    super.key,
    required this.title,
    this.kicker,
    this.subtitle,
    this.trailing,
    required this.child,
  });
  final String title;
  final String? kicker, subtitle;
  final Widget? trailing, child;
  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
        sliver: SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (kicker != null)
                Text(
                  kicker!,
                  style: const TextStyle(
                    color: sage,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.35,
                  ),
                ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontSize: 29),
                    ),
                  ),
                  if (trailing != null) trailing!,
                  IconButton(
                    tooltip: 'Profile',
                    onPressed: () => context.push('/profile'),
                    icon: const Icon(
                      Icons.account_circle_outlined,
                      color: forest,
                    ),
                  ),
                ],
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 7),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    color: muted,
                    height: 1.5,
                    fontSize: 13,
                  ),
                ),
              ],
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
      if (child != null)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          sliver: SliverToBoxAdapter(child: child),
        ),
    ],
  );
}

Widget brandMark() => Container(
  width: 36,
  height: 36,
  decoration: const BoxDecoration(
    shape: BoxShape.circle,
    color: Color(0xffe4ebdf),
  ),
  child: const Icon(Icons.spa_outlined, color: forest),
);
Widget field(
  String label,
  TextEditingController c, {
  bool secret = false,
  String? hint,
  TextInputType? type,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: TextField(
    controller: c,
    obscureText: secret,
    keyboardType: type,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(4)),
      ),
      filled: true,
      fillColor: Colors.white,
    ),
  ),
);
Widget messageBox(String text, {bool error = true}) => Container(
  width: double.infinity,
  padding: const EdgeInsets.all(12),
  margin: const EdgeInsets.symmetric(vertical: 8),
  decoration: BoxDecoration(
    color: error ? const Color(0xfffff3ef) : const Color(0xfff0f5ec),
    border: Border.all(
      color: error ? const Color(0xffe9d4ca) : const Color(0xffcbdac6),
    ),
  ),
  child: Text(
    text,
    style: TextStyle(color: error ? terra : forest, fontSize: 13),
  ),
);
Widget detailRow(String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 8),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label.toUpperCase(),
        style: const TextStyle(color: sage, fontSize: 10, letterSpacing: 1),
      ),
      const SizedBox(height: 4),
      Text(value, style: const TextStyle(fontSize: 15)),
    ],
  ),
);
