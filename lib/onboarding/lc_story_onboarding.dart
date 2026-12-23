import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

class LCStoryOnboardingPage extends StatefulWidget {
  final WidgetBuilder nextPageBuilder;
  const LCStoryOnboardingPage({super.key, required this.nextPageBuilder});
  @override
  State<LCStoryOnboardingPage> createState() => _LCStoryOnboardingPageState();
}

enum _Kind { welcome, dialogue, video, friends, finish }

class _Step {
  final _Kind kind;
  final String? text;
  final String? video;
  final String? button;
  final bool autoAdvance;
  const _Step(this.kind, {this.text, this.video, this.button, this.autoAdvance = false});
}

class _LCStoryOnboardingPageState extends State<LCStoryOnboardingPage>
    with SingleTickerProviderStateMixin {
  static const bear = 'asset/images/lc-bear.webp';
  static const steps = <_Step>[
    _Step(_Kind.welcome),
    _Step(_Kind.video, video: 'asset/videos/01-party.mp4'),
    _Step(_Kind.dialogue, text: 'Sometimes, all you need is a little help getting things started.'),
    _Step(_Kind.video, video: 'asset/videos/02-notification.mp4'),
    _Step(_Kind.video, video: 'asset/videos/03-popup.mp4'),
    _Step(_Kind.video, video: 'asset/videos/04-nudges.mp4'),
    _Step(_Kind.dialogue,
      text: 'This would help you start the conversation, but what if the convo becomes quiet after 2 mins?',
      button: 'Let’s solve that'),
    _Step(_Kind.video, video: 'asset/videos/06-quickhelp.mp4'),
    _Step(_Kind.dialogue, text: 'Let’s try something.', autoAdvance: true),
    _Step(_Kind.dialogue,
      text: 'Like you can build your muscle in the gym, you can build your social muscle in our very new Conversation Gym.'),
    _Step(_Kind.dialogue,
      text: 'You ever felt like you want to hang out or share something but don’t know who to approach?'),
    _Step(_Kind.friends),
    _Step(_Kind.video, video: 'asset/videos/07-after.mp4'),
    _Step(_Kind.finish),
  ];

  int index = 0, videoGeneration = 0;
  VideoPlayerController? video;
  bool videoReady = false, videoFailed = false, advancing = false;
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
    setState(() { videoReady = false; videoFailed = false; });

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
      await controller.setVolume(1);
      setState(() => videoReady = true);
      await controller.play();
    } catch (_) {
      if (mounted && generation == videoGeneration) setState(() => videoFailed = true);
    }
  }

  void videoTick() {
    final v = video?.value;
    if (!mounted || v == null || !v.isInitialized || advancing) return;
    if (v.duration > Duration.zero &&
        v.position >= v.duration - const Duration(milliseconds: 180)) {
      advancing = true;
      Future<void>.delayed(const Duration(milliseconds: 350), next);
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
    final nextIndex = index + 1;
    setState(() {
      index = nextIndex;
      videoReady = false;
      videoFailed = false;
      advancing = false;
    });
    if (isVideo) {
      await prepareVideo();
    } else if (step.autoAdvance) {
      Future<void>.delayed(const Duration(seconds: 5), () {
        if (mounted && index == nextIndex && !advancing) next();
      });
    }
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

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 720;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(fit: StackFit.expand, children: [
        if (isVideo)
          videoScreen()
        else
          const _AuroraBackground(),
        if (!isVideo)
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
      case _Kind.video: return const SizedBox.shrink();
      case _Kind.friends: return friendsScreen(compact);
      case _Kind.finish: return finishScreen(compact);
    }
  }

  Widget videoScreen() => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: next,
    child: ColoredBox(
      color: Colors.black,
      child: Center(
        child: videoReady && video != null
          ? SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: video!.value.size.width,
                  height: video!.value.size.height,
                  child: VideoPlayer(video!),
                ),
              ),
            )
          : videoFailed
            ? const Center(child: Text('This clip couldn’t be loaded. Tap to continue.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 16)))
            : const CircularProgressIndicator(color: Color(0xFF9BF7C6)),
      ),
    ),
  );

  Widget welcome(bool compact) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(children: [
      const Spacer(flex: 2),
      bubble('Hello! Welcome!\nLet me show you around.', compact ? 30 : 34),
      const Spacer(),
      bearImage(compact ? 235 : 275),
      const Spacer(),
      button('Let’s begin', next, icon: Icons.play_arrow_rounded),
    ]),
  );

  Widget dialogue(bool compact) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
    child: Column(children: [
      const Spacer(),
      bearImage(compact ? 230 : 275),
      const SizedBox(height: 22),
      bubble(step.text ?? '', compact ? 24 : 29),
      const Spacer(),
      button(step.button ?? 'Continue', next),
    ]),
  );

  Widget friendsScreen(bool compact) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
    child: Column(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: bubble('LC remembers who, and what’s next.', compact ? 22 : 25)),
        const SizedBox(width: 12),
        bearImage(compact ? 100 : 125),
      ]),
      const SizedBox(height: 14),
      Expanded(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F8F1),
            borderRadius: BorderRadius.circular(38),
            border: Border.all(color: Colors.white.withOpacity(.65), width: 2),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Your connection', style: TextStyle(
              color: const Color(0xFF214C34), fontSize: compact ? 22 : 27,
              fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFDCEEDD), Color(0xFFC3E0C7)]),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(children: [
                Container(width: 68, height: 68,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: const Text('N', style: TextStyle(
                    color: Color(0xFF286B49), fontSize: 34, fontWeight: FontWeight.w800))),
                const SizedBox(height: 10),
                Text('Your neighbor', style: TextStyle(
                  color: const Color(0xFF214C34), fontSize: compact ? 24 : 30,
                  fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                const Text('Small Talk', style: TextStyle(
                  color: Color(0xFF597963), fontSize: 17)),
              ]),
            ),
            const SizedBox(height: 12),
            const Text('you are here', style: TextStyle(
              color: Color(0xFFB56C16), fontSize: 16,
              fontWeight: FontWeight.w700, fontStyle: FontStyle.italic)),
            const SizedBox(height: 4),
            Expanded(child: _ConnectionPath(compact: compact)),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFE7ECE5))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Next up', style: TextStyle(
                  color: Color(0xFF597963), fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text('Ask someone for directions to a nearby coffee place',
                  style: TextStyle(color: const Color(0xFF214C34),
                    fontSize: compact ? 16 : 19, fontWeight: FontWeight.w800)),
              ]),
            ),
            const SizedBox(height: 12),
            button('Continue this connection', next),
          ]),
        ),
      ),
    ]),
  );

  Widget finishScreen(bool compact) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(children: [
      const Spacer(),
      bearImage(compact ? 240 : 285),
      const SizedBox(height: 22),
      bubble('This could be you.', compact ? 29 : 34),
      const Spacer(),
      button('Let’s take the first step', finish, icon: Icons.arrow_forward_rounded),
    ]),
  );

  Widget bearImage(double height) => AnimatedBuilder(
    animation: float,
    builder: (_, child) => Transform.translate(offset: Offset(0, -4 * float.value), child: child),
    child: Image.asset(bear, height: height, fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => const Icon(Icons.pets_rounded, size: 100, color: Color(0xFF9BF7C6))),
  );

  Widget bubble(String text, double size) => ClipRRect(
    borderRadius: BorderRadius.circular(28),
    child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
      child: Container(width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        decoration: BoxDecoration(color: Colors.white.withOpacity(.14),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white.withOpacity(.34))),
        child: Text(text, textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: size, height: 1.13,
            fontWeight: FontWeight.w700, fontStyle: FontStyle.italic))),
    ),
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
}

