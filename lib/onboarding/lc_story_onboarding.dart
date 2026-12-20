import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

class LCStoryOnboardingPage extends StatefulWidget {
  final WidgetBuilder nextPageBuilder;
  const LCStoryOnboardingPage({super.key, required this.nextPageBuilder});
  @override
  State<LCStoryOnboardingPage> createState() => _LCStoryOnboardingPageState();
}

enum _Kind { welcome, dialogue, video, task, quickHelp, gym, friends, finish }

class _Step {
  final _Kind kind;
  final String? text;
  final String? video;
  const _Step(this.kind, {this.text, this.video});
}

class _LCStoryOnboardingPageState extends State<LCStoryOnboardingPage>
    with SingleTickerProviderStateMixin {
  static const bear = 'assets/images/lc-bear.webp';
  static const steps = <_Step>[
    _Step(_Kind.welcome),
    _Step(_Kind.video, video: 'assets/videos/01-party.mp4',
      text: 'Ever wanted to join a conversation, but didn’t know what to say?'),
    _Step(_Kind.dialogue, text: 'Sometimes, all you need is a little help getting things started.'),
    _Step(_Kind.video, video: 'assets/videos/02-notification.mp4'),
    _Step(_Kind.video, video: 'assets/videos/03-popup.mp4'),
    _Step(_Kind.video, video: 'assets/videos/04-nudges.mp4',
      text: 'A few little nudges can help calm those nerves and keep the conversation going.'),
    _Step(_Kind.task, text: 'You don’t need the perfect opening line. Just start with something simple.'),
    _Step(_Kind.video, video: 'assets/videos/05-freeze.mp4',
      text: 'But what if you freeze after that opening line?'),
    _Step(_Kind.video, video: 'assets/videos/06-quickhelp.mp4',
      text: 'Don’t worry. A little guidance can help you find your next step.'),
    _Step(_Kind.quickHelp, text: 'Quick Help gives you ideas for the moments when a conversation feels difficult.'),
    _Step(_Kind.video, video: 'assets/videos/07-after.mp4',
      text: 'See? It doesn’t have to be perfect. Every little conversation is a step forward.'),
    _Step(_Kind.dialogue, text: 'What if you could build your social muscle beforehand?'),
    _Step(_Kind.gym, text: 'Practising little moments can make the next conversation feel easier.'),
    _Step(_Kind.dialogue, text: 'But wait… who do you approach when you want to hang out or share something?'),
    _Step(_Kind.friends, text: 'That’s where Let’s Connect comes in. Discover which connections you could grow closer to, based on your previous interactions.'),
    _Step(_Kind.finish),
  ];

  int index = 0, videoGeneration = 0;
  VideoPlayerController? video;
  bool videoReady = false, videoFailed = false, soundOn = true;
  bool videoAdvanced = false, advancing = false, gymRevealed = false;
  String? gymAnswer;
  late final AnimationController float;
  _Step get step => steps[index];
  bool get isVideo => step.kind == _Kind.video;

  @override
  void initState() {
    super.initState();
    float = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))
      ..repeat(reverse: true);
    WidgetsBinding.instance.addPostFrameCallback((_) => prepareVideo());
  }

  @override
  void dispose() {
    videoGeneration++;
    video?.removeListener(videoTick);
    video?.dispose();
    float.dispose();
    super.dispose();
  }

  Future<void> prepareVideo() async {
    if (!isVideo || !mounted) return;
    final generation = ++videoGeneration;
    final previous = video;
    video = null;
    previous?.removeListener(videoTick);
    await previous?.dispose();
    if (!mounted || generation != videoGeneration) return;
    setState(() { videoReady = false; videoFailed = false; videoAdvanced = false; });

    final controller = VideoPlayerController.asset(step.video!);
    video = controller;
    controller.addListener(videoTick);
    try {
      await controller.initialize();
      if (!mounted || generation != videoGeneration) {
        await controller.dispose();
        return;
      }
      await controller.setLooping(false);
      await controller.setVolume(soundOn ? 1 : 0);
      setState(() => videoReady = true);
      await controller.play();
    } catch (_) {
      if (mounted && generation == videoGeneration) setState(() => videoFailed = true);
    }
  }

  void videoTick() {
    final v = video?.value;
    if (!mounted || v == null || !v.isInitialized || videoAdvanced) return;
    if (v.duration > Duration.zero &&
        v.position >= v.duration - const Duration(milliseconds: 180)) {
      videoAdvanced = true;
      Future<void>.delayed(const Duration(milliseconds: 450), next);
    }
  }

  Future<void> next() async {
    if (!mounted || advancing) return;
    advancing = true;
    videoGeneration++;
    final old = video;
    video = null;
    old?.removeListener(videoTick);
    await old?.pause();
    await old?.dispose();
    if (!mounted) return;
    if (index == steps.length - 1) {
      await finish();
      return;
    }
    setState(() {
      index++;
      gymAnswer = null;
      gymRevealed = false;
      videoReady = false;
      videoFailed = false;
      videoAdvanced = false;
      advancing = false;
    });
    if (isVideo) await prepareVideo();
  }

  Future<void> finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('lc_story_onboarding_v1_completed', true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 550),
      pageBuilder: (routeContext, _, __) => widget.nextPageBuilder(routeContext),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  Future<void> toggleSound() async {
    setState(() => soundOn = !soundOn);
    await video?.setVolume(soundOn ? 1 : 0);
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 720;
    return Scaffold(
      backgroundColor: const Color(0xFF003F32),
      body: Stack(fit: StackFit.expand, children: [
        const _AuroraBackground(),
        SafeArea(child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 420),
          child: KeyedSubtree(key: ValueKey(index), child: buildStep(compact)),
        )),
      ]),
    );
  }

  Widget buildStep(bool compact) {
    switch (step.kind) {
      case _Kind.welcome: return welcome(compact);
      case _Kind.dialogue: return dialogue(compact);
      case _Kind.video: return videoScreen(compact);
      case _Kind.task: return demo(compact, 'What could you say?', taskContent(), 'Got it');
      case _Kind.quickHelp: return demo(compact, 'A little help, right when you need it.', quickHelpContent(), 'Continue');
      case _Kind.gym: return demo(compact, 'Conversation Gym', gymContent(), 'Continue');
      case _Kind.friends: return demo(compact, 'Grow the connections you already have.', friendsContent(), 'Continue');
      case _Kind.finish: return finishScreen(compact);
    }
  }

  Widget welcome(bool compact) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(children: [
      const Spacer(flex: 2),
      bubble('Hello! Welcome!\nLet me show you around.', compact ? 30 : 34),
      const Spacer(),
      bearImage(compact ? 235 : 275),
      const Spacer(),
      button('Let’s begin', next, icon: Icons.play_arrow_rounded),
      const SizedBox(height: 12),
      TextButton(onPressed: () async { await toggleSound(); await next(); },
        child: const Text('start without sound', style: TextStyle(
          color: Colors.white, decoration: TextDecoration.underline,
          fontSize: 16, fontWeight: FontWeight.w600))),
    ]),
  );

  Widget dialogue(bool compact) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
    child: Column(children: [
      const Spacer(), bubble(step.text ?? '', compact ? 25 : 29),
      const Spacer(), bearImage(compact ? 230 : 275),
      const Spacer(), button('Continue', next),
    ]),
  );

  Widget videoScreen(bool compact) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
    child: Column(children: [
      Row(children: [
        counter(), const Spacer(),
        IconButton(onPressed: toggleSound,
          icon: Icon(soundOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
            color: Colors.white)),
        TextButton(onPressed: next,
          child: const Text('Continue', style: TextStyle(color: Colors.white))),
      ]),
      if (step.text != null) ...[
        const SizedBox(height: 6), bubble(step.text!, compact ? 19 : 22),
      ],
      const Spacer(),
      Expanded(flex: 6, child: Center(
        child: videoReady && video != null
          ? ClipRRect(borderRadius: BorderRadius.circular(24),
              child: AspectRatio(aspectRatio: video!.value.aspectRatio, child: VideoPlayer(video!)))
          : videoFailed
            ? Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.videocam_off_rounded, color: Colors.white70, size: 42),
                const Text('This clip couldn’t be loaded.', style: TextStyle(color: Colors.white)),
                TextButton(onPressed: next, child: const Text('Continue')),
              ])
            : const CircularProgressIndicator(color: Color(0xFF9BF7C6)),
      )),
      const Spacer(),
      if (videoReady && video != null) VideoProgressIndicator(video!,
        allowScrubbing: true, colors: const VideoProgressColors(
          playedColor: Color(0xFF9BF7C6), bufferedColor: Colors.white38,
          backgroundColor: Colors.white24)),
      const SizedBox(height: 14),
      if (step.text == null) bearImage(compact ? 78 : 96),
    ]),
  );

  Widget taskContent() {
    const lines = [
      'Hey! How do you know everyone here?',
      'Have you been to one of these before?',
      'I like the music here. Do you know who it is?',
    ];
    return Column(children: [
      panel('You want to join a group that’s chatting at a party.', Icons.groups_rounded),
      const SizedBox(height: 12),
      ...lines.map((s) => Padding(padding: const EdgeInsets.only(bottom: 9),
        child: panel(s, Icons.chat_bubble_outline_rounded))),
    ]);
  }

  Widget quickHelpContent() {
    const tips = [
      ('Start a conversation', 'Try an easy opener about something around you.', Icons.chat_bubble_outline_rounded),
      ('Keep it going', 'Follow up on something they just shared.', Icons.forum_rounded),
      ('Handle a pause', 'A quiet moment is normal. Take a breath.', Icons.pause_circle_outline_rounded),
      ('Recover if you freeze', 'It’s okay to say, “I lost my train of thought.”', Icons.refresh_rounded),
    ];
    return GridView.count(crossAxisCount: 2, shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 10,
      crossAxisSpacing: 10, childAspectRatio: 1.35,
      children: tips.map((t) => panel(t.$2, t.$3, title: t.$1)).toList());
  }

  Widget gymContent() {
    const options = [
      'What made you want to learn guitar?',
      'What kind of music do you like?',
      'That’s cool! I tried learning an instrument once.',
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      panel('Someone tells you they’ve recently started learning guitar. What could you say next?', Icons.fitness_center_rounded),
      const SizedBox(height: 12),
      ...List.generate(options.length, (i) {
        final selected = gymAnswer == i.toString();
        return Padding(padding: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() { gymAnswer = i.toString(); gymRevealed = false; }),
            child: Container(padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: selected ? const Color(0x339BF7C6) : Colors.white.withOpacity(.09),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: selected ? const Color(0xFF9BF7C6) : Colors.white24)),
              child: Row(children: [
                Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: const Color(0xFF9BF7C6), size: 19),
                const SizedBox(width: 10),
                Expanded(child: Text(options[i], style: const TextStyle(color: Colors.white, height: 1.3))),
              ]),
            ),
          ),
        );
      }),
      if (gymRevealed) panel(gymAnswer == '0'
        ? 'Great choice! You’re showing curiosity and inviting them to share more.'
        : gymAnswer == '1'
          ? 'Nice! You’re giving them an easy way to talk about something they enjoy.'
          : 'Good! Sharing a little about yourself makes the conversation feel mutual.',
        Icons.lightbulb_outline_rounded, title: 'Why it works'),
      if (gymAnswer != null && !gymRevealed)
        Align(alignment: Alignment.centerRight, child: TextButton(
          onPressed: () => setState(() => gymRevealed = true),
          child: const Text('Check my response', style: TextStyle(color: Color(0xFF9BF7C6))))),
    ]);
  }

  Widget friendsContent() => Column(children: [
    panel('See the people you’ve interacted with.', Icons.people_alt_rounded, title: 'Your connections'),
    const SizedBox(height: 10),
    panel('Look back at the moments and conversations you’ve shared.', Icons.history_rounded, title: 'Your interactions'),
    const SizedBox(height: 10),
    panel('Get ideas for who to reconnect with and how to take the next step.', Icons.favorite_border_rounded, title: 'Suggested next steps'),
  ]);

  Widget demo(bool compact, String title, Widget content, String cta) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
    child: Column(children: [
      counter(), const SizedBox(height: 12), bubble(title, compact ? 22 : 26),
      const SizedBox(height: 8),
      Text(step.text ?? '', textAlign: TextAlign.center,
        style: TextStyle(color: Colors.white.withOpacity(.82), fontSize: 13.5, height: 1.35)),
      const SizedBox(height: 14),
      Expanded(child: SingleChildScrollView(child: content)),
      bearImage(compact ? 70 : 88), const SizedBox(height: 8),
      button(cta, next),
    ]),
  );

  Widget finishScreen(bool compact) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(children: [
      const Spacer(), bubble('Ready to start building meaningful connections?', compact ? 27 : 31),
      const Spacer(), bearImage(compact ? 240 : 285),
      const Spacer(), button('Let’s get started!', finish, icon: Icons.arrow_forward_rounded),
    ]),
  );

  Widget bearImage(double height) => AnimatedBuilder(
    animation: float,
    builder: (_, child) => Transform.translate(offset: Offset(0, -4 * float.value), child: child),
    child: Image.asset(bear, height: height, fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => const Icon(Icons.pets_rounded, size: 100, color: Color(0xFF9BF7C6))),
  );

  Widget bubble(String text, double size) => ClipRRect(
    borderRadius: BorderRadius.circular(30),
    child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
      child: Container(width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
        decoration: BoxDecoration(color: Colors.white.withOpacity(.14),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withOpacity(.34))),
        child: Text(text, textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: size, height: 1.12,
            fontWeight: FontWeight.w700, fontStyle: FontStyle.italic))),
    ),
  );

  Widget panel(String text, IconData icon, {String? title}) => Container(
    width: double.infinity, padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.white.withOpacity(.10),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Colors.white.withOpacity(.20))),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: const Color(0xFF9BF7C6), size: 22),
      const SizedBox(width: 11),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (title != null) ...[
          Text(title, style: const TextStyle(color: Color(0xFF9BF7C6), fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
        ],
        Text(text, style: const TextStyle(color: Colors.white, height: 1.35)),
      ])),
    ]),
  );

  Widget button(String label, VoidCallback action, {IconData? icon}) => SizedBox(
    width: double.infinity, height: 58,
    child: ElevatedButton.icon(onPressed: action,
      icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 23),
      label: Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF8EF0B9),
        foregroundColor: const Color(0xFF003F32), elevation: 8,
        shadowColor: const Color(0xFF00E878).withOpacity(.28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)))),
  );

  Widget counter() => Row(children: [
    Text('LET’S CONNECT', style: TextStyle(color: Colors.white.withOpacity(.78),
      fontSize: 10, letterSpacing: 2, fontWeight: FontWeight.w900)),
    const Spacer(),
    Text((index + 1).toString() + ' / ' + steps.length.toString(),
      style: TextStyle(color: Colors.white.withOpacity(.7), fontSize: 12)),
  ]);
}

