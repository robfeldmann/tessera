"""The animal of each module, drawn back to front on a 1280 by 720 card.

The ground says which layer a module is in: VIEW, HOST, TERM or TEST.
"""
from mosaic import *
from scipy.spatial import cKDTree
glow = lambda cx=640, cy=330, amp=.07, r=760: (lambda x, y: amp*(1-math.hypot(x-cx, (y-cy)*1.25)/r*1.7))
VIEW = dict(cell='orange', halo='flame', fleck='apricot', shade=glow(amp=.045), mix=.12, grout='#9c3714')
TERM = dict(cell='lapis', halo='cobalt', fleck='night', shade=glow(amp=.05), mix=.12, grout='#0b1530')
TEST = dict(cell='fern', halo='fern', fleck='pine', shade=glow(amp=.05), mix=.14, grout='#0c2a1f')
top = lambda y0, y1, amp=.10: (lambda x, y: amp*(.5-(y-y0)/(y1-y0)))
HOST = dict(cell='violet', halo='orchid', fleck='grape', shade=glow(amp=.05), mix=.13, grout='#220d42')
C = {}
def creature(name, ground):
    def deco(f):
        def make():
            p = Piece(name, ground); f(p); return p
        C[name] = make; return make
    return deco


def half(f): return f, mirror(f)
rad = math.radians

# ================= VIEW LAYER (orange) =================
@creature('Tessera', VIEW)
def swift(p):
    T = lambda g: place(g, 640, 362, -24, 1.08)
    wing = blob((10,-112),(70,-138),(160,-150),(262,-122),(350,-52),(412,48),(436,132),(376,74),(300,18),(214,-20),(120,-30),(24,16))
    cover = wing.intersection(blob((0,-160),(160,-180),(300,-130),(420,30),(440,140),(350,20),(262,-52),(160,-88),(40,-80)))
    tail = unary_union([limb((0,60,36),(-8,140,26),(-34,214,12),(-62,268,2)), limb((0,60,36),(8,140,26),(34,214,12),(62,268,2))])
    body = limb((0,-188,22),(0,-160,38),(0,-90,52),(0,10,50),(0,110,30))
    for g in (wing, mirror(wing, 0)): p.add(T(g), 'steel', vary=.035)
    for g in (cover, mirror(cover, 0)): p.add(T(g), 'ink')
    p.add(T(blob((-12,-196),(12,-196),(0,-226), n=6)), 'gold', flat=True)
    p.add(T(tail), 'ink'); p.add(T(body), 'ink', vary=.035)
    p.add(T(limb((0,-86,10),(0,-20,24),(0,60,20),(0,110,6))), 'slate')
    for x in (-23, 23): p.add(T(cursor(x,-168,30)), 'gold', flat=True, icon=False)

@creature('TesseraCore', VIEW)
def nautilus(p):
    cx, cy, b = 560, 296, .180; r = lambda t: 372*math.exp(-b*t); ph = 1.16   # t = angle back from the mouth
    P = lambda t: (cx+r(t)*math.cos(t+ph), cy+r(t)*math.sin(t+ph))
    def band(t0, t1):
        return Polygon([P(t) for t in np.linspace(t0, t1, 24)]+[P(t) for t in np.linspace(t1+2*math.pi, t0+2*math.pi, 24)]).buffer(0)
    for i, a in enumerate([(780,392,17,900,350,14,1010,372,10,1066,330,5), (780,470,17,920,452,14,1040,482,10,1112,446,5), (770,540,17,890,566,14,1000,560,10,1070,602,5),
                           (790,430,17,930,404,14,1050,424,10,1126,386,5), (780,505,17,910,512,14,1030,532,10,1112,526,5)]):
        p.add(limb(*[a[j:j+3] for j in range(0, 12, 3)]), 'aqua' if i < 3 else 'teal', s=18)
    p.add(blob((600,330),(690,300),(780,340),(836,420),(830,510),(780,586),(700,620),(620,600)), 'teal', shade=top(300, 620, .10))
    p.add(blob((640,322),(720,308),(786,352),(812,404),(760,398),(690,372)), 'wine')
    whole = unary_union([band(a, a+.35) for a in np.arange(0, 16, .3)]); p.add(whole, 'wine', s=17)
    edges = [0, 1.0]
    while edges[-1] < 15: edges.append(edges[-1]+.44)
    for i, (a, e) in enumerate(zip(edges[:-1], edges[1:])):
        g = band(a, e).buffer(-min(7, r(a)*.035+1.6))
        if g.is_empty or g.area < 60: continue
        k = min(1, i/18); p.add(g, 'bone' if i % 2 == 0 else 'sand', s=max(12, 21-i*.5), shade=(lambda k: lambda x, y: -.14*k)(k), vary=.02)
    p.add(ell(756, 470, 38), 'gold', s=17); p.add(cursor(756, 470, 46), 'ink', flat=True, eye=True)

