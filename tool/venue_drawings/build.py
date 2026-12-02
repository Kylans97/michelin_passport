"""More drawings for restaurants, hotels and events without a photo.

Product owner, 2026-12-02: "kunnen we nog meer tekeningen toevoegen voor de
venues? Hotels, restaurants en events? Dat het nog minder vaak voorkomt dat
dezelfde tekeningen naast elkaar staan". Every scene is generic (a room, a
table, a building type, an evening), never a fact about a place: no names,
no dates, no gold. The house vocabulary of cs_header_drawing.dart: a
390 x 300 design space, deep-green planes, thin ivory lines at low opacity,
one faint round light, and candle or lamp light as faint ivory fills
(_Tone.ink), which a warm-lit card paints in its terracotta light.

Run from the repository root:
    python3 -I tool/venue_drawings/build.py
It writes lib/core/widgets/venue_drawing_scenes.dart (a part of
cs_header_drawing.dart) and, for review, build/venue_drawings/sheet.svg.
"""
import importlib.util
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
_spec = importlib.util.spec_from_file_location(
    'journeys', os.path.join(ROOT, 'tool/journey_drawings/build.py'))
J = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(J)
f, rect, rrect, circle, ellipse, layer, L = J.f, J.rect, J.rrect, J.circle, J.ellipse, J.layer, J.L
palm, cypress = J.palm, J.cypress


# --- pieces -----------------------------------------------------------------
def floor(y=236):
    return [layer(rect(0, y, 390, 300 - y), fill='dark'), layer(f'M0 {y}H390', line=L)]


def wall(y0=36, y1=236, x0=0, x1=390):
    return layer(rect(x0, y0, x1 - x0, y1 - y0), fill='mid')


def glow(cx, cy, r, o=0.06):
    return layer(circle(cx, cy, r), fill='ink', fo=o)


def pendant(x, y):
    """A cord from the top edge, a shade, light under it."""
    return [layer(f'M{f(x)} 0V{f(y - 14)}', line=L),
            layer(f'M{f(x - 12)} {f(y)}L{f(x - 6)} {f(y - 14)}H{f(x + 6)}L{f(x + 12)} {f(y)}Z',
                  fill='forest', line=L),
            layer(ellipse(x, y, 12, 3), fill='ink', fo=0.3)]


def glass(x, base, h=26):
    top = base - h
    return (f'M{f(x - 6)} {f(top)}Q{f(x - 6)} {f(top + 12)} {f(x)} {f(top + 12)}'
            f'Q{f(x + 6)} {f(top + 12)} {f(x + 6)} {f(top)}'
            f'M{f(x)} {f(top + 12)}V{f(base)}M{f(x - 6)} {f(base)}H{f(x + 6)}')


def candle(x, top, base):
    return [layer(rect(x - 2.5, top, 5, base - top), fill='forest', line=0.18),
            layer(f'M{f(x)} {f(top - 2)}q-3 -5 0 -10q3 5 0 10Z', fill='ink', fo=0.5),
            glow(x, top - 6, 16, 0.07)]


def chair(x, seat, facing=1, back=40):
    """A side-view chair; facing 1 looks right."""
    d = facing * 22
    return f'M{f(x)} {f(seat - back)}V{f(seat + 34)}M{f(x)} {f(seat)}H{f(x + d)}V{f(seat + 34)}'


def cloth_table(x0, x1, top, drop=24):
    return [layer(f'M{f(x0)} {f(top)}H{f(x1)}V{f(top + drop)}H{f(x0)}Z', fill='forest', line=L),
            layer(f'M{f(x0 + 6)} {f(top + drop)}V236M{f(x1 - 6)} {f(top + drop)}V236', line=0.16)]


def tree(cx, cy, r):
    return [layer(f'M{f(cx)} {f(cy + r - 4)}V{f(cy + r + 30)}', line=L),
            layer(circle(cx, cy, r), fill='forest', line=0.16)]


def arch(x, y, w, h):
    """An arched opening, its top a half circle."""
    r = w / 2
    return f'M{f(x)} {f(y + h)}V{f(y + r)}A{f(r)} {f(r)} 0 0 1 {f(x + w)} {f(y + r)}V{f(y + h)}Z'


def windows_grid(xs, ys, w, h):
    return [(x, y, w, h) for y in ys for x in xs]


def wrects(ws):
    return ' '.join(rect(*w) for w in ws)


# --- the scenes -----------------------------------------------------------
S = {}


def scene(name, layers, light=None, windows=(), hangers=(), mirror=True):
    S[name] = dict(layers=layers, light=light, windows=list(windows),
                   hangers=list(hangers), mirror=mirror)


# ===== Restaurants =========================================================

