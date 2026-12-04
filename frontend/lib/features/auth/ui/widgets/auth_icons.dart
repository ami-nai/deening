import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Asset-backed icons shared by the authentication screens.
class AuthIcons {
  static const String _base = 'assets/icons';

  static const String person = '$_base/person.svg';
  static const String email = '$_base/email.svg';
  static const String password = '$_base/password.svg';
  static const String send = '$_base/send.svg';

  /// Renders [asset] at [size], optionally tinted.
  static Widget icon(
    String asset, {
    double height = 18,
    Color? color,
  }) {
    final picture = SvgPicture.asset(
      asset,
      height: height,
      fit: BoxFit.contain,
      colorFilter:
          color == null ? null : ColorFilter.mode(color, BlendMode.srcIn),
    );
    return SizedBox(width: height * 1.2, child: Center(child: picture));
  }
}
