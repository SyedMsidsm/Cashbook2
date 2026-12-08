import 'package:material_ui/material_ui.dart';

/// The colors and icons an account can be given. An account stores the number
/// of its choice; null means none was chosen.
const accountColors = [
  Color(0xFF1E6FD9),
  Color(0xFF2E9E5B),
  Color(0xFFD93A3A),
  Color(0xFFE08A1E),
  Color(0xFF8A4FD6),
  Color(0xFF1AA6A6),
  Color(0xFFD9477F),
  Color(0xFF8B5E3C),
];

const accountIcons = [
  Icons.account_balance_wallet_outlined,
  Icons.home_outlined,
  Icons.storefront_outlined,
  Icons.school_outlined,
  Icons.shopping_cart_outlined,
  Icons.savings_outlined,
  Icons.directions_car_outlined,
  Icons.favorite_border,
];

/// A small round mark with the account's color and icon; nothing if neither
/// was chosen.
class AccountDot extends StatelessWidget {
  const AccountDot({super.key, this.color, this.icon, this.size = 28});
  final int? color;
  final int? icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (color == null && icon == null) return const SizedBox.shrink();
    final fill = color == null
        ? Theme.of(context).colorScheme.outline
        : accountColors[color!.clamp(0, accountColors.length - 1)];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      child: icon == null
          ? null
          : Icon(
              accountIcons[icon!.clamp(0, accountIcons.length - 1)],
              size: size * 0.6,
              color: Colors.white,
            ),
    );
  }
}