# A cheese trolley with its domed cloches beside a laid table.
scene('cheeseTrolley', [
    wall(),
    layer('M0 36H390', line=0.1),
    *pendant(110, 70), *pendant(280, 70),
    layer(rect(70, 150, 170, 8), fill='forest', line=L),
    layer(rect(70, 196, 170, 6), fill='forest', line=0.18),
    layer('M78 158V230M232 158V230M240 150L262 120', line=L),
    layer(circle(84, 232, 5) + ' ' + circle(226, 232, 5), line=L),
    layer(' '.join(f'M{x - 22} 150A22 22 0 0 1 {x + 22} 150Z' for x in (104, 156, 208)),
          fill='forest', line=L),
    layer(' '.join(circle(x, 126, 2.5) for x in (104, 156, 208)), line=L),
    layer(' '.join(rect(x, 182, 30, 14) for x in (84, 140, 192)), line=0.14),
    *cloth_table(268, 370, 176),
    layer(glass(296, 176) + glass(340, 176), line=L),
    *floor(),
], hangers=(110, 280))

# A pergola with a vine over two tables, evening.
scene('gardenPergola', [
    layer('M0 150Q100 120 200 140T390 130V300H0Z', fill='forest'),
    layer('M0 150Q100 120 200 140T390 130', line=0.12),
    layer('M40 80H350M40 80V230M350 80V230M140 80V230M250 80V230', line=L),
    layer(' '.join(f'M{x} 70V90' for x in range(50, 350, 30)), line=0.16),
    layer('M40 80Q70 100 90 84T150 92T210 84T270 94T350 82', line=0.16),
    layer(' '.join(circle(x, y, 9) for x, y in
                   ((60, 92), (96, 96), (168, 98), (214, 90), (282, 100), (330, 92))),
          fill='forest', line=0.14),
    layer(' '.join(circle(x, 104, 3) for x in (120, 195, 300)), fill='ink', fo=0.5),
    glow(195, 110, 40, 0.05),
    layer(rect(0, 230, 390, 70), fill='mid'), layer('M0 230H390', line=L),
    layer('M70 198H170M80 198V230M160 198V230M220 198H320M230 198V230M310 198V230', line=L),
    layer(glass(100, 198, 20) + glass(140, 198, 20) + glass(250, 198, 20) + glass(290, 198, 20),
          line=0.18),
], light=(330, 40, 14))

# A bistro's tall window from the street: awning, half curtain, a table.
scene('bistroWindow', [
    layer(rect(40, 30, 310, 230), fill='mid'),
    layer('M40 30H350', line=0.12),
    layer('M30 60H360L344 96H46Z', fill='forest', line=L),
    layer(' '.join(f'M{x} 60L{x - 4} 96' for x in range(70, 360, 34)), line=0.12),
    layer('M46 96Q70 108 94 96T142 96T190 96T238 96T286 96T344 96', line=0.16),
    layer(rect(76, 112, 238, 120), fill='ground', line=L),
    layer('M195 112V232M76 172H314', line=0.14),
    layer('M76 172Q96 186 116 172T156 172T195 172T234 172T274 172T314 172', line=0.16),
    glow(195, 200, 60, 0.05),
    layer('M150 214H240M160 214V232M230 214V232', line=0.18),
    layer(glass(180, 214, 18) + glass(212, 214, 18), line=0.18),
    layer(rect(0, 260, 390, 40), fill='dark'), layer('M0 260H390', line=L),
    layer('M0 268H390', line=0.14),
], light=(352, 18, 10), mirror=False)

# A decanter, a candle and two glasses on a cloth, close.
scene('decanterTable', [
    wall(20, 190),
    layer(rect(0, 190, 390, 110), fill='forest'), layer('M0 190H390', line=L),
    layer('M0 206H390', line=0.1),
    layer('M160 186Q132 186 132 160Q132 130 172 124V78H186V124Q226 130 226 160Q226 186 198 186Z',
          fill='mid', line=L),
    layer('M140 160Q179 168 218 160', line=0.14),
    layer(glass(92, 186, 44) + glass(286, 186, 44), line=L),
    *candle(330, 120, 186),
    layer(ellipse(195, 186, 70, 6), line=0.1),
], light=None)

# A plate under a cloche being lifted, on a cloth, a pendant above.
scene('cloche', [
    wall(),
    *pendant(195, 60),
    *cloth_table(70, 320, 188, 26),
    layer(ellipse(195, 186, 62, 6), fill='mid', line=L),
    layer(ellipse(195, 184, 30, 3), line=0.16),
    layer('M150 178Q195 150 230 172', line=0.12),
    layer('M210 128A48 40 -18 0 1 296 150Z', fill='forest', line=L),
    layer(circle(250, 128, 3), line=L),
    glow(195, 176, 44, 0.06),
    layer(glass(96, 188, 22) + glass(296, 188, 22), line=0.18),
    *floor(),
], hangers=(195,))