@creature('TesseraLayout', VIEW)
def peacock(p):
    cx, cy, R = 640, 560, 486
    fan = Polygon([(cx+R*math.cos(a), cy-R*math.sin(a)) for a in np.linspace(-.10, math.pi+.10, 90)]+[(cx,cy+90)]).buffer(-20).buffer(20)
    p.add(fan, lambda x, y: 'teal' if int((math.atan2(cy-y, x-cx)+.3)/math.pi*26) % 2 else 'moss', icon='orange')
    for r, n, k in [(422, 13, 1), (318, 11, .84), (226, 9, .68)]:
        for i in range(n):
            a = math.pi*(i+.5)/n; x, y = cx+r*math.cos(a), cy-r*math.sin(a); rot = 90-math.degrees(a)
            if abs(math.degrees(a)-90) < 9 and r < 400: continue
            p.add(ell(x, y, 43*k, 54*k, rot), 'gold', s=17*k**.5)
            p.add(ell(x-2*math.cos(a), y+2*math.sin(a), 27*k, 35*k, rot), 'aqua', s=14, icon=False)
            p.add(ell(x-5*math.cos(a), y+5*math.sin(a), 15*k, 20*k, rot), 'night', flat=True, icon=k == 1)
    p.add(limb((640,700,112),(640,610,108),(638,500,66),(636,415,40),(640,340,37)), 'cobalt', icon='ink', shade=lambda x, y: .12*(1-abs(x-622)/75))
    for a in (-40,-20,0,20,40):
        s_, c_ = math.sin(rad(a)), math.cos(rad(a))
        p.add(LineString([(640+34*s_,336-34*c_),(640+92*s_,332-92*c_)]).buffer(4), 'ink', flat=True); p.add(ell(640+94*s_, 330-94*c_, 11), 'bone', flat=True)
    p.add(poly((626,352),(654,352),(640,390)), 'gold', flat=True)
    for x in (619, 661): p.add(cursor(x, 330, 32), 'bone', flat=True, eye=True)

@creature('TesseraLocales', VIEW)
def parrot(p):
    p.add(limb((-30,540,18),(300,522,21),(700,532,23),(1310,506,17)), 'earth', s=21, vary=.04, icon=False)
    for x, y, r in ((210,498,-35),(1060,488,30),(1160,546,150),(330,560,-145)):
        p.add(place(blob((0,0),(26,-40),(0,-96),(-26,-40)), x, y, r), 'leaf', s=18, icon=False)
    p.add(limb((752,470,40),(836,580,31),(930,690,13)), 'gold', s=18, shade=lambda x, y: -.04)
    p.add(limb((776,452,38),(872,560,28),(984,664,10)), 'cobalt', s=18)
    body = unary_union([limb((600,190,92),(648,300,116),(700,410,98),(752,490,52)), ell(590,166,98)])
    p.add(body, 'gold', shade=top(80, 520, .10))
    back = blob((560,60),(640,66),(706,130),(742,230),(790,330),(800,440),(770,500),(720,420),(690,300),(650,210),(600,130),(540,110))
    p.add(back.intersection(body), 'teal', s=19)
    p.add(blob((500,128),(530,86),(584,70),(630,84),(600,116),(540,128)).intersection(body), 'leaf', s=17)
    p.add(blob((502,140),(548,124),(600,138),(622,180),(604,222),(552,236),(508,222)), 'bone', s=17)
    wing = blob((668,236),(736,250),(796,330),(836,440),(872,556),(800,520),(716,452),(664,370),(646,290))
    p.add(wing, lambda x, y: 'aqua' if y < 312 else 'cobalt' if y < 440 else 'lapis', s=20)
    p.add(blob((500,214),(540,222),(536,252),(504,268),(478,254),(482,230)), 'slate', flat=True)
    p.add(blob((526,134),(480,136),(440,168),(420,216),(426,270),(450,236),(484,222),(522,216),(532,174)), 'ink', s=20, vary=.035)
    p.add(cursor(570, 176, 42), 'ink', flat=True, eye=True)
    for x in (648, 716):
        p.add(limb((x,484,15),(x-2,508,14)), 'slate', flat=True, icon=False)
        for d in (-17, 0, 17): p.add(limb((x+d*.5,508,8),(x+d,524,9),(x+d*1.1,543,6)), 'slate', flat=True, icon=False)


