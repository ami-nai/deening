import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

const _pillBorder = Color(0xFFE2E5EA);
const _pillHint = Color(0xFF9AA1AB);
const _pillInk = Color(0xFF0B0B0C);

/// Rounded "pill" input used on the auth screens: a leading icon, inline
/// hint text, and an optional visibility toggle for passwords.
class CustomTextField extends StatefulWidget {
  final String label;
  final String? hintText;
  final TextEditingController? controller;
  final TextInputType keyboardType;
  final bool isPassword;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final void Function(String)? onSubmitted;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final int maxLines;
  final int? maxLength;
  final bool readOnly;
  final VoidCallback? onTap;
  final TextInputAction? textInputAction;
  final bool autofocus;

  const CustomTextField({
    required this.label,
    this.hintText,
    this.controller,
    this.keyboardType = TextInputType.text,
    this.isPassword = false,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.prefixIcon,
    this.suffixIcon,
    this.maxLines = 1,
    this.maxLength,
    this.readOnly = false,
    this.onTap,
    this.textInputAction,
    this.autofocus = false,
    Key? key,
  }) : super(key: key);

  @override
  State<CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<CustomTextField> {
  late bool _obscureText;

  @override
  void initState() {
    super.initState();
    _obscureText = widget.isPassword;
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    return Semantics(
      label: label,
      textField: true,
      child: TextFormField(
        controller: widget.controller,
        keyboardType: widget.keyboardType,
        obscureText: _obscureText,
        validator: widget.validator,
        onChanged: widget.onChanged,
        onFieldSubmitted: widget.onSubmitted,
        maxLines: _obscureText ? 1 : widget.maxLines,
        maxLength: widget.maxLength,
        readOnly: widget.readOnly,
        onTap: widget.onTap,
        textInputAction: widget.textInputAction,
        autofocus: widget.autofocus,
        style: const TextStyle(fontSize: 13.5, color: _pillInk),
        decoration: InputDecoration(
          hintText: widget.hintText ?? label,
          hintStyle: const TextStyle(
            fontSize: 13.5,
            color: _pillHint,
            fontWeight: FontWeight.w400,
          ),
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          counterText: '',
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          prefixIcon: widget.prefixIcon == null
              ? null
              : IconTheme(
                  data: const IconThemeData(color: Color(0xFF3A4048), size: 19),
                  child: widget.prefixIcon!,
                ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 44,
            minHeight: 44,
          ),
          suffixIcon: widget.isPassword
              ? IconButton(
                  onPressed: () => setState(() => _obscureText = !_obscureText),
                  icon: Icon(
                    _obscureText
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 19,
                    color: const Color(0xFF6B7178),
                  ),
                  tooltip: _obscureText ? 'Show password' : 'Hide password',
                )
              : widget.suffixIcon,
          suffixIconConstraints: const BoxConstraints(
            minWidth: 44,
            minHeight: 44,
          ),
          border: _border(_pillBorder),
          enabledBorder: _border(_pillBorder),
          focusedBorder: _border(_pillInk, width: 1.4),
          errorBorder: _border(AppColors.error),
          focusedErrorBorder: _border(AppColors.error, width: 1.4),
        ),
      ),
    );
  }

  OutlineInputBorder _border(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(28),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