# A kitchen garden: raised beds, a glasshouse, the restaurant behind.
scene('kitchenGarden', [
    layer('M40 140H170V100L105 70L40 100Z', fill='forest', line=0.16),
    layer(wrects([(58, 112, 14, 18), (96, 112, 14, 18), (134, 112, 14, 18)]), line=0.14),
    layer('M220 168V112L272 82L324 112V168Z', fill='mid', line=L),
    layer('M246 168V97M272 168V82M298 168V97M220 132H324', line=0.14),
    layer(rect(0, 168, 390, 132), fill='mid'), layer('M0 168H390', line=L),
    layer(' '.join(rrect(x, y, 120, 22, 3) for x, y in ((30, 190), (210, 190), (30, 238), (210, 238))),
          fill='forest', line=L),
    layer(' '.join(f'M{x} {y}q4 -12 8 0' for y in (190, 238) for x in
                   list(range(40, 146, 14)) + list(range(220, 326, 14))), line=0.18),
], light=(340, 50, 16), windows=[(58, 112, 14, 18), (96, 112, 14, 18), (134, 112, 14, 18)])

# A country inn: stone house, smoke from the chimney, trees.
scene('countryInn', [
    layer('M0 180Q90 150 190 170T390 160V300H0Z', fill='forest'),
    *tree(48, 150, 30), *tree(344, 146, 34),
    layer('M100 196V120L195 72L290 120V196Z', fill='mid', line=L),
    layer('M100 120L195 72L290 120', line=L),
    layer(rect(238, 72, 16, 34), fill='mid', line=L),
    layer('M246 68Q236 52 250 40T248 12', line=0.12),
    layer(wrects([(124, 134, 22, 24), (244, 134, 22, 24), (182, 110, 26, 22)]), line=0.18),
    layer(arch(178, 148, 34, 48), fill='forest', line=L),
    layer(rect(0, 196, 390, 104), fill='mid'), layer('M0 196H390', line=L),
    layer('M195 196L170 300M195 196L220 300', line=0.12),
], light=(80, 46, 14), windows=[(124, 134, 22, 24), (244, 134, 22, 24), (182, 110, 26, 22)])

# A private dining room: long table, high-backed chairs, three pendants.
scene('longTable', [
    wall(),
    layer(' '.join(rect(x, 60, 50, 110) for x in (40, 300)), line=0.1),
    *pendant(120, 86), *pendant(195, 86), *pendant(270, 86),
    *cloth_table(60, 330, 178, 22),
    layer(' '.join(glass(x, 178, 20) for x in (90, 150, 240, 300)), line=0.18),
    layer(' '.join(circle(x, 172, 8) for x in (120, 195, 270)), line=0.14),
    layer(chair(40, 200, 1, 64) + chair(350, 200, -1, 64), line=L),
    *floor(),
], hangers=(120, 195, 270))

# ===== Hotels ==============================================================

# The lobby lounge: two armchairs, a standard lamp, a potted palm.
scene('lobbyLounge', [
    wall(),
    layer(' '.join(rect(x, 56, 70, 140) for x in (50, 270)), line=0.1),
    layer(arch(160, 56, 70, 140), line=0.12),
    layer('M70 236V196Q70 172 96 172H126Q150 172 150 196V236 M70 210H150', fill='forest', line=L),
    layer('M240 236V196Q240 172 266 172H296Q320 172 320 196V236 M240 210H320', fill='forest', line=L),
    layer('M195 236V130M183 236H207', line=L),
    layer('M180 130L186 104H204L210 130Z', fill='forest', line=L),
    glow(195, 136, 34, 0.07),
    *palm(352, 236, 60),
    layer(rect(338, 214, 28, 22), fill='forest', line=L),
    *floor(),
], mirror=True)

# A suite: bed with a headboard, lamps either side, tall curtained window.
scene('suiteBed', [
    wall(),
    layer(rect(270, 50, 80, 150), fill='ground', line=L),
    layer('M310 50V200M270 110H350', line=0.12),
    layer('M262 44Q276 120 264 206M358 44Q344 120 356 206', line=0.18),
    layer(rrect(60, 120, 170, 50, 6), fill='forest', line=L),
    layer(rect(50, 170, 190, 30), fill='mid', line=L),
    layer('M50 200V236M240 200V236M50 184H240', line=L),
    layer(rrect(76, 150, 50, 18, 6) + ' ' + rrect(164, 150, 50, 18, 6), fill='mid', line=0.18),
    layer(rect(20, 182, 26, 24) + ' ' + rect(244, 182, 26, 24), fill='forest', line=0.18),
    layer('M24 168L28 150H38L42 168Z', fill='forest', line=L),
    glow(33, 170, 26, 0.08),
    *floor(),
], light=(318, 80, 10), mirror=True)

