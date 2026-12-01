import 'package:flutter/material.dart';
import 'easy_auth_core.dart';

String resolveAuthText(
  BuildContext context,
  String source, {
  Map<String, Object?> args = const {},
}) {
  final resolver = EasyAuth().isInitialized
      ? EasyAuth().config.textResolver
      : null;
  final template = resolver?.call(context, source) ?? source;
  return template.replaceAllMapped(
    RegExp(r'\{([A-Za-z][A-Za-z0-9_]*)\}'),
    (m) => args.containsKey(m[1]) ? '${args[m[1]]}' : m[0]!,
  );
}

/// Host-localized SDK interface text. Account values remain ordinary Text.
class AuthLocalizedText extends StatelessWidget {
  const AuthLocalizedText(
    this.data, {
    super.key,
    this.args = const {},
    this.style,
    this.textAlign,
    this.maxLines,
    this.softWrap,
    this.overflow,
  });
  final String data;
  final Map<String, Object?> args;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final bool? softWrap;
  final TextOverflow? overflow;
  @override
  Widget build(BuildContext context) => Text(
    resolveAuthText(context, data, args: args),
    style: style,
    textAlign: textAlign,
    maxLines: maxLines,
    softWrap: softWrap,
    overflow: overflow,
  );
}
