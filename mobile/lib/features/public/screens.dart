import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app.dart';

class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  static final _howKey = GlobalKey();

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  void _openPublicPage(String page) {
    if (page == 'get-started') {
      context.push('/register');
      return;
    }
    if (page == 'about') {
      context.push('/about');
      return;
    }
    final target = LandingScreen._howKey.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
            sliver: SliverList.list(
              children: [
                Row(
                  children: [
                    const Icon(Icons.spa_outlined, color: forest),
                    const SizedBox(width: 8),
                    const Text(
                      'DravyaSetu',
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 20,
                        color: ink,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => context.push('/login'),
                      child: const Text('Sign in'),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'More navigation',
                      onSelected: _openPublicPage,
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: 'about',
                          child: Text('Our approach'),
                        ),
                        PopupMenuItem(
                          value: 'how',
                          child: Text('How it works'),
                        ),
                        PopupMenuItem(
                          value: 'get-started',
                          child: Text('Get started'),
                        ),
                      ],
                      icon: const Icon(Icons.more_horiz),
                    ),
                  ],
                ),
                const SizedBox(height: 38),
                const Text(
                  'A CLOSER LOOK STARTS HERE',
                  style: TextStyle(
                    color: sage,
                    fontSize: 11,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Every plant has a story to discover.',
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(fontSize: 40),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Explore medicinal plants through thoughtful AI identification and knowledge grounded in trusted sources.',
                  style: TextStyle(color: muted, height: 1.6),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => context.push('/register'),
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('Begin exploring'),
                ),
                TextButton.icon(
                  onPressed: () => context.push('/about'),
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('Discover DravyaSetu'),
                ),
                const SizedBox(height: 10),
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.verified_outlined, size: 18, color: forest),
                    SizedBox(width: 9),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'Designed for careful exploration\n',
                              style: TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(
                              text: 'Clear sources. Honest uncertainty.',
                              style: TextStyle(color: muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    height: 300,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        SvgPicture.asset(
                          'assets/images/medicinal-leaves-hero.svg',
                          fit: BoxFit.cover,
                          semanticsLabel: 'Sunlight passing through the leaves of a medicinal plant',
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x00000000), Color(0x770d1e17)],
                            ),
                          ),
                        ),
                        const Positioned(
                          left: 16,
                          bottom: 16,
                          child: Text(
                            'A closer look',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Positioned(
                          right: 14,
                          top: 14,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: paper.withValues(alpha: .92),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.local_florist_outlined,
                                  size: 18,
                                  color: forest,
                                ),
                                SizedBox(width: 7),
                                Text(
                                  'Rooted in knowledge',
                                  style: TextStyle(
                                    color: forest,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 30),
                const Divider(),
                const Text(
                  'ONE PLACE TO',
                  style: TextStyle(
                    color: sage,
                    letterSpacing: 1.3,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 14),
                const Wrap(
                  spacing: 14,
                  runSpacing: 12,
                  children: [
                    _TrustItem(icon: Icons.eco_outlined, label: 'Identify'),
                    _TrustItem(
                      icon: Icons.menu_book_outlined,
                      label: 'Explore',
                    ),
                    _TrustItem(icon: Icons.chat_bubble_outline, label: 'Ask'),
                    _TrustItem(icon: Icons.graphic_eq, label: 'Listen'),
                  ],
                ),
                const SizedBox(height: 30),
                KeyedSubtree(
                  key: LandingScreen._howKey,
                  child: const SizedBox(),
                ),
                const Text(
                  'A MORE GROUNDED WAY TO EXPLORE',
                  style: TextStyle(
                    color: sage,
                    letterSpacing: 1.1,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'From the leaf in your hand to knowledge that lasts.',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontSize: 28),
                ),
                const SizedBox(height: 14),
                const Text(
                  'DravyaSetu brings plant identification and botanical knowledge into one considered experience. Start with an image, browse the supported catalogue, or ask a question in your language.',
                  style: TextStyle(color: muted, height: 1.6),
                ),
                const SizedBox(height: 22),
                _feature(
                  context,
                  '01 / IDENTIFY',
                  'Look closer',
                  'Submit one or more plant images and review the returned match, alternatives, and visual explanation.',
                  'Explore identification',
                ),
                _feature(
                  context,
                  '02 / EXPLORE',
                  'Find your plant',
                  'Search the supported plant catalogue by common, scientific, regional name, or shared plant code.',
                  'Browse the library',
                ),
                _feature(
                  context,
                  '03 / ASK',
                  'Learn in your language',
                  'Ask the knowledge assistant in English, Hindi, Kannada, or Tamil, with optional spoken replies.',
                  'Meet the assistant',
                ),
                const SizedBox(height: 24),
                const Text(
                  'Curiosity is a good place to start.',
                  style: TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 25,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => context.push('/register'),
                  child: const Text('Create your account'),
                ),
                const SizedBox(height: 28),
                const Divider(),
                const SizedBox(height: 10),
                const Text(
                  'DravyaSetu',
                  style: TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 21,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Connecting botanical knowledge with the people who need it.',
                  style: TextStyle(color: muted, height: 1.5),
                ),
                const SizedBox(height: 18),
                const Text(
                  'EXPLORE',
                  style: TextStyle(
                    color: sage,
                    fontSize: 10,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => context.push('/about'),
                        child: const Text('About DravyaSetu'),
                      ),
                    ),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: _openApiDocs,
                        icon: const Icon(Icons.open_in_new, size: 15),
                        label: const Text('API documentation'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'ACCESS',
                  style: TextStyle(
                    color: sage,
                    fontSize: 10,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => context.push('/login'),
                        child: const Text('Sign in'),
                      ),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: () => context.push('/register'),
                        child: const Text('Create account'),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 28),
                const Text(
                  '© 2026 DravyaSetu · Built around curiosity and care.',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> _openApiDocs() async {
    final opened = await launchUrl(
      Uri.parse(
        'https://dravyasetu-backend.onrender.com/api/v1/swagger-ui/index.html',
      ),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('API documentation could not be opened.')),
      );
    }
  }

  static Widget _feature(
    BuildContext context,
    String kicker,
    String title,
    String body,
    String action,
  ) => Card(
    color: paper,
    elevation: 0,
    shape: const RoundedRectangleBorder(side: BorderSide(color: line)),
    margin: const EdgeInsets.symmetric(vertical: 6),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            kicker,
            style: const TextStyle(
              color: sage,
              fontSize: 10,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(body, style: const TextStyle(color: muted, height: 1.5)),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => context.push('/register'),
            icon: const Icon(Icons.arrow_forward, size: 14),
            label: Text(action),
          ),
        ],
      ),
    ),
  );
}

