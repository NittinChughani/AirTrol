part of 'main.dart';

class WelcomeRemote extends StatefulWidget {
  final bool loop;
  const WelcomeRemote({super.key, this.loop = true});
  @override
  State<WelcomeRemote> createState() => _WelcomeRemoteState();
}

class _WelcomeRemoteState extends State<WelcomeRemote> with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(vsync: this,
      duration: const Duration(milliseconds: 3600));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || !widget.loop) {
      pulse.stop();
      pulse.value = .42;
    } else if (!pulse.isAnimating) {
      pulse.repeat();
    }
  }
  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox(
      height: (MediaQuery.sizeOf(context).height * .36).clamp(185.0,330.0),
      child: CustomPaint(painter: _Signal(pulse,context.night)),
    ),
  );
}

class _Signal extends CustomPainter {
  final Animation<double> pulse;
  final bool dark;
  _Signal(this.pulse,this.dark):super(repaint:pulse);
  @override
  void paint(Canvas c, Size s) {
    final k=math.min(s.width/340,s.height/275);
    c.translate((s.width-340*k)/2,(s.height-275*k)/2);
    c.scale(k);
    final t=pulse.value;
    final rise=math.sin(t*math.pi*2);
    double ramp(double start,double end)=> Curves.easeInOut.transform(((t-start)/(end-start)).clamp(0,1));
    final lit=ramp(.38,.54)*(1-ramp(.77,.96));
    final press=ramp(.10,.19)*(1-ramp(.22,.35));
    final metal=dark?ivory:ink;
    void panel(Rect r,double radius,List<Color> colors) {
      c.drawRRect(RRect.fromRectAndRadius(r,Radius.circular(radius)),
        Paint()..shader=LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:colors).createShader(r));
    }
    Paint line(Color color,double w)=>Paint()..style=PaintingStyle.stroke..strokeWidth=w..strokeCap=StrokeCap.round..color=color;
    void disk(double x,double y,double r, Color a) => c.drawCircle(Offset(x,y),r,Paint()..color=a);
    final gray = dark ? const Color(0xff43433e) : const Color(0xff78766d);
    c.drawLine(const Offset(218,127),const Offset(264,127),line(gray,4));
    c.drawLine(const Offset(241,114),const Offset(241,125),line(gray,6));
    panel(const Rect.fromLTWH(149,16,184,102),9,[metal,gray,gray]);
    const screen=Rect.fromLTWH(152,19,178,96);
    panel(screen,7,[const Color(0xff343530),const Color(0xff121310)]);
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(screen,const Radius.circular(7)));
    for (int i=0;i<3;i++) {
      final path=Path()..moveTo(144,93.0+i*12)
        ..cubicTo(208,33+16.0*i,258,137-16.0*i,342,26+i*27-12*lit)
        ..lineTo(342,120)..lineTo(144,120)..close();
      c.drawPath(path,Paint()..color=[red,ivory,ink][i].withValues(alpha:.08+.82*lit));
    }
    c.restore();
    disk(318,110,1.6,Color.lerp(red,ivory,lit)!);
    c.save();
    c.translate(97,166+rise*4);
    c.rotate(.51);
    for (int i=0;i<3;i++) {
      final v=((t-.16-i*.056)/.37).clamp(0.0,1.0);
      final alpha=math.sin(v*math.pi);
      c.drawArc(Rect.fromCircle(center:const Offset(0,-66),radius:36.0+i*14+v*17),
        -math.pi/2-.45,.90,false,line(red.withValues(alpha:alpha*.93),3.0));
    }
    panel(const Rect.fromLTWH(-40,-84,80,179),29,
      [gray,const Color(0xff121210),const Color(0xff64635d)]);
    panel(const Rect.fromLTWH(-40,-90,80,179),29,
      [const Color(0xfff6f2e9),const Color(0xffbebbae),const Color(0xff88867e)]);
    panel(const Rect.fromLTWH(-38,-88,76,174),27,
      [const Color(0xff43433f),const Color(0xff1e1e1c),const Color(0xff33332e)]);
    disk(-16,-64,10,red);
    c.drawArc(const Rect.fromLTWH(-21,-69,10,10),-1,5.1,false,line(ink,1.5));
    c.drawLine(const Offset(-16,-71),const Offset(-16,-65),line(ink,1.5));
    for (int i=0;i<3;i++) {
      c.drawLine(Offset(11,-68.0+i*4),Offset(21,-68.0+i*4),line(ivory,1.6));
    }
    disk(0,-14,31,const Color(0xff0f100e));
    disk(0,-15,29,const Color(0xff52524c));
    disk(0,-15,16,ink);
    disk(0,-15,13-press*2,Color.lerp(ivory,red,press)!);
    c.save();
    c.translate(0,-15);
    for(int i=0;i<4;i++) {
      c.drawLine(const Offset(-3,-21),const Offset(0,-24),line(ivory,1.6));
      c.drawLine(const Offset(0,-24),const Offset(3,-21),line(ivory,1.6));
      c.rotate(math.pi/2);
    }
    c.restore();
    for(final x in [-17.0,17.0]) {
      panel(Rect.fromLTWH(x-10,26,20,45),10,[const Color(0xff55554d),ink]);
      for(final y in [37.0,60.0]) {
        c.drawLine(Offset(x-4,y),Offset(x+4,y),line(ivory,1.6));
      }
      c.drawLine(Offset(x,33),Offset(x,41),line(ivory,1.6));
    }
    c.restore();
  }
  @override
  bool shouldRepaint(_Signal old)=>old.dark!=dark || old.pulse!=pulse;
}