@creature('TesseraRuntime', VIEW)
def hare(p):
    far = 'sand'
    p.add(limb((790,400,34),(880,470,20),(985,486,13),(1040,474,9)), far); p.add(limb((420,390,60),(330,452,30),(222,452,17),(140,418,10)), far)
    p.add(limb((858,232,16),(800,170,24),(742,118,22),(690,92,5)), far)
    p.add(ell(330, 292, 42, 34, -20), 'bone', s=15)
    body = unary_union([limb((410,356,88),(520,322,82),(640,326,76),(740,336,74),(818,300,54),(872,266,46)), limb((872,262,48),(925,280,34),(958,292,20))])
    p.add(body, 'bone', shade=top(250, 430, .10))
    p.add(limb((470,418,14),(600,404,22),(720,410,14)).intersection(body), 'sand')
    p.add(limb((752,372,42),(840,428,22),(950,416,14),(1070,392,9)), 'bone', shade=lambda x, y: -.02)
    p.add(limb((410,382,76),(350,470,40),(258,520,20),(150,512,14),(96,492,8)), 'bone', shade=lambda x, y: -.02)
    ear = limb((872,226,18),(832,150,28),(792,84,25),(756,42,5)); p.add(ear, 'bone'); p.add(limb((862,204,4),(832,146,12),(800,92,10),(776,64,2)), 'rose', s=15)
    p.add(ell(966, 288, 11, 9), 'ink', flat=True); p.add(cursor(893, 254, 38), 'ink', flat=True, eye=True)

@creature('TesseraWidgets', VIEW)
def octopus(p):
    arms = [((735,360,40),(850,352,32),(948,290,26),(985,196,20),(930,130,15),(868,168,11),(890,214,6)),
            ((725,405,42),(860,440,33),(1000,410,27),(1100,330,21),(1160,372,16),(1128,430,11),(1088,408,6)),
            ((705,440,42),(800,530,33),(930,556,27),(1040,520,21),(1106,566,16),(1062,626,11),(1018,598,6)),
            ((668,450,40),(706,560,32),(790,634,25),(880,640,19),(926,680,8))]
    for i, a in enumerate(arms):
        g = limb(*a); inner = limb(*[(x, y+r*.30, r*.42) for x, y, r in a])
        for q, w in zip(half(g), half(inner)): p.add(q, 'teal', shade=lambda x, y: .02); p.add(w.intersection(q), 'aqua', s=15, icon=False)
        sp = spline(a[1:], False, 5)
        for x, y, r in sp[2:-6:3]:
            for q in half(ell(x, y+r*.28, r*.30)): p.add(q, 'bone', flat=True, icon=False)
    head = blob((640,52),(745,88),(790,190),(762,300),(735,380),(700,450),(640,470),(580,450),(545,380),(518,300),(490,190),(535,88))
    p.add(head, 'teal', shade=top(60, 470, .14))
    for x, y, r in ((640,120,22),(585,160,15),(695,160,15),(640,190,13),(560,220,10),(720,220,10)): p.add(ell(x, y, r), 'aqua', s=12, icon=False)
    for x in (578, 702): p.add(ell(x, 330, 38, 34), 'gold', s=17, icon=False); p.add(cursor(x, 330, 46), 'ink', flat=True, eye=True)

@creature('TesseraTern', HOST)
def tern(p):
    for j, y in enumerate((612, 660, 708)):
        q = [(x, y+13*math.sin(x/62+j*1.7), 13) for x in range(-40, 1341, 28)]; p.add(limb(*q, n=4), ('aqua','teal','cobalt')[j], s=24, back=True)
    T = lambda g: place(g, 640, 402, -8, 1.0)
    fw = blob((-60,-30),(-110,-140),(-130,-240),(-96,-330),(-60,-220),(0,-130),(50,-40)); p.add(T(fw), 'steel')
    p.add(T(blob((150,-14),(260,-44),(392,-86),(300,-10),(400,40),(270,32),(150,40))), 'bone')
    p.add(T(limb((-250,16,38),(-190,14,46),(-90,12,56),(40,10,52),(150,12,30),(200,10,18))), 'bone', shade=top(330, 480, .10))
    nw = blob((-90,-20),(-40,-120),(60,-220),(190,-300),(330,-326),(230,-226),(170,-130),(110,-50),(50,14),(-40,20))
    p.add(T(nw), 'mist'); p.add(T(nw.intersection(blob((150,-250),(260,-350),(380,-360),(300,-240),(190,-190)))), 'ink')
    p.add(T(nw.intersection(limb((-70,-20,20),(-10,-120,22),(80,-205,22),(190,-272,20)))), 'steel')
    cap = blob((-296,4),(-276,-28),(-226,-42),(-170,-32),(-128,-6),(-190,-4),(-250,6)); p.add(T(cap), 'ink')
    p.add(T(poly((-280,4),(-284,30),(-392,34))), 'ink', flat=True); p.add(T(poly((-352,21),(-354,33),(-398,35))), 'gold', flat=True)
    p.add(T(cursor(-242,-10,28)), 'gold', flat=True, eye=True)