# A whitewashed seaside villa with arches, a palm, the sea.
scene('seasideVilla', [
    layer(rect(0, 214, 390, 86), fill='mid'), layer('M0 214H390', line=0.16),
    layer('M20 232H120M180 246H300M60 266H200M240 282H360', line=0.1),
    layer(rect(60, 110, 250, 104), fill='forest', line=L),
    layer('M50 110H320', line=L),
    layer(' '.join(arch(x, 164, 30, 50) for x in (84, 134, 184, 234)), fill='ground', line=L),
    layer(wrects([(84, 124, 30, 24), (134, 124, 30, 24), (184, 124, 30, 24), (234, 124, 30, 24)]),
          line=0.18),
    layer('M60 154H310', line=0.14),
    *palm(338, 214, 92), *palm(30, 214, 70),
], light=(300, 50, 18),
    windows=[(84, 124, 30, 24), (134, 124, 30, 24), (184, 124, 30, 24), (234, 124, 30, 24)])

# A château with round towers among trees.
CW = windows_grid((146, 182, 218), (128, 164), 14, 20)
scene('chateau', [
    layer('M0 200Q100 176 200 190T390 184V300H0Z', fill='forest'),
    *tree(40, 170, 30), *tree(356, 166, 32),
    layer(rect(130, 112, 130, 88), fill='mid', line=L),
    layer('M124 112L195 84L266 112Z', fill='forest', line=L),
    layer(rect(96, 100, 34, 100) + ' ' + rect(260, 100, 34, 100), fill='mid', line=L),
    layer('M92 100L113 58L134 100Z M256 100L277 58L298 100Z', fill='forest', line=L),
    layer(wrects(CW), line=0.18),
    layer(rect(106, 132, 12, 18) + ' ' + rect(272, 132, 12, 18), line=0.16),
    layer(arch(184, 170, 22, 30), line=L),
    layer(rect(0, 200, 390, 100), fill='mid'), layer('M0 200H390', line=L),
    layer('M195 200L150 300M195 200L240 300', line=0.12),
], light=(330, 46, 14), windows=CW, mirror=False)

# A cloister courtyard round a fountain.
scene('courtyard', [
    layer(rect(0, 40, 390, 160), fill='mid'),
    layer(' '.join(arch(x, 90, 40, 110) for x in (20, 80, 140, 210, 270, 330)), fill='ground', line=L),
    layer('M0 82H390M0 40H390', line=0.14),
    layer(rect(0, 200, 390, 100), fill='forest'), layer('M0 200H390', line=L),
    layer(ellipse(195, 244, 80, 14), fill='mid', line=L),
    layer('M195 244V196M180 196H210M188 196Q195 180 202 196', line=L),
    layer('M195 186Q170 200 160 236M195 186Q220 200 230 236', line=0.12),
    layer(rect(26, 214, 30, 22) + ' ' + rect(334, 214, 30, 22), fill='mid', line=L),
    layer(circle(41, 200, 16) + ' ' + circle(349, 200, 16), fill='forest', line=0.16),
], light=(195, 20, 12), mirror=False)

# A freestanding bath before a tall window.
scene('bathtub', [
    wall(),
    layer(arch(140, 48, 110, 170), fill='ground', line=L),
    layer('M195 48V218M140 140H250', line=0.12),
    layer('M80 176H310Q304 226 270 226H120Q86 226 80 176Z', fill='forest', line=L),
    layer('M100 226L94 236M290 226L296 236', line=L),
    layer('M290 176V140Q290 130 300 130H312', line=L),
    layer('M110 176Q160 170 200 176T290 176', line=0.14),
    *candle(46, 196, 236),
    *floor(),
], light=(220, 90, 10), mirror=True)

# A hotel on a lake shore with a jetty, mountains behind.
LW = windows_grid((170, 196, 222, 248), (128, 152), 14, 14)
scene('lakeside', [
    layer('M0 150L70 80L130 130L200 60L270 120L330 76L390 130V210H0Z', fill='forest'),
    layer('M58 92L70 80L82 92M188 72L200 60L212 72', line=0.18),
    layer(rect(150, 112, 130, 76), fill='mid', line=L),
    layer('M144 112L215 90L286 112Z', fill='forest', line=L),
    layer(wrects(LW), line=0.18),
    layer(rect(0, 188, 390, 112), fill='mid'), layer('M0 188H390', line=0.16),
    layer('M70 188V208H200V188M90 208V222M130 208V222M170 208V222', line=L),
    layer('M90 236Q120 246 150 236Z', fill='forest', line=0.18),
    layer('M20 250H100M200 262H330M60 280H180', line=0.1),
], light=(320, 40, 14), windows=LW)

