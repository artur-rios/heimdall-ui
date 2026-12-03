import 'package:material_ui/material_ui.dart';

import 'heimdall_mark.dart';
import 'waiting_list_form.dart';
import 'welcome_layout.dart';

/// The hero's colors: the brand blue in the light theme, its deep container in
/// the dark one, so the band stays dark enough for light text in both.
({Color background, Color foreground, Color deep}) heroColors(
  ColorScheme scheme,
) {
  final light = scheme.brightness == Brightness.light;
  final background = light ? scheme.primary : scheme.primaryContainer;

  return (
    background: background,
    foreground: light ? scheme.onPrimary : scheme.onPrimaryContainer,
    deep: Color.alphaBlend(
      scheme.shadow.withValues(alpha: light ? 0.38 : 0.45),
      background,
    ),
  );
}

/// The bar pinned at the top: the mark and name, and on a wide window the
/// page's links and its call to join.
class WelcomeTopBar extends StatelessWidget implements PreferredSizeWidget {
  const WelcomeTopBar({
    required this.onPlans,
    required this.onDocs,
    required this.onSignIn,
    required this.onJoin,
    this.docsKey,
    this.signInKey,
    this.joinKey,
    super.key,
  });

  final VoidCallback onPlans;
  final VoidCallback onDocs;
  final VoidCallback onSignIn;
  final VoidCallback onJoin;
  final Key? docsKey;
  final Key? signInKey;
  final Key? joinKey;

  @override
  Size get preferredSize => const Size.fromHeight(68);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final width = WelcomeWidth.of(MediaQuery.sizeOf(context).width);
    final wide = width == WelcomeWidth.expanded;

    return Material(
      color: scheme.surface,
      child: SafeArea(
        bottom: false,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: width.gutter),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: welcomeMaxWidth),
                child: Row(
                  children: <Widget>[
                    HeimdallMark(size: 34, background: scheme.primary),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        'Heimdall',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (wide) ...<Widget>[
                      TextButton(
                        onPressed: onPlans,
                        child: const Text('Plans'),
                      ),
                      TextButton(
                        key: docsKey,
                        onPressed: onDocs,
                        child: const Text('Documentation'),
                      ),
                      const SizedBox(width: 8),
                    ],
                    TextButton(
                      key: signInKey,
                      onPressed: onSignIn,
                      child: const Text('Sign in'),
                    ),
                    if (width != WelcomeWidth.compact) ...<Widget>[
                      const SizedBox(width: 8),
                      FilledButton(
                        key: joinKey,
                        style: welcomeButtonStyle(context).copyWith(
                          minimumSize: const WidgetStatePropertyAll<Size>(
                            Size(0, 42),
                          ),
                        ),
                        onPressed: onJoin,
                        child: const Text('Join the waiting list'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The first band: what Heimdall is, in a headline, and the two ways on.
class WelcomeHero extends StatelessWidget {
  const WelcomeHero({
    required this.headline,
    required this.onJoin,
    required this.onDocs,
    required this.joinKey,
    required this.docsKey,
    super.key,
  });

  final String headline;
  final VoidCallback onJoin;
  final VoidCallback onDocs;
  final Key joinKey;
  final Key docsKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = heroColors(theme.colorScheme);
    final width = WelcomeWidth.of(MediaQuery.sizeOf(context).width);
    final compact = width == WelcomeWidth.compact;

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.foreground.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: colors.foreground.withValues(alpha: 0.28),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.mark_email_unread_outlined,
                  size: 16,
                  color: colors.foreground,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Invite-only for now',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 28),
        Text(
          headline,
          style:
              (compact
                      ? theme.textTheme.displaySmall
                      : theme.textTheme.displayLarge)
                  ?.copyWith(
                    color: colors.foreground,
                    fontWeight: FontWeight.w800,
                    height: 1.08,
                    letterSpacing: compact ? -0.5 : -1.5,
                  ),
        ),
        const SizedBox(height: 24),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Text(
            'Accounts, two-factor and Google sign-in, roles and permissions, '
            'and the data-protection tools the law asks for — through one '
            'API, managed from one console.',
            style: theme.textTheme.titleLarge?.copyWith(
              color: colors.foreground.withValues(alpha: 0.88),
              fontWeight: FontWeight.w400,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 40),
        Wrap(
          spacing: 16,
          runSpacing: 12,
          children: <Widget>[
            FilledButton(
              key: joinKey,
              style: welcomeButtonStyle(
                context,
                background: colors.foreground,
                foreground: colors.background,
              ),
              onPressed: onJoin,
              child: const Text('Join the waiting list'),
            ),
            OutlinedButton.icon(
              key: docsKey,
              style: welcomeOutlinedStyle(
                context,
                foreground: colors.foreground,
              ),
              onPressed: onDocs,
              icon: const Icon(Icons.menu_book_outlined, size: 20),
              label: const Text('Read the documentation'),
            ),
          ],
        ),
      ],
    );

    return WelcomeBand(
      vertical: compact ? 64 : 112,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[colors.background, colors.deep],
      ),
      child: width == WelcomeWidth.expanded
          ? Row(
              children: <Widget>[
                Expanded(flex: 3, child: text),
                const SizedBox(width: 48),
                Expanded(flex: 2, child: _HeroArt(colors: colors)),
              ],
            )
          : text,
    );
  }
}

/// The mark, large, inside two soft rings.
class _HeroArt extends StatelessWidget {
  const _HeroArt({required this.colors});

  final ({Color background, Color foreground, Color deep}) colors;

  @override
  Widget build(BuildContext context) {
    Widget ring(double size, double alpha) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.foreground.withValues(alpha: alpha),
      ),
    );

    return ExcludeSemantics(
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            ring(380, 0.05),
            ring(290, 0.08),
            HeimdallMark(
              size: 220,
              background: colors.foreground.withValues(alpha: 0.12),
              shield: colors.foreground,
              keyhole: colors.background,
            ),
          ],
        ),
      ),
    );
  }
}