# ================= TERMINAL SUBSTRATE (blue) =================
@creature('TesseraTerminal', TERM)
def turtle(p):
    T = lambda g: place(g, 622, 384, 66, .94)
    f = blob((90,-150),(160,-214),(246,-222),(318,-164),(352,-76),(344,-8),(296,-66),(236,-96),(172,-84),(120,-50))
    h = blob((92,140),(150,158),(206,214),(214,276),(162,264),(96,214))
    for g in (f, h):
        for q in (g, mirror(g, 0)): p.add(T(q), 'leaf', vary=.045); p.add(T(q.buffer(-30)), 'lime')
    p.add(T(limb((0,-210,38),(0,-272,50),(0,-318,38))), 'leaf', vary=.04); p.add(T(limb((0,235,22),(0,286,4))), 'leaf')
    shell = blob((0,-240),(108,-208),(184,-105),(190,20),(144,150),(62,234),(0,254),(-62,234),(-144,150),(-190,20),(-184,-105),(-108,-208))
    p.add(T(shell), 'gold', vary=.035)
    inner = shell.buffer(-28); p.add(T(inner), 'night', s=14)
    pts = [(0,-165),(0,-72),(0,30),(0,128),(0,205)]+[(sx*x, y) for sx in (1,-1) for x, y in ((100,-125),(118,-22),(112,85),(75,175))]
    for c in shapely.voronoi_polygons(MultiPoint(pts), extend_to=inner.buffer(100)).geoms:
        g = c.intersection(inner).buffer(-5); mid = abs(g.centroid.x) < 40
        p.add(T(g), 'teal' if mid else 'moss', vary=.04); p.add(T(g.buffer(-21)), 'aqua' if mid else 'leaf')
    for x in (-24, 24): p.add(T(cursor(x,-298,34)), 'ink', flat=True, eye=True)

@creature('TesseraTerminalANSI', TERM)
def chameleon(p):
    p.add(limb((-30,590,26),(300,566,24),(700,580,27),(1000,556,22),(1310,580,24)), 'earth', s=20, vary=.04, icon=False)
    hues = ['rose','orange','gold','lime','leaf','aqua','sky','steel','slate']
    def skin(x, y): return hues[int(max(0, min(8, (985-x+(y-330)*.35)/82)))]
    curl = [(330+r_*math.cos(t), 430+r_*math.sin(t), 30-20*k) for k, t, r_ in [(k, -1.9-k*8.4, 118*(1-.80*k)) for k in np.linspace(0, 1, 15)]]
    tail = limb((520,330,56),(430,300,42),(350,298,33),*[c for c in curl[1:]])
    legs2 = unary_union([limb((600,400,34),(560,480,24),(600,556,20),(640,566,16)), limb((840,400,34),(812,480,23),(850,552,20),(884,560,15))])
    p.add(legs2, lambda x, y: skin(x, y), shade=lambda x, y: -.12)
    body = blob((480,300),(560,220),(680,180),(800,192),(880,240),(900,330),(860,410),(740,440),(600,425),(510,390))
    head = blob((840,232),(880,150),(925,96),(960,150),(1010,212),(1080,276),(1092,318),(1040,352),(950,372),(860,368),(820,300))
    p.add(tail, skin); p.add(body, skin)
    for a in ((545,400,40,508,490,25,536,560,21,500,572,15), (770,410,38,740,490,24,760,560,21,724,574,15)):
        p.add(limb(*[a[i:i+3] for i in range(0, 12, 3)]), skin)
    p.add(head, lambda x, y: 'rose' if x+y*.4 > 1010 else 'orange')
    p.add(LineString([(1088,322),(1010,322),(940,336)]).buffer(4), 'wine', flat=True)
    p.add(ell(958, 246, 50), 'gold', s=16); p.add(ell(964, 246, 25, 25), 'bone', flat=True); p.add(cursor(966, 246, 34), 'ink', flat=True, eye=True)

@creature('TesseraTerminalBuffer', TERM)
def bee(p):
    R = 84; hx = lambda x, y, r: Polygon([(x+r*math.cos(rad(60*i+30)), y+r*math.sin(rad(60*i+30))) for i in range(6)])
    for q in range(-6, 7):
        for r in range(-4, 5):
            x, y = 640+R*math.sqrt(3)*(q+r/2), 360+R*1.5*r; d = math.hypot(x-640, (y-360)*1.3)
            if d > 520+60*math.sin(q*2.3+r*1.7) or not -80 < y < 800: continue
            full = math.sin(q*3.1+r*5.3) > -.35
            p.add(hx(x, y, R-3), 'amber', s=17, icon=False); p.add(hx(x, y, R-22), 'gold' if full else 'earth', s=19, icon=False, shade=(lambda y0: lambda X, Y: .10*(y0-Y)/R)(y), vary=.03)
    T = lambda g: place(g, 640, 364, 32, 1.08)
    for g in (blob((24,-60),(120,-150),(230,-190),(292,-150),(262,-70),(160,-14),(50,-8)), blob((30,-20),(130,-10),(206,40),(204,96),(130,96),(54,40))):
        for q in (g, mirror(g, 0)): p.add(T(q), 'mist', vary=.02); p.add(T(q.buffer(-24)), 'sky', shade=lambda x, y: .05)
    for sx in (1, -1): p.add(T(limb((sx*14,-176,6),(sx*34,-226,5),(sx*66,-250,6))), 'ink', flat=True)
    ab = blob((0,-20),(58,6),(84,80),(70,160),(30,222),(0,248),(-30,222),(-70,160),(-84,80),(-58,6)); p.add(T(ab), 'gold')
    for y0, h in ((34,30),(94,30),(154,28),(208,50)): p.add(T(ab.intersection(box(-120, y0, 120, y0+h))), 'ink')
    p.add(T(ell(0,-62,66,62)), 'amber', vary=.05); p.add(T(ell(0,-62,30,28)), 'gold'); p.add(T(ell(0,-146,46,38)), 'ink')
    for x in (-24, 24): p.add(T(cursor(x,-150,32)), 'bone', flat=True, eye=True)