# A tall Art Deco hotel among the rooftops at night.
TW = windows_grid((160, 182, 204, 226), (88, 112, 136, 160, 184), 12, 14)
scene('cityTower', [
    layer('M0 300V200H40V176H80V206H120V160H150V300Z M250 300V170H280V190H320V150H350V186H390V300Z',
          fill='forest', line=0.14),
    layer('M150 300V76L166 60H232L248 76V300Z', fill='mid', line=L),
    layer('M170 60V40L199 20L228 40V60', fill='mid', line=L),
    layer('M199 20V6', line=L),
    layer(wrects(TW), line=0.16),
    layer(arch(184, 222, 30, 40), line=L),
    layer(rect(0, 262, 390, 38), fill='dark'), layer('M0 262H390', line=L),
], light=(60, 50, 16), windows=TW, mirror=False)

# ===== Events ==============================================================

# Dinner: a candelabra on a long laid table.
scene('candelabraDinner', [
    wall(),
    layer(' '.join(arch(x, 60, 60, 120) for x in (30, 300)), line=0.1),
    *cloth_table(50, 340, 186, 24),
    layer('M195 186V150M165 150H225M165 150V140M195 150V128M225 150V140M180 186H210', line=L),
    *candle(165, 126, 140), *candle(195, 112, 128), *candle(225, 126, 140),
    layer(' '.join(glass(x, 186, 20) for x in (80, 120, 270, 310)), line=0.18),
    layer(' '.join(ellipse(x, 186, 16, 3) for x in (100, 290)), line=0.14),
    *floor(),
])

# Lunch: a long table under a tree in a garden.
scene('lunchUnderTree', [
    layer('M0 170Q120 140 240 160T390 150V300H0Z', fill='forest'),
    layer('M214 120V220', line=L),
    layer(circle(226, 92, 52), fill='forest', line=0.16),
    layer(circle(172, 108, 34), fill='forest', line=0.14),
    layer(rect(0, 220, 390, 80), fill='mid'), layer('M0 220H390', line=L),
    layer('M60 196H330M70 196V220M320 196V220', line=L),
    layer(' '.join(glass(x, 196, 18) for x in (90, 140, 250, 300)), line=0.18),
    layer(' '.join(ellipse(x, 196, 14, 3) for x in (115, 195, 275)), line=0.14),
    layer(chair(40, 204, 1, 30) + chair(350, 204, -1, 30), line=0.18),
], light=(60, 50, 20))

# Lunch: a table under a parasol over the sea.
scene('lunchSeaTerrace', [
    layer(rect(0, 150, 390, 70), fill='mid'), layer('M0 150H390', line=0.16),
    layer('M20 170H90M150 182H260M300 166H370', line=0.1),
    layer('M20 150L60 126L100 150Z', fill='forest', line=0.12),
    layer(rect(0, 220, 390, 80), fill='forest'), layer('M0 220H390', line=L),
    layer('M0 214H390M0 214V220M390 214V220', line=0.16),
    layer(' '.join(f'M{x} 214V200' for x in range(10, 390, 20)) + ' M0 200H390', line=0.14),
    layer('M195 236V70M120 100Q195 50 270 100Z', fill='mid', line=L),
    layer('M120 100L195 70L270 100M157 85L195 70L233 85', line=0.14),
    layer('M140 196H250M150 196V236M240 196V236', line=L),
    layer(glass(170, 196, 18) + glass(220, 196, 18), line=0.18),
], light=(320, 60, 22))

# Brunch: a coffee pot, croissants on a board, light through a window.
scene('brunchCoffee', [
    wall(20, 190),
    layer(rect(40, 30, 120, 130), fill='ground', line=L),
    layer('M100 30V160M40 95H160', line=0.12),
    layer(rect(0, 190, 390, 110), fill='forest'), layer('M0 190H390', line=L),
    layer('M190 186V130Q190 118 202 116H238Q250 118 250 130V186Z', fill='mid', line=L),
    layer('M250 136Q270 140 264 166M190 132L172 126M212 116V106H228V116', line=L),
    layer(rrect(270, 176, 100, 10, 3), fill='mid', line=L),
    layer('M284 176Q298 154 314 176M318 176Q332 156 348 176', fill='forest', line=0.18),
    layer(ellipse(120, 186, 30, 5), line=L),
    layer('M108 182V164H132V182M132 168Q142 170 136 178', line=L),
    layer('M116 156Q112 146 120 138M126 156Q122 146 130 138', line=0.12),
], light=(100, 70, 12), mirror=True)