class _AuroraBackground extends StatelessWidget {
  const _AuroraBackground();
  @override
  Widget build(BuildContext context) => const CustomPaint(
    painter: _AuroraPainter(), child: SizedBox.expand());
}

class _AuroraPainter extends CustomPainter {
  const _AuroraPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color(0xFF003B2C), Color(0xFF006747), Color(0xFF004735), Color(0xFF002B25)],
      stops: [0, .36, .72, 1]).createShader(rect));
    void glow(Alignment center, double radius, Color color) {
      canvas.drawRect(rect, Paint()..shader = RadialGradient(center: center, radius: radius,
        colors: [color, color.withOpacity(.03), Colors.transparent],
        stops: const [0, .48, 1]).createShader(rect));
    }
    glow(const Alignment(.95, -.45), .9, const Color(0xFF45E69B).withOpacity(.42));
    glow(const Alignment(-.8, .95), .85, const Color(0xFF00B978).withOpacity(.30));
    glow(const Alignment(.55, .72), .7, const Color(0xFF7CFFBD).withOpacity(.20));
    final wave = Path()
      ..moveTo(-size.width * .1, size.height * .72)
      ..cubicTo(size.width * .24, size.height * .53, size.width * .52, size.height * .91, size.width * 1.1, size.height * .62)
      ..lineTo(size.width * 1.1, size.height * .78)
      ..cubicTo(size.width * .58, size.height * 1.02, size.width * .25, size.height * .72, -size.width * .1, size.height * .91)
      ..close();
    canvas.drawPath(wave, Paint()..shader = LinearGradient(colors: [
      const Color(0xFF00F18A).withOpacity(.02),
      const Color(0xFF6BFFC0).withOpacity(.16),
      const Color(0xFF00A95E).withOpacity(.02),
    ]).createShader(rect)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));
    const dots = [Offset(.08,.18), Offset(.91,.22), Offset(.14,.43), Offset(.78,.56),
      Offset(.26,.74), Offset(.91,.82), Offset(.68,.36), Offset(.43,.59)];
    for (final d in dots) {
      final p = Offset(size.width * d.dx, size.height * d.dy);
      canvas.drawCircle(p, 7, Paint()..color = const Color(0xFF42FFA1).withOpacity(.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
      canvas.drawCircle(p, 1.8, Paint()..color = const Color(0xFF7BFFC0).withOpacity(.75));
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