@creature('TesseraTerminalCore', TERM)
def starfish(p):
    rf = lambda t, k=1.: k*(118+215*(.5+.5*math.cos(5*t))**1.7)
    pol = lambda k, off=0: Polygon([(640+(rf(t, k)-off)*math.sin(t+.16), 378-(rf(t, k)-off)*math.cos(t+.16)) for t in np.linspace(0, 2*math.pi, 260)]).buffer(0)
    p.add(pol(1.04), 'orange', s=22); p.add(pol(1.04).buffer(-24), 'apricot')
    for i in range(5):
        a = rad(72*i)+.16; ray = [(640+d*math.sin(a), 378-d*math.cos(a)) for d in (40, 130, 220, 296)]
        p.add(limb(*[(x, y, r) for (x, y), r in zip(ray, (24, 19, 12, 6))]), 'gold', s=18)
        for d, r in ((74, 12), (112, 11), (150, 9.5), (186, 8.5), (220, 7.5), (250, 6)): p.add(ell(640+d*math.sin(a), 378-d*math.cos(a), r), 'bone', flat=True, icon=False)
        for sgn in (1, -1):
            for d, o, r in ((92, 40, 8), (132, 38, 7), (172, 32, 6)): p.add(ell(640+d*math.sin(a)+sgn*o*math.cos(a), 378-d*math.cos(a)+sgn*o*math.sin(a), r), 'rust', flat=True, icon=False)
    p.add(ell(640, 378, 44), 'gold', s=17); p.add(cursor(640, 378, 52), 'ink', flat=True, eye=True)

@creature('TesseraTerminalIO', TERM)
def dolphin(p):
    for j, y in enumerate((566, 616, 668, 716)):
        q = [(x, y+20*math.sin(x/70+j*1.5), 15) for x in range(-40, 1341, 28)]; p.add(limb(*q, n=4), ('mist','aqua','teal','aqua')[j], s=25, back=True)
    for x in (1050,):
        for k, (dx, dy, r) in enumerate(((-66,-60,12),(-36,-104,15),(0,-74,11),(34,-118,14),(66,-62,12),(8,-140,9))): p.add(ell(x+dx, 560+dy, r), 'mist', flat=True, back=True)
    spine = ((300,470,12),(360,372,30),(450,272,58),(570,200,84),(700,186,92),(820,226,80),(906,296,60),(960,356,38))
    p.add(blob((322,424),(270,418),(200,392),(118,408),(160,446),(236,470),(290,474),(284,530),(316,592),(372,626),(380,548),(362,470)), 'steel', shade=lambda x, y: -.05)
    body = limb(*spine); beak = limb((950,352,30),(1000,408,22),(1034,452,14))
    p.add(blob((560,140),(556,70),(520,22),(610,44),(672,86),(706,120)), 'steel')
    p.add(beak, 'steel'); p.add(body, 'steel', shade=lambda x, y: .10*(1-(y-110)/220))
    belly = limb(*[(x-r*.50*nx, y+r*.62, r*.42) for (x, y, r), nx in zip(spine[2:], (-.6,-.4,.0,.5,.8,.8))]).intersection(body); p.add(belly, 'bone')
    p.add(LineString([(1036,458),(992,404),(944,376)]).buffer(3.4), 'ink', flat=True)
    p.add(blob((742,256),(800,280),(800,350),(748,424),(728,350),(700,290)), 'slate')
    p.add(cursor(908, 288, 36, -38), 'ink', flat=True, eye=True)

