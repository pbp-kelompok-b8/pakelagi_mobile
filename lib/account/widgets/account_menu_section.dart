import 'package:flutter/material.dart';

/// Kartu menu akun mengikuti template, tanpa ukuran layar tetap.
class AccountMenuSection extends StatelessWidget {
  const AccountMenuSection({
    super.key,
    required this.title,
    required this.children,
  });
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: const TextStyle(
              color: Color(0xFF847B6F),
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: .88,
            ),
          ),
        ),
        Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: Color(0xFFECE5D9)),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: Color(0xFFECE5D9)),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class AccountMenuItem extends StatelessWidget {
  const AccountMenuItem({
    super.key,
    required this.label,
    required this.icon,
    this.onTap,
    this.trailing,
    this.danger = false,
    this.subtitle,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool danger;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final color = danger ? const Color(0xFFB93A2C) : const Color(0xFF1D1A16);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      minVerticalPadding: 10,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: danger ? const Color(0xFFFCEDEB) : const Color(0xFFF5F0E8),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          color: onTap == null ? const Color(0xFF847B6F) : color,
          size: 20,
        ),
      ),
      title: Text(
        label,
        style: TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: const TextStyle(fontSize: 11, color: Color(0xFF847B6F)),
            ),
      trailing:
          trailing ??
          const Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: Color(0xFF847B6F),
          ),
      onTap: onTap,
      enabled: onTap != null,
    );
  }
}