# Brunch: a tiered pastry stand and cups.
scene('brunchPastryStand', [
    wall(),
    *cloth_table(60, 330, 190, 22),
    layer('M195 190V70M190 66H200', line=L),
    layer(ellipse(195, 176, 70, 6) + ' ' + ellipse(195, 136, 52, 5) + ' ' + ellipse(195, 98, 36, 4),
          fill='mid', line=L),
    layer(' '.join(f'M{x - 10} {y}Q{x} {y - 14} {x + 10} {y}' for x, y in
                   ((150, 172), (176, 170), (214, 170), (240, 172), (166, 132), (195, 131), (224, 132),
                    (182, 94), (208, 94))), line=0.18),
    layer('M80 190V174H104V190M104 178Q114 180 108 188 M286 190V174H310V190M310 178Q320 180 314 188',
          line=L),
    layer(ellipse(92, 190, 18, 3) + ' ' + ellipse(298, 190, 18, 3), line=0.14),
    *floor(),
], light=(330, 50, 14), mirror=False)

# Festival: peaked marquees with bunting.
scene('festivalTents', [
    layer('M0 180Q100 160 200 172T390 166V300H0Z', fill='forest'),
    layer('M20 200V150L70 110L120 150V200Z M140 200V140L200 92L260 140V200Z M280 200V150L330 110L380 150V200Z',
          fill='mid', line=L),
    layer('M70 110V96M200 92V74M330 110V96', line=L),
    layer('M20 150H120M140 140H260M280 150H380', line=0.14),
    layer('M70 200V160M200 200V150M330 200V160', line=0.12),
    layer('M0 70Q60 96 120 80T240 78T390 74', line=0.16),
    layer(' '.join(f'M{x} {y}l5 10l5 -10Z' for x, y in
                   ((20, 78), (50, 86), (80, 86), (140, 76), (170, 80), (230, 80), (270, 76), (310, 76),
                    (350, 75))), fill='ink', fo=0.16, line=0.16),
    layer(rect(0, 200, 390, 100), fill='mid'), layer('M0 200H390', line=L),
], light=(350, 36, 12), mirror=True)

# Festival: food stalls with awnings and smoke from a grill.
scene('festivalStalls', [
    layer(rect(0, 150, 390, 50), fill='forest'),
    layer(' '.join(f'M{x} 200V120M{x + 100} 200V120' for x in (30, 150, 270)), line=L),
    layer(' '.join(f'M{x - 6} 120H{x + 106}L{x + 98} 100H{x + 2}Z' for x in (30, 150, 270)),
          fill='mid', line=L),
    layer(' '.join(f'M{x + i} 100L{x + i - 2} 120' for x in (30, 150, 270) for i in (20, 40, 60, 80)),
          line=0.12),
    layer(' '.join(rect(x, 164, 100, 36) for x in (30, 150, 270)), fill='mid', line=L),
    layer('M180 96Q170 80 186 66T182 36M216 98Q228 82 214 68T220 40', line=0.12),
    layer(' '.join(circle(x, 140, 3) for x in (80, 200, 320)), fill='ink', fo=0.5),
    glow(200, 150, 34, 0.05),
    layer(rect(0, 200, 390, 100), fill='dark'), layer('M0 200H390', line=L),
    layer('M0 70Q95 92 195 74T390 70', line=0.14),
], light=(60, 40, 14), mirror=True)