/// What Heimdall does, as tiles.
class WelcomeFeatures extends StatelessWidget {
  const WelcomeFeatures({required this.heading, super.key});

  final String heading;

  static const List<(IconData, String, String)> features =
      <(IconData, String, String)>[
        (
          Icons.login,
          'Sign-in done right',
          'Passwords, two-factor codes, Google sign-in and email verification, '
              'with lockouts, resets and tokens already handled.',
        ),
        (
          Icons.apps,
          'A scope for each app',
          'Each app gets its own users, roles and registration rules: open, '
              'invite-only or closed.',
        ),
        (
          Icons.key_outlined,
          'Permissions in the token',
          'Define permissions per scope and they arrive as claims in the JWT '
              'your app already reads.',
        ),
        (
          Icons.groups_outlined,
          'People and applications',
          'Manage people, owners and machine-to-machine applications from one '
              'console.',
        ),
        (
          Icons.verified_user_outlined,
          'Data protection built in',
          'Export, erasure, processing restriction and retention, ready for '
              'LGPD and GDPR requests.',
        ),
        (
          Icons.history,
          'A complete audit trail',
          'Every change is recorded with who made it and when, and the record '
              "can't be rewritten.",
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final width = WelcomeWidth.of(MediaQuery.sizeOf(context).width);
    final columns = switch (width) {
      WelcomeWidth.compact => 1,
      WelcomeWidth.medium => 2,
      WelcomeWidth.expanded => 3,
    };

    return Column(
      children: <Widget>[
        WelcomeSectionHeading(
          title: heading,
          subtitle:
              'One service for every app you build, so none of them has to '
              'build sign-in again.',
        ),
        const SizedBox(height: 48),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 20.0;
            final tileWidth =
                (constraints.maxWidth - gap * (columns - 1)) / columns;

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: <Widget>[
                for (final (icon, title, body) in features)
                  SizedBox(
                    width: tileWidth,
                    child: _FeatureTile(icon: icon, title: title, body: body),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(icon, color: scheme.onPrimaryContainer, size: 26),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// How a customer gets going, in three steps.
class WelcomeHowItWorks extends StatelessWidget {
  const WelcomeHowItWorks({required this.heading, super.key});

  final String heading;

  static const List<(String, String)> steps = <(String, String)>[
    (
      'Get a scope',
      'Once invited, you own a scope for your app, with its own users and '
          'rules.',
    ),
    (
      'Connect your app',
      "Your app signs people in through Heimdall's API and reads who they are "
          'from a standard JWT.',
    ),
    (
      'Manage everyone here',
      'Invite people, set roles and answer data requests from this console.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final compact =
        WelcomeWidth.of(MediaQuery.sizeOf(context).width) ==
        WelcomeWidth.compact;
    final items = <Widget>[
      for (final (index, (title, body)) in steps.indexed)
        _Step(number: index + 1, title: title, body: body),
    ];

    return Column(
      children: <Widget>[
        WelcomeSectionHeading(
          title: heading,
          subtitle: 'From invitation to signed-in users in three steps.',
        ),
        const SizedBox(height: 48),
        if (compact)
          Column(
            children: <Widget>[
              for (final item in items) ...<Widget>[
                item,
                if (item != items.last) const SizedBox(height: 32),
              ],
            ],
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final item in items) ...<Widget>[
                Expanded(child: item),
                if (item != items.last) const SizedBox(width: 32),
              ],
            ],
          ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.title, required this.body});

  final int number;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      children: <Widget>[
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.primary,
          ),
          child: Text(
            '$number',
            style: theme.textTheme.titleLarge?.copyWith(
              color: scheme.onPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          title,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          body,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}

/// The invite-only notice and the waiting-list form, on a card.
class WelcomeWaitingList extends StatelessWidget {
  const WelcomeWaitingList({required this.notice, super.key});

  final String notice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: scheme.outlineVariant),
            boxShadow: welcomeShadow(scheme, strength: 1.6),
          ),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: HeimdallMark(size: 56, background: scheme.primary),
                ),
                const SizedBox(height: 20),
                Text(
                  'Get your invitation',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  notice,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 28),
                const WaitingListForm(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A link in the footer.
typedef WelcomeFooterLink = (String label, VoidCallback onTap);

/// The closing band: the mark, and the page's links in columns.
class WelcomeFooter extends StatelessWidget {
  const WelcomeFooter({required this.columns, super.key});

  /// Each column's title and links.
  final List<(String, List<WelcomeFooterLink>)> columns;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Dark in both themes: the light theme's inverse surface, and the dark
    // theme's lowest one, so the page always ends on a dark band.
    final light = scheme.brightness == Brightness.light;
    final background = light
        ? scheme.inverseSurface
        : scheme.surfaceContainerLowest;
    final foreground = light ? scheme.onInverseSurface : scheme.onSurface;
    final accent = light ? scheme.inversePrimary : scheme.primary;
    final muted = foreground.withValues(alpha: 0.7);

    final brand = SizedBox(
      width: 280,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              HeimdallMark(
                size: 32,
                background: accent,
                shield: background,
                keyhole: accent,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  'Heimdall',
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Identity and sign-in for your apps.',
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
        ],
      ),
    );

    return WelcomeBand(
      color: background,
      vertical: 56,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 56,
            runSpacing: 32,
            children: <Widget>[
              brand,
              for (final (title, links) in columns)
                SizedBox(
                  width: 160,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title.toUpperCase(),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: muted,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final (label, onTap) in links)
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: foreground,
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 36),
                            alignment: Alignment.centerLeft,
                          ),
                          onPressed: onTap,
                          child: Text(label),
                        ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 40),
          Divider(color: foreground.withValues(alpha: 0.15), height: 1),
          const SizedBox(height: 20),
          Text(
            '© ${DateTime.now().year} Heimdall',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }
}