@creature('TesseraTerminalInput', TERM)
def fennec(p):
    ear = blob((590,262),(520,170),(420,74),(320,22),(262,34),(248,120),(276,230),(340,330),(430,420),(520,420))
    inn = blob((540,270),(480,180),(400,104),(320,62),(284,82),(286,150),(316,232),(376,312),(450,380),(510,360))
    for q, w in zip(half(ear), half(inn)): p.add(q, 'amber', shade=lambda x, y: .05); p.add(w, 'rose', shade=lambda x, y: -.04); 
    for q in half(blob((530,330),(500,250),(440,180),(436,250),(462,330),(500,380))): p.add(q, 'bone')
    head = blob((640,226),(740,240),(830,310),(872,400),(820,470),(740,540),(690,610),(640,640),(590,610),(540,540),(460,470),(408,400),(450,310),(540,240))
    p.add(head, 'gold', shade=top(220, 640, .08))
    for q in half(blob((640,640),(690,612),(742,540),(822,470),(868,402),(780,430),(706,440),(664,500),(640,540))): p.add(q, 'bone')
    p.add(limb((640,236,20),(640,320,26),(640,430,20),(640,520,16)), 'amber')
    p.add(blob((640,574),(674,584),(664,616),(640,632),(616,616),(606,584)), 'ink', s=17)
    for q in half(blob((694,402),(724,372),(768,374),(790,398),(762,424),(722,426))): p.add(q, 'ink', s=17)
    for x in (540, 740): p.add(cursor(x, 398, 36), 'bone', flat=True, eye=True)

@creature('TesseraTerminalRendering', TERM)
def snake(p):
    path = [(1010,196,40),(900,130,46),(770,150,49),(700,250,50),(760,350,50),(880,390,50),(960,470,50),(900,580,48),(760,600,46),(640,520,44),(560,390,42),(450,330,39),(340,390,35),(300,500,28),(210,560,18),(120,540,6)]
    sp = spline(path, False, 26); tr = cKDTree(sp[:, :2]); n = len(sp)
    changed = [(2.55, 3.55), (6.9, 8.3), (10.6, 11.25)]
    def u(x, y): return tr.query((x, y))[1]/26
    def col(x, y):
        t = u(x, y); hot = any(a < t < b for a, b in changed); d, i = tr.query((x, y)); w = sp[i][2]
        if hot: return 'gold' if d < w*.45 else 'orange'
        return 'leaf' if d < w*.45 else 'fern'
    p.add(limb((1100,250,5),(1150,284,5),(1196,284,3)), 'rose', flat=True); p.add(limb((1148,284,4),(1172,318,3)), 'rose', flat=True)
    p.add(limb(*path), col, s=20, vary=.025)
    p.add(blob((960,170),(1010,140),(1080,166),(1122,226),(1118,266),(1070,276),(1000,256),(955,220)), 'leaf')
    p.add(cursor(1052, 206, 34, 20), 'ink', flat=True, eye=True)

@creature('TesseraTerminalInMemory', TERM)
def elephant(p):
    for g in (limb((520,430,52),(528,560,44),(530,664,46)), limb((850,430,54),(858,560,44),(862,664,46))): p.add(g.intersection(box(0,0,1280,690)), 'slate')
    p.add(limb((966,330,9),(1010,420,7),(1000,500,9)), 'slate', flat=True)
    body = blob((460,240),(560,170),(700,146),(840,160),(940,230),(978,350),(966,470),(900,520),(700,530),(540,510),(470,420))
    p.add(body, 'steel', shade=top(150, 540, .12))
    for g in (limb((600,470,62),(604,580,50),(606,664,54)), limb((916,440,60),(934,570,48),(938,664,52))): p.add(g.intersection(box(0,0,1280,694)), 'steel', shade=lambda x, y: -.03)
    trunk = limb((372,330,74),(296,420,50),(250,520,37),(196,566,29),(140,530,23),(136,466,17)); p.add(trunk, 'steel', shade=lambda x, y: -.02)
    p.add(limb((398,410,18),(372,480,15),(318,540,10),(262,562,3)), 'bone', s=18)
    p.add(blob((330,190),(420,150),(500,190),(530,290),(490,390),(400,430),(320,400),(288,310)), 'steel', shade=top(150, 430, .14))
    ear = blob((440,200),(540,176),(622,226),(640,330),(590,430),(520,474),(470,420),(436,320)); p.add(ear, 'slate'); p.add(ear.buffer(-24), 'rose', shade=lambda x, y: -.10)
    cloth = body.intersection(blob((672,120),(780,120),(884,140),(880,300),(870,398),(780,408),(686,396),(672,280), n=8)); p.add(cloth, 'wine')
    for i in range(4):
        for j in range(5):
            c = box(700+i*42, 186+j*40, 700+i*42+36, 186+j*40+34)
            p.add(c, ['gold','orange','bone','gold','aqua'][(i*3+j*2) % 5], flat=True)
    p.add(cursor(366, 288, 36), 'ink', flat=True, eye=True)