class _ConnectionPath extends StatelessWidget {
  final bool compact;
  const _ConnectionPath({required this.compact});
  @override
  Widget build(BuildContext context) {
    final labels = ['Small Talk', 'Medium Talk', 'Big Talk', 'Hygge', 'Play Time', 'Voice Call'];
    return LayoutBuilder(builder: (context, constraints) {
      final positions = [
        Offset(constraints.maxWidth * .12, constraints.maxHeight * .20),
        Offset(constraints.maxWidth * .49, constraints.maxHeight * .20),
        Offset(constraints.maxWidth * .87, constraints.maxHeight * .20),
        Offset(constraints.maxWidth * .12, constraints.maxHeight * .78),
        Offset(constraints.maxWidth * .49, constraints.maxHeight * .78),
        Offset(constraints.maxWidth * .87, constraints.maxHeight * .78),
      ];
      return Stack(children: [
        CustomPaint(size: Size.infinite, painter: _DottedPathPainter(positions)),
        for (int i = 0; i < positions.length; i++)
          Positioned(
            left: positions[i].dx - 17,
            top: positions[i].dy - 17,
            child: Column(children: [
              Container(width: 34, height: 34,
                decoration: BoxDecoration(shape: BoxShape.circle,
                  color: i == 0 ? const Color(0xFF286B49) : const Color(0xFFF5F8F1),
                  border: Border.all(
                    color: i == 0 ? const Color(0xFFFFB52E) : const Color(0xFF286B49),
                    width: i == 0 ? 5 : 3))),
              const SizedBox(height: 5),
              SizedBox(width: constraints.maxWidth * .29,
                child: Text(labels[i], textAlign: TextAlign.center,
                  style: TextStyle(color: i == 0 ? const Color(0xFF172B20) : const Color(0xFF597963),
                    fontSize: compact ? 10 : 12, fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w500))),
            ]),
          ),
      ]);
    });
  }
}

class _DottedPathPainter extends CustomPainter {
  final List<Offset> points;
  const _DottedPathPainter(this.points);
  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 6) return;
    final path = Path()
      ..moveTo(points[0].dx + 18, points[0].dy)
      ..lineTo(points[1].dx, points[1].dy)
      ..lineTo(points[2].dx - 18, points[2].dy)
      ..cubicTo(size.width, points[2].dy + 28, size.width, points[3].dy - 28,
          points[3].dx + 18, points[3].dy)
      ..lineTo(points[4].dx, points[4].dy)
      ..lineTo(points[5].dx - 18, points[5].dy);
    final paint = Paint()
      ..color = const Color(0xFF9ABBA1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (double d = 0; d < path.computeMetrics().first.length; d += 13) {
      final metric = path.computeMetrics().first;
      final tangent = metric.getTangentForOffset(d);
      if (tangent != null) canvas.drawCircle(tangent.position, 2.2, paint);
    }
  }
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
