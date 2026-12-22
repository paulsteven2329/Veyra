import 'package:flutter/widgets.dart';

import 'signal.dart';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.name,
    required this.detail,
    required this.accent,
    required this.foreground,
    required this.secondary,
    required this.base,
    required this.avatar,
    this.bio = '',
    this.edit,
  });
  final String name, detail, bio;
  final Color accent, foreground, secondary, base;
  final Widget avatar;
  final Widget? edit;
  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: base,
      borderRadius: BorderRadius.circular(26),
    ),
    child: Column(
      children: [
        SizedBox(
          height: 142,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Positioned(
                left: 0,
                right: 0,
                height: 96,
                child: const SignalArt(mark: false),
              ),
              Positioned(
                top: 44,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: base,
                  ),
                  child: ClipOval(child: avatar),
                ),
              ),
              if (edit != null)
                Positioned(
                  top: 8,
                  right: 8,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color.alphaBlend(
                        accent.withValues(alpha: .08),
                        base,
                      ),
                    ),
                    child: edit!,
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            name,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 23,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            detail,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              color: secondary,
            ),
          ),
        ),
        if (bio.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Text(
              bio,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                color: foreground,
              ),
            ),
          ),
        const SizedBox(height: 20),
      ],
    ),
  );
}