# ================= TEST SUPPORT (green) =================
@creature('TesseraTerminalSnapshotSupport', TEST)
def barn_owl(p):
    p.add(limb((-30,640,24),(400,622,26),(820,640,25),(1310,618,20)), 'earth', s=21, vary=.04, icon=False)
    p.add(poly((560,560),(720,560),(700,716),(580,716)), 'amber')
    for q in half(blob((760,250),(850,330),(880,460),(840,580),(770,650),(740,560),(730,400))): p.add(q, 'amber', shade=top(250, 640, .10)); p.add(q.buffer(-26), 'slate', shade=lambda x, y: .06)
    body = blob((640,240),(770,290),(796,420),(760,560),(690,626),(640,634),(590,626),(520,560),(484,420),(510,290)); p.add(body, 'bone', shade=top(240, 640, .06))
    for x, y in ((560,460),(610,480),(670,480),(720,460),(586,520),(640,528),(694,520),(610,568),(670,568)): p.add(cursor(x, y, 20), 'amber', flat=True)
    p.add(blob((640,34),(770,52),(842,140),(836,250),(760,348),(640,396),(520,348),(444,250),(438,140),(510,52)), 'gold', shade=top(30, 390, .06))
    disc = blob((640,122),(700,76),(778,92),(806,170),(776,262),(704,332),(640,362),(576,332),(504,262),(474,170),(502,92),(580,76)); p.add(disc, 'amber', s=17); p.add(disc.buffer(-17), 'bone', vary=.018)
    p.add(limb((640,150,7),(640,210,14),(640,250,18)), 'sand', s=17); p.add(blob((620,246),(660,246),(652,282),(640,306),(628,282)), 'rose', flat=True)
    for x in (566, 714): p.add(ell(x, 196, 40, 42), 'ink', s=18); p.add(cursor(x, 194, 40), 'gold', flat=True, eye=True)
    for x in (580, 700):
        for d in (-22, 0, 22): p.add(limb((x+d,618,10),(x+d,652,8)), 'gold', flat=True)

@creature('TesseraTerminalTestSupport', TEST)
def canary(p):
    p.add(limb((-30,586,20),(330,570,22),(760,590,23),(1310,560,17)), 'earth', s=21, vary=.04, icon=False)
    for x, y, r in ((190,530,-40),(1080,528,35),(1170,606,-150),(300,626,140)): p.add(place(blob((0,0),(26,-40),(0,-96),(-26,-40)), x, y, r), 'leaf', s=18, icon=False)
    p.add(limb((470,440,50),(360,530,34),(262,632,26),(226,672,18)), 'amber')
    body = unary_union([limb((470,430,56),(560,380,116),(660,330,140),(740,290,124)), ell(776, 196, 102)]); p.add(body, 'gold', shade=top(90, 480, .10))
    p.add(limb((560,470,18),(680,440,30),(790,360,26)).intersection(body), 'lime', shade=lambda x, y: .02)
    wing = blob((690,270),(720,340),(670,420),(560,470),(420,510),(330,540),(400,440),(480,340),(580,270)); p.add(wing, 'amber')
    for a, b in (((640,330),(500,440)), ((670,370),(540,450)), ((600,300),(450,420))): p.add(LineString([a, b]).buffer(9), 'ink', flat=False, s=18)
    p.add(poly((868,168),(868,226),(944,204)), 'orange', flat=True); p.add(cursor(812, 180, 42), 'ink', flat=True, eye=True)
    for x in (610, 690): p.add(limb((x,462,8),(x+6,560,8)), 'orange', flat=True); p.add(limb((x-20,566,8),(x+34,566,8)), 'orange', flat=True)