# Gala: a ballroom, two chandeliers over round tables.
scene('galaBallroom', [
    wall(),
    layer(' '.join(arch(x, 70, 50, 120) for x in (20, 320)), line=0.12),
    layer('M120 0V40M270 0V40', line=L),
    layer(' '.join(f'M{x - 30} 60Q{x} 84 {x + 30} 60M{x - 20} 52Q{x} 70 {x + 20} 52M{x} 40V70' for x in (120, 270)),
          line=L),
    layer(' '.join(circle(x + dx, 58 + abs(dx) // 6, 2.5) for x in (120, 270) for dx in (-30, -15, 0, 15, 30)),
          fill='ink', fo=0.45),
    glow(120, 66, 40, 0.05), glow(270, 66, 40, 0.05),
    layer(ellipse(110, 196, 56, 10) + ' ' + ellipse(280, 196, 56, 10), fill='forest', line=L),
    layer('M58 196V236M162 196V236M228 196V236M332 196V236', line=0.16),
    layer(' '.join(glass(x, 194, 18) for x in (90, 130, 260, 300)), line=0.18),
    *candle(110, 172, 194), *candle(280, 172, 194),
    *floor(),
], hangers=(120, 270), mirror=True)

# Gala: a tower of coupes on a draped table.
COUPE = lambda x, y: f'M{x - 12} {y}Q{x} {y + 10} {x + 12} {y}M{x} {y + 6}V{y + 16}M{x - 6} {y + 16}H{x + 6}'
scene('champagneTower', [
    wall(),
    layer('M60 36Q120 80 60 140M330 36Q270 80 330 140', line=0.14),
    *cloth_table(90, 300, 196, 30),
    layer(' '.join(COUPE(195 + (i - (n - 1) / 2) * 26, 180 - row * 16)
                   for row, n in enumerate((5, 4, 3, 2, 1)) for i in range(n)), line=L),
    layer(' '.join(circle(195 + dx, 70 + dy, 1.6) for dx, dy in
                   ((-8, 10), (6, 0), (-2, -12), (10, -20), (-10, -26))), fill='ink', fo=0.4),
    glow(195, 150, 40, 0.05),
    *floor(),
], light=(330, 70, 12), mirror=False)

# Tasting: barrels in a vaulted cellar, glasses on a barrel top.
scene('tastingBarrels', [
    layer('M0 236V100Q195 0 390 100V236Z', fill='mid'),
    layer('M0 100Q195 0 390 100', line=L),
    layer('M40 236V120Q195 40 350 120V236', line=0.1),
    layer(' '.join(ellipse(x, 204, 28, 32) for x in (60, 330)), fill='forest', line=L),
    layer(' '.join(ellipse(x, 204, 16, 20) for x in (60, 330)), line=0.14),
    layer('M150 236V168H240V236M150 186H240M150 218H240', fill='forest', line=L),
    layer(ellipse(195, 168, 45, 7), fill='mid', line=L),
    layer(glass(176, 166, 24) + glass(214, 166, 24), line=L),
    layer('M195 166V128M189 128H201M189 136H201', line=0.18),
    *candle(118, 210, 236),
    *floor(),
], light=None, mirror=True)

# Tasting: a flight of glasses before a bottle.
scene('tastingFlight', [
    wall(20, 200),
    layer(rect(0, 200, 390, 100), fill='forest'), layer('M0 200H390', line=L),
    layer('M0 216H390', line=0.1),
    layer('M296 196V110Q296 96 306 90V60H318V90Q328 96 328 110V196Z', fill='mid', line=L),
    layer(rect(298, 130, 28, 34), line=0.14),
    layer(' '.join(glass(x, 196, 40) for x in (60, 108, 156, 204, 252)), line=L),
    layer(' '.join(f'M{x - 5} {170 - i * 2}Q{x} {176 - i * 2} {x + 5} {170 - i * 2}' for i, x in
                   enumerate((60, 108, 156, 204, 252))), fill='ink', fo=0.2),
    layer(rrect(40, 206, 230, 8, 3), line=0.12),
], light=(60, 70, 12), mirror=True)

# Party: a mirror ball over a dance floor.
scene('mirrorBall', [
    wall(20, 220),
    layer('M195 0V44', line=L),
    layer(circle(195, 70, 26), fill='forest', line=L),
    layer('M169 70H221M173 56H217M173 84H217M195 44V96M182 46Q174 70 182 94M208 46Q216 70 208 94',
          line=0.16),
    layer(' '.join(f'M195 70L{x} {y}' for x, y in ((40, 210), (110, 220), (280, 220), (350, 200))),
          line=0.06),
    layer(' '.join(circle(x, y, 2) for x, y in
                   ((60, 120), (110, 90), (300, 110), (330, 150), (90, 170), (260, 70), (150, 140), (240, 160))),
          fill='ink', fo=0.4),
    layer(rect(0, 220, 390, 80), fill='dark'), layer('M0 220H390', line=L),
    layer('M0 240H390M0 264H390M60 220L20 300M130 220L110 300M195 220V300M260 220L280 300M330 220L370 300',
          line=0.1),
], hangers=(195,), mirror=False)

# Party: a cocktail bar, coupes and a shaker, bottles on the back bar.
scene('cocktailBar', [
    wall(),
    layer('M30 70H360M30 120H360', line=0.16),
    layer(' '.join(rrect(x, 70 - h, 12, h, 2) for x, h in
                   ((50, 34), (70, 28), (90, 38), (120, 30), (250, 36), (272, 28), (296, 34), (322, 30))),
          line=0.14),
    layer(' '.join(rrect(x, 120 - h, 12, h, 2) for x, h in ((60, 28), (84, 36), (276, 30), (300, 34))),
          line=0.12),
    *pendant(195, 80),
    layer(rect(20, 176, 350, 60), fill='forest', line=L),
    layer('M12 176H378', line=L),
    layer(COUPE(150, 156) + ' ' + COUPE(240, 156), line=L),
    layer('M188 172V140L192 128H198L202 140V172Z', fill='mid', line=L),
    glow(195, 150, 50, 0.05),
    *floor(),
], hangers=(195,), mirror=True)


# --- output ---------------------------------------------------------------
TONE = {'mid': '_Tone.mid', 'forest': '_Tone.forest', 'ground': '_Tone.ground', 'dark': '_Tone.dark',
        'ink': '_Tone.ink'}


def dart():
    out = ['// GENERATED by tool/venue_drawings/build.py. Do not edit by hand:',
           '// change the script and run it again.', '',
           "part of 'cs_header_drawing.dart';", '',
           'final Map<HeaderDrawingScene, _Scene> _venueScenes = {']
    for name, s in S.items():
        out.append(f'  HeaderDrawingScene.{name}: _Scene([')
        for ly in s['layers']:
            args = [f"'{ly['d']}'"]
            if ly['fill']:
                args.append(f"fill: {TONE[ly['fill']]}")
            if ly['fo'] != 1.0:
                args.append(f"fillOpacity: {ly['fo']}")
            if ly['line'] is not None and ly['line'] > 0:
                args.append(f"line: {ly['line']}")
            out.append(f"    _Layer({', '.join(args)}),")
        extra = []
        if s['light']:
            cx, cy, r = s['light']
            extra.append(f'light: _Light({cx}, {cy}, {r})')
        if s['hangers']:
            extra.append(f"hangers: [{', '.join(f'{h}.0' for h in s['hangers'])}]")
        out.append(f"  ]{', ' if extra else ''}{', '.join(extra)}),")
    out += ['};', '', 'final Map<HeaderDrawingScene, List<Rect>> _venueWindows = {']
    for name, s in S.items():
        if s['windows']:
            rects = ', '.join(f'Rect.fromLTWH({f(x)}, {f(y)}, {f(wd)}, {f(h)})' for x, y, wd, h in s['windows'])
            out.append(f'  HeaderDrawingScene.{name}: [{rects}],')
    out += ['};', '', '/// The scenes above whose mirror image is still true.',
            'const Set<HeaderDrawingScene> _venueMirrorable = {']
    out += [f'  HeaderDrawingScene.{n},' for n, s in S.items() if s['mirror']]
    out.append('};')
    return '\n'.join(out) + '\n'


TONES = {'ground': '#16302A', 'mid': '#1B3B33', 'forest': '#23473D', 'dark': '#0E241F'}


def sheet():
    return [_sheet(list(S.items())[k:k + 16]) for k in range(0, len(S), 16)]


def _sheet(items):
    rows, tones = 4, TONES
    cells = []
    for i, (name, s) in enumerate(items):
        x, y = (i % 4) * 400, (i // 4) * 330
        parts = [f'<g transform="translate({x},{y})"><rect width="390" height="300" fill="{tones["ground"]}"/>']
        if s['light']:
            cx, cy, r = s['light']
            parts.append(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="#F5EFE1" fill-opacity="0.08"/>')
        for ly in s['layers']:
            fill = '#F5EFE1' if ly['fill'] == 'ink' else (tones[ly['fill']] if ly['fill'] else 'none')
            stroke = f'stroke="#F5EFE1" stroke-opacity="{ly["line"]}" stroke-width="1.2"' if ly['line'] else ''
            parts.append(f'<path d="{ly["d"]}" fill="{fill}" fill-opacity="{ly["fo"]}" {stroke} '
                         'stroke-linecap="round" stroke-linejoin="round"/>')
        for (wx, wy, ww, wh) in s['windows'][:3]:
            parts.append(f'<rect x="{wx}" y="{wy}" width="{ww}" height="{wh}" fill="#F5EFE1" fill-opacity="0.14"/>')
        parts.append(f'<text x="8" y="318" fill="#999" font-size="13" font-family="Helvetica">{name}</text></g>')
        cells.append(''.join(parts))
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="1600" height="{330 * rows}" '
            f'viewBox="0 0 1600 {330 * rows}"><rect width="1600" height="{330 * rows}" fill="#fff"/>'
            + ''.join(cells) + '</svg>')


if __name__ == '__main__':
    with open(os.path.join(ROOT, 'lib/core/widgets/venue_drawing_scenes.dart'), 'w') as fh:
        fh.write(dart())
    os.makedirs(os.path.join(ROOT, 'build/venue_drawings'), exist_ok=True)
    for n, svg in enumerate(sheet(), start=1):
        with open(os.path.join(ROOT, f'build/venue_drawings/sheet_{n}.svg'), 'w') as fh:
            fh.write(svg)
    print(f'{len(S)} scenes written')