class _TrustItem extends StatelessWidget {
  const _TrustItem({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: forest, size: 16),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(color: ink, fontSize: 13)),
    ],
  );
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
        children: [
          Row(
            children: [
              const Icon(Icons.spa_outlined, color: forest),
              const SizedBox(width: 8),
              const Text(
                'DravyaSetu',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 20,
                  color: ink,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => context.push('/login'),
                child: const Text('Sign in'),
              ),
              IconButton(
                tooltip: 'Home',
                onPressed: () => context.push('/'),
                icon: const Icon(Icons.home_outlined),
              ),
            ],
          ),
          const SizedBox(height: 28),
          const Text(
            'ABOUT DRAVYASETU',
            style: TextStyle(color: sage, letterSpacing: 1.3, fontSize: 11),
          ),
          const SizedBox(height: 12),
          Text(
            'Botanical knowledge, made more accessible.',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontSize: 36),
          ),
          const SizedBox(height: 16),
          const Text(
            'DravyaSetu is a medicinal plant identification and knowledge platform. It brings computer vision and a source-grounded knowledge assistant together behind one clear, careful interface.',
            style: TextStyle(color: muted, height: 1.65),
          ),
          const Divider(height: 38),
          const Text(
            'OUR PRINCIPLE',
            style: TextStyle(color: sage, letterSpacing: 1.2, fontSize: 11),
          ),
          const SizedBox(height: 10),
          Text(
            'Useful technology should know its limits.',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontSize: 27),
          ),
          const SizedBox(height: 16),
          const Text(
            'Plant identification can be difficult. Similar-looking species, lighting, image quality, and unfamiliar plant parts all matter. DravyaSetu presents the backend’s result as returned, including when it cannot identify an image confidently.',
            style: TextStyle(color: muted, height: 1.65),
          ),
          const SizedBox(height: 14),
          const Text(
            'The platform supports exploration of a defined medicinal plant catalogue and questions answered with sources when provided by the knowledge service. It is a learning aid, not a diagnostic tool or substitute for expert advice.',
            style: TextStyle(color: muted, height: 1.65),
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: () => context.push('/register'),
            child: const Text('Explore DravyaSetu'),
          ),
          const SizedBox(height: 32),
          const Divider(),
          const SizedBox(height: 12),
          const Text(
            'DravyaSetu',
            style: TextStyle(fontFamily: 'Georgia', fontSize: 21, color: ink),
          ),
          const SizedBox(height: 7),
          const Text(
            'Connecting botanical knowledge with the people who need it.',
            style: TextStyle(color: muted, height: 1.5),
          ),
          const SizedBox(height: 15),
          TextButton(
            onPressed: () => context.push('/login'),
            child: const Text('Sign in'),
          ),
          TextButton(
            onPressed: () => context.push('/register'),
            child: const Text('Create account'),
          ),
          TextButton.icon(
            onPressed: () async {
              await launchUrl(
                Uri.parse(
                  'https://dravyasetu-backend.onrender.com/api/v1/swagger-ui/index.html',
                ),
                mode: LaunchMode.externalApplication,
              );
            },
            icon: const Icon(Icons.open_in_new, size: 15),
            label: const Text('API documentation'),
          ),
          const Text(
            'AI-assisted identification is informational and not medical advice. Always verify plant identity with a qualified expert.',
            style: TextStyle(color: muted, fontSize: 12, height: 1.5),
          ),
          const SizedBox(height: 12),
          const Text(
            '© 2026 DravyaSetu · Built around curiosity and care.',
            style: TextStyle(color: muted, fontSize: 11),
          ),
        ],
      ),
    ),
  );
}
