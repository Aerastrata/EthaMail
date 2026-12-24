import 'package:flutter/material.dart';

import '../accounts.dart';
import '../api.dart';
import '../format.dart';
import '../models.dart';

/// Company logos by domain, fetched through the EthaMail server once per
/// session. Null means the sender has none (or is a personal address).
class SenderLogos {
  /// The account whose server session fetches logos.
  static Api? Function() apiOf = () => null;
  static final _cache = <String, Future<MemoryImage?>>{};

  /// Lookups that have finished, so a redrawn avatar shows its logo (or its
  /// initials) straight away instead of flashing while a future resolves.
  static final _done = <String, MemoryImage?>{};

  static bool isKnown(Address? a) => _done.containsKey(domainOf(a));
  static MemoryImage? known(Address? a) => _done[domainOf(a)];

  static String? domainOf(Address? a) {
    final addr = a?.address;
    if (addr == null || !addr.contains('@')) return null;
    return addr.split('@').last.toLowerCase();
  }

  static Future<MemoryImage?>? forAddress(Address? a) {
    final domain = domainOf(a);
    final client = apiOf();
    if (domain == null || client == null) return null;
    return _cache.putIfAbsent(domain, () async {
      MemoryImage? image;
      try {
        final bytes = await client.logo(domain);
        if (bytes != null) {
          image = MemoryImage(bytes);
          // Decode once up front so every avatar using it draws immediately.
          final ctx = _precacheContext;
          if (ctx != null && ctx.mounted) await precacheImage(image, ctx);
        }
      } catch (_) {
        image = null;
      }
      _done[domain] = image;
      return image;
    });
  }

  static BuildContext? _precacheContext;
}

/// A sender's company logo when they have one, otherwise their initials.
class Avatar extends StatelessWidget {
  const Avatar(this.address, {super.key, this.size = 38, this.logo = true});
  final Address? address;
  final double size;

  /// Look up a company logo (off for the signed-in user's own avatar).
  final bool logo;

  @override
  Widget build(BuildContext context) {
    final initialsAvatar = _Initials(address: address, size: size);
    if (!logo) return initialsAvatar;
    SenderLogos._precacheContext = context;
    if (SenderLogos.isKnown(address)) {
      final image = SenderLogos.known(address);
      return image == null ? initialsAvatar : _logo(image, initialsAvatar);
    }
    final future = SenderLogos.forAddress(address);
    if (future == null) return initialsAvatar;
    return FutureBuilder<MemoryImage?>(
      future: future,
      builder: (context, snap) {
        final image = snap.data;
        return image == null ? initialsAvatar : _logo(image, initialsAvatar);
      },
    );
  }

  /// The logo itself, filling the same square every avatar uses.
  Widget _logo(MemoryImage image, Widget fallback) => SizedBox.square(
    dimension: size,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.22),
      child: Image(
        image: image,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback,
      ),
    ),
  );
}

class _Initials extends StatelessWidget {
  const _Initials({required this.address, required this.size});
  final Address? address;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hue = hueFor(address?.address ?? address?.name ?? '?');
    final bg = HSLColor.fromAHSL(1, hue, 0.45, dark ? 0.24 : 0.88).toColor();
    final fg = HSLColor.fromAHSL(1, hue, 0.6, dark ? 0.78 : 0.32).toColor();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Text(
        initials(address),
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w600,
          fontSize: size * 0.36,
        ),
      ),
    );
  }
}

/// Your own picture for an account: the photo you chose, else initials.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar(this.profile, {super.key, this.size = 34});
  final Profile? profile;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final photo = p?.photo;
    if (photo != null) {
      return ClipOval(
        child: Image.memory(
          photo,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    }
    return _Initials(
      address: Address(name: p?.name, address: p?.email),
      size: size,
    );
  }
}

/// Stacked pictures for the combined inbox.
class AllAccountsAvatar extends StatelessWidget {
  const AllAccountsAvatar(this.profiles, {super.key, this.size = 34});
  final List<Profile> profiles;
  final double size;

  @override
  Widget build(BuildContext context) {
    final shown = profiles.take(2).toList();
    if (shown.length < 2) {
      return ProfileAvatar(shown.isEmpty ? null : shown.first, size: size);
    }
    final small = size * 0.72;
    final ring = Theme.of(context).scaffoldBackgroundColor;
    Widget pic(Profile p) => Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: ring, width: 1.5),
      ),
      child: ProfileAvatar(p, size: small),
    );
    return SizedBox.square(
      dimension: size,
      child: Stack(
        children: [
          Positioned(left: 0, top: 0, child: pic(shown[1])),
          Positioned(right: 0, bottom: 0, child: pic(shown[0])),
        ],
      ),
    );
  }
}