@creature('TesseraHarness', TEST)
def horse(p):
    p.add(box(-10, 672, 1290, 730), 'sand', s=29, back=True, shade=lambda x, y: -.12)
    hoof = lambda x, y, r=0: p.add(place(poly((-13,-14),(13,-14),(19,14),(-19,14)), x, y, r), 'ink', flat=True)
    p.add(limb((724,390,42),(716,490,23),(712,560,15),(708,632,12)), 'sand', shade=lambda x, y: -.03); hoof(710, 656)
    p.add(limb((486,380,56),(536,464,33),(516,536,20),(552,596,13),(574,628,12)), 'sand', shade=lambda x, y: -.03); hoof(588, 648, -24)
    p.add(limb((408,286,20),(350,276,30),(284,322,34),(244,410,27),(196,486,14),(150,516,3)), 'ink')
    body = unary_union([blob((402,292),(456,244),(560,258),(660,258),(752,232),(812,290),(810,372),(744,424),(620,430),(500,420),(420,396),(388,346)), limb((752,310,82),(822,210,60),(872,136,46))])
    p.add(body, 'bone', shade=top(120, 440, .09))
    head = limb((876,112,44),(928,160,37),(976,222,25),(996,252,22)); p.add(head, 'bone')
    p.add(limb((764,384,48),(842,428,27),(908,430,19),(898,498,13),(878,548,12)), 'bone', shade=lambda x, y: -.02); hoof(870, 570, 24)
    p.add(limb((442,356,78),(424,456,43),(366,530,25),(348,600,14),(330,636,13)), 'bone', shade=lambda x, y: -.02); hoof(326, 656, 8)
    for g in (poly((846,84),(850,22),(884,72)), poly((880,76),(896,24),(914,84))): p.add(g.buffer(3), 'bone', flat=True)
    p.add(unary_union([limb((858,78,14),(808,122,27),(764,186,29),(722,246,14)), limb((876,78,10),(914,112,11),(930,132,4))]), 'ink')
    on = body.union(head)
    p.add(limb((704,238,16),(764,304,20),(796,400,17)).intersection(on), 'orange', s=22)
    p.add(limb((772,346,12),(620,352,12),(480,344,12),(398,336,12)).intersection(on), 'orange', s=22)
    p.add(limb((604,250,14),(616,340,14),(612,440,14)).intersection(on), 'orange', s=22)
    p.add(LineString([(930,206),(998,188)]).buffer(8).intersection(head), 'orange', flat=True); p.add(LineString([(872,160),(934,206)]).buffer(6).intersection(head), 'orange', flat=True)
    p.add(LineString(spline([(944,214),(850,262),(730,254),(614,262)])[:, :2]).buffer(4.5), 'wine', flat=True, icon=False)
    for x, y in ((763,304),(616,346)): p.add(ell(x, y, 17), 'gold', flat=True)
    p.add(ell(990, 246, 6, 5), 'ink', flat=True); p.add(cursor(914, 134, 34), 'ink', flat=True, eye=True)
    for L in p.layers[1:]: L['g'] = A.scale(L['g'], .94, .94, origin=(600, 672))

COAT = ('ink', 'tan')          # black and rust; ('tan', 'sand') is stag red, ('earth', 'tan') is chocolate
@creature('TesseraTestSupport', TEST)
def minpin(p):
    main, mark = COAT; T = (lambda g: g)
    p.add(box(-10, 646, 1290, 730), 'sand', s=26, back=True, shade=lambda x, y: -.12)
    def leg(*pts, cut, far=False):
        g = limb(*pts).intersection(box(0, 0, 1280, 648)); up = lambda x, y: .07 if far and main == 'ink' else -.05 if far else 0
        p.add(g, main, vary=.03, shade=up); p.add(g.intersection(cut), mark, s=18, shade=lambda x, y: -.04 if far else 0)
    low = box(0, 520, 1280, 720)
    leg((756,384,50),(748,460,30),(724,526,18),(742,578,13),(734,626,13),(708,635,12), cut=low, far=True)
    leg((516,430,34),(456,474,19),(412,486,14),(414,534,12),(402,554,12), cut=box(0, 440, 448, 720), far=True)
    p.add(limb((806,322,20),(832,290,15),(846,268,12)), main)
    body = unary_union([blob((488,336),(540,288),(650,294),(756,284),(818,316),(832,380),(792,424),(730,410),(660,430),(592,464),(528,456),(486,400)), limb((560,356,68),(530,276,50),(508,206,46))])
    p.add(body, main, vary=.03)
    leg((548,430,40),(546,520,21),(542,596,14),(538,626,14),(510,635,12), cut=low)
    leg((784,376,62),(800,452,38),(784,524,22),(812,576,14),(802,624,13),(774,635,12), cut=low)
    p.add(blob((482,346),(520,352),(536,392),(516,424),(486,400)), mark, s=17)
    dim = lambda x, y: .07 if main == 'ink' else -.05
    ear2 = blob((420,150),(404,96),(410,46),(442,64),(482,104),(490,150),n=8); ear = blob((478,150),(484,92),(522,34),(556,30),(566,86),(552,168),(516,186),n=8)
    p.add(ear2, main, shade=dim)
    head = unary_union([limb((502,176,62),(456,178,54),(408,198,33),(366,206,25))]); p.add(head, main, vary=.03)
    muzzle = blob((340,212),(390,204),(432,206),(470,196),(498,212),(486,236),(440,240),(390,232),(350,232)).intersection(head)
    p.add(muzzle, mark, s=18); p.add(LineString([(344,216),(396,219),(438,214)]).buffer(2.6), 'ink' if main != 'ink' else 'earth', flat=True)
    p.add(ear, main); p.add(ear.buffer(-15), mark, s=17)
    p.add(ell(426, 143, 13, 9, -18), mark, flat=True); p.add(ell(346, 198, 15, 13), 'ink' if main != 'ink' else 'slate', flat=True)
    p.add(limb((474,262,15),(524,276,16),(574,250,15)), 'pink', s=20); p.add(ell(500, 293, 18), 'nickel', flat=True)
    p.add(cursor(446, 176, 38), 'gold' if main == 'ink' else 'ink', flat=True, eye=True)
    for L in p.layers[1:]: L['g'] = A.translate(A.scale(L['g'], .96, .96, origin=(620, 646)), 40, 0)
