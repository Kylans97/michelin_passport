"""The twenty journey drawings: one per train and ship in the catalogue.

Product owner, 2026-12-02: "Kunnen we voor ships & trains de tekeningen
baseren op de echte treinen en schepen?", "Hoef niet 100% te lijken maar is
wel mooi denk ik", then "Do all twenty". Each scene draws the vehicle's few
recognisable traits (a carriage's roof, an open observation platform, a
ship's rig or icebreaker bow) in the landscape of its route, in the house
vocabulary of cs_header_drawing.dart: a 390 x 300 design space, deep-green
planes, thin ivory lines at low opacity, one faint round light. No names,
liveries or logos: shape and setting only.

Run from the repository root:
    python3 -I tool/journey_drawings/build.py
It writes lib/core/widgets/journey_drawing_scenes.dart (a part of
cs_header_drawing.dart) and, for review, build/journey_drawings/sheet.svg.
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
L = 0.22  # the default line opacity, as in cs_header_drawing.dart


# --- shape helpers, the same path forms as the Dart file ------------------
def f(v):
    s = f'{v:.1f}'.rstrip('0').rstrip('.')
    return s if s != '-0' else '0'


def rect(x, y, w, h):
    return f'M{f(x)} {f(y)}h{f(w)}v{f(h)}h{f(-w)}Z'


def rrect(x, y, w, h, r):
    return (f'M{f(x + r)} {f(y)}H{f(x + w - r)}A{f(r)} {f(r)} 0 0 1 {f(x + w)} {f(y + r)}'
            f'V{f(y + h - r)}A{f(r)} {f(r)} 0 0 1 {f(x + w - r)} {f(y + h)}'
            f'H{f(x + r)}A{f(r)} {f(r)} 0 0 1 {f(x)} {f(y + h - r)}V{f(y + r)}'
            f'A{f(r)} {f(r)} 0 0 1 {f(x + r)} {f(y)}Z')


def circle(cx, cy, r):
    return f'M{f(cx - r)} {f(cy)}a{f(r)} {f(r)} 0 1 0 {f(2 * r)} 0a{f(r)} {f(r)} 0 1 0 {f(-2 * r)} 0Z'


def ellipse(cx, cy, rx, ry):
    return f'M{f(cx - rx)} {f(cy)}a{f(rx)} {f(ry)} 0 1 0 {f(2 * rx)} 0a{f(rx)} {f(ry)} 0 1 0 {f(-2 * rx)} 0Z'


def join(*parts):
    return ' '.join(p for p in parts if p)


def layer(d, fill=None, line=None, fo=1.0):
    return dict(d=d, fill=fill, line=line, fo=fo)


# --- shared pieces --------------------------------------------------------
SEA = [
    layer('M290 216H322M294 226H318M298 236H314', line=0.14),
    layer('M40 224H120M230 232H280M20 248H150M200 262H370M60 280H210', line=0.1),
]


def sea_plane(y=206):
    return [layer(rect(0, y, 390, 300 - y), fill='mid'), layer(f'M0 {y}H390', line=0.16)]


def ground_plane(y=196):
    return [layer(rect(0, y, 390, 300 - y), fill='mid'), layer(f'M0 {y}H390', line=L),
            layer(f'M0 {y + 8}H390', line=0.16)]


def windows_row(x0, y, w, h, step, n):
    return [(x0 + i * step, y, w, h) for i in range(n)]


def wheels(xs, y, r=5.5):
    return layer(' '.join(circle(x, y, r) for x in xs), fill='mid', line=L)


def carriage(x, y, w, h, roof='curved', r=6):
    """A carriage body. roof: curved (1920s Pullman, a raised arc), flat,
    clerestory (a raised lantern strip), or round (modern, rounded)."""
    body = rrect(x, y, w, h, r if roof == 'round' else 3)
    extra = []
    if roof == 'curved':
        extra.append(layer(f'M{f(x + 4)} {f(y)}Q{f(x + w / 2)} {f(y - 12)} {f(x + w - 4)} {f(y)}', line=L))
    if roof == 'clerestory':
        extra.append(layer(rect(x + 14, y - 6, w - 28, 6), fill='forest', line=0.16))
    return [layer(body, fill='forest', line=L)] + extra


def train_lines(windows, panel_y, x0, x1):
    out = [layer(' '.join(rect(*w) for w in windows), line=0.18)]
    if panel_y is not None:
        out.append(layer(f'M{f(x0)} {f(panel_y)}H{f(x1)}', line=0.14))
    return out


def hull(points_path, fill='forest'):
    return layer(points_path, fill=fill, line=L)


# --- the scenes -----------------------------------------------------------
S = {}

# 1. Venice Simplon-Orient-Express: two 1920s carriages, raised curved roofs,
# panelled sides with an oval crest, crossing an Alpine viaduct.
w = windows_row(52, 150, 16, 16, 24, 6) + windows_row(214, 150, 16, 16, 24, 6)
S['trainOrientExpress'] = dict(code='train_001', layers=[
    layer('M0 196L44 120L70 146L118 70L168 150L206 110L246 160L300 88L350 140L390 112V300H0Z', fill='forest'),
    layer('M106 92L118 70L130 92M288 110L300 88L312 110', line=0.18),
    layer('M0 196L44 120L70 146L118 70L168 150L206 110L246 160L300 88L350 140L390 112', line=0.12),
    layer(rect(0, 200, 390, 100), fill='mid'),
    layer('M7 300V242A25 25 0 0 1 57 242V300 M71 300V242A25 25 0 0 1 121 242V300 '
          'M135 300V242A25 25 0 0 1 185 242V300 M199 300V242A25 25 0 0 1 249 242V300 '
          'M263 300V242A25 25 0 0 1 313 242V300 M327 300V242A25 25 0 0 1 377 242V300 Z', fill='ground'),
    layer('M0 200H390', line=L), layer('M0 208H390', line=0.16),
    *carriage(42, 140, 150, 50, 'curved'), *carriage(204, 140, 150, 50, 'curved'),
    *train_lines(w, 176, 42, 354),
    layer(ellipse(117, 182, 7, 4) + ' ' + ellipse(279, 182, 7, 4), line=0.16),
    layer('M192 158H204M192 170H204', line=0.16),
    wheels([62, 80, 156, 174, 224, 242, 318, 336], 194),
], light=(330, 60, 16), windows=w)

# 2. Belmond Royal Scotsman: carriages with an observation car whose open
# veranda (railings) ends the train, beside a Highland loch.
w = windows_row(62, 150, 18, 16, 26, 5) + windows_row(222, 150, 22, 18, 28, 3)
S['trainRoyalScotsman'] = dict(code='train_003', layers=[
    layer('M0 170Q70 110 140 150T280 130T390 150V300H0Z', fill='forest'),
    layer('M0 170Q70 110 140 150T280 130T390 150', line=0.12),
    layer(rect(0, 214, 390, 86), fill='mid'),
    layer('M20 232H120M180 240H300M60 256H200M240 270H360', line=0.1),
    layer(rect(0, 196, 390, 18), fill='ground'),
    layer('M0 196H390', line=L), layer('M0 204H390', line=0.16),
    *carriage(48, 140, 156, 48, 'clerestory'),
    *carriage(212, 140, 110, 48, 'clerestory'),
    layer('M322 152H350V188H322 M330 152V188M338 152V188M346 152V188 M322 166H350', line=0.18),
    layer('M318 146H352', line=L),
    *train_lines(w, 176, 48, 322),
    wheels([68, 86, 168, 186, 232, 250, 296, 314], 192),
], light=(70, 58, 18), windows=w)

# 3. Britannic Explorer: carriages and, at the end, an open-air terrace car
# under a canopy, on a cliff line with the sea and a headland behind.
w = windows_row(34, 150, 18, 16, 26, 5) + windows_row(196, 150, 18, 16, 26, 4)
S['trainBritannicExplorer'] = dict(code='train_005', layers=[
    layer(rect(0, 150, 390, 46), fill='mid'),
    layer('M0 150H390', line=0.12),
    layer('M300 150L320 118L360 108L390 114V150Z', fill='forest', line=0.14),
    layer('M20 168H110M150 176H260M60 186H200', line=0.1),
    *ground_plane(196),
    *carriage(22, 142, 156, 46, 'round', 8), *carriage(186, 142, 110, 46, 'round', 8),
    layer(rect(296, 142, 52, 5), fill='forest', line=L),
    layer('M300 147V188M318 147V188M336 147V188M296 176H348', line=0.18),
    *train_lines(w, 176, 22, 296),
    wheels([42, 60, 140, 158, 206, 224, 270, 288], 192),
], light=(320, 66, 18), windows=w)

# 4. Eastern & Oriental Express: carriages and an open-sided observation
# car between palms.
palm = lambda x, y, h: [
    layer(f'M{f(x)} {f(y)}Q{f(x - 6)} {f(y - h / 2)} {f(x + 4)} {f(y - h)}', line=0.2),
    layer(f'M{f(x + 4)} {f(y - h)}Q{f(x - 20)} {f(y - h - 8)} {f(x - 30)} {f(y - h + 12)}'
          f'M{f(x + 4)} {f(y - h)}Q{f(x + 26)} {f(y - h - 10)} {f(x + 36)} {f(y - h + 10)}'
          f'M{f(x + 4)} {f(y - h)}Q{f(x - 8)} {f(y - h - 20)} {f(x - 16)} {f(y - h - 6)}'
          f'M{f(x + 4)} {f(y - h)}Q{f(x + 14)} {f(y - h - 22)} {f(x + 24)} {f(y - h - 8)}', line=0.18),
]
w = windows_row(40, 152, 18, 16, 26, 5) + windows_row(204, 152, 18, 16, 26, 3)
S['trainEasternOriental'] = dict(code='train_004', layers=[
    layer('M0 196V150Q60 120 120 142T240 132T390 150V196Z', fill='forest'),
    *palm(24, 196, 86), *palm(362, 196, 96), *palm(190, 140, 40),
    *ground_plane(196),
    *carriage(28, 142, 156, 46, 'flat'), *carriage(192, 142, 90, 46, 'flat'),
    layer(rect(282, 140, 70, 6), fill='forest', line=L),
    layer('M286 146V188M304 146V188M322 146V188M340 146V188M282 172H352', line=0.18),
    *train_lines(w, 178, 28, 282),
    wheels([48, 66, 146, 164, 212, 230, 306, 324], 192),
], light=(300, 58, 16), windows=w)

# 5. Belmond Andean Explorer: the observation car's open deck, high Andes
# peaks with snow and a lake.
w = windows_row(40, 152, 18, 16, 26, 5) + windows_row(204, 152, 22, 18, 28, 3)
S['trainAndeanExplorer'] = dict(code='train_002', layers=[
    layer('M0 196L50 96L84 140L130 60L176 130L214 84L262 150L310 70L360 130L390 104V196Z', fill='forest'),
    layer('M38 118L50 96L62 118M118 82L130 60L142 82M298 92L310 70L322 92', line=0.2),
    layer('M0 196L50 96L84 140L130 60L176 130L214 84L262 150L310 70L360 130L390 104', line=0.12),
    layer(rect(0, 214, 390, 86), fill='mid'),
    layer('M30 230H150M210 238H350M90 254H260', line=0.1),
    layer(rect(0, 196, 390, 18), fill='ground'),
    layer('M0 196H390', line=L), layer('M0 204H390', line=0.16),
    *carriage(28, 142, 156, 46, 'flat'), *carriage(192, 142, 110, 46, 'flat'),
    layer('M302 154H346V188 M346 154V188M310 154V188M318 154V188M326 154V188M334 154V188', line=0.18),
    layer(rect(302, 146, 46, 4), fill='forest', line=0.16),
    *train_lines(w, 178, 28, 302),
    wheels([48, 66, 146, 164, 212, 230, 268, 286], 192),
], light=(70, 54, 14), windows=w)

# 6. La Dolce Vita Orient Express: carriages with a double waist stripe and
# rounded windows, through hills with cypresses.
cypress = lambda x, y, h: layer(ellipse(x, y - h / 2, h / 7, h / 2), fill='forest', line=0.18)
w = windows_row(36, 150, 18, 16, 26, 5) + windows_row(200, 150, 18, 16, 26, 5)
S['trainDolceVita'] = dict(code='train_006', layers=[
    layer('M0 170Q80 120 170 156T390 140V300H0Z', fill='forest'),
    layer('M0 170Q80 120 170 156T390 140', line=0.12),
    cypress(60, 156, 56), cypress(78, 150, 44), cypress(290, 152, 60), cypress(312, 148, 48),
    *ground_plane(196),
    *carriage(24, 140, 158, 48, 'round', 10), *carriage(188, 140, 158, 48, 'round', 10),
    layer(' '.join(rrect(*x, 4) for x in w), line=0.18),
    layer('M24 174H182M188 174H346M24 179H182M188 179H346', line=0.14),
    wheels([44, 62, 144, 162, 208, 226, 308, 326], 192),
], light=(196, 62, 18), windows=w)

# 7. Golden Eagle Danube Express: carriages along the Danube, a castle on the
# far bank.
w = windows_row(40, 152, 18, 16, 26, 5) + windows_row(204, 152, 18, 16, 26, 5)
S['trainGoldenEagle'] = dict(code='train_007', layers=[
    layer('M0 150Q80 110 150 136T300 118T390 132V196H0Z', fill='forest'),
    layer(rect(238, 92, 40, 30) + ' ' + rect(230, 80, 12, 42) + ' ' + rect(276, 84, 12, 38), fill='forest', line=0.18),
    layer('M230 80L236 70L242 80M276 84L282 72L288 84M250 92V84H266V92', line=0.18),
    layer(rect(0, 214, 390, 86), fill='mid'),
    layer('M20 230H140M200 236H340M70 252H230M250 266H370', line=0.1),
    layer(rect(0, 196, 390, 18), fill='ground'),
    layer('M0 196H390', line=L), layer('M0 204H390', line=0.16),
    *carriage(28, 142, 156, 46, 'clerestory'), *carriage(192, 142, 156, 46, 'clerestory'),
    *train_lines(w, 176, 28, 348),
    wheels([48, 66, 146, 164, 212, 230, 310, 328], 192),
], light=(90, 58, 16), windows=w)

# 8. Maharajas' Express: carriages with arched window heads before a
# skyline of palace domes and pavilions.
dome = lambda x, y, r: layer(f'M{f(x - r)} {f(y)}A{f(r)} {f(r)} 0 0 1 {f(x + r)} {f(y)}Z M{f(x)} {f(y - r)}V{f(y - r - 8)}',
                             fill='forest', line=0.18)
w = windows_row(40, 154, 16, 16, 26, 5) + windows_row(204, 154, 16, 16, 26, 5)
S['trainMaharajas'] = dict(code='train_008', layers=[
    layer(rect(70, 112, 250, 84), fill='forest'),
    dome(110, 112, 18), dome(196, 112, 30), dome(282, 112, 18),
    layer(rect(56, 132, 14, 64) + ' ' + rect(320, 132, 14, 64), fill='forest', line=0.16),
    dome(63, 132, 7), dome(327, 132, 7),
    layer('M70 112H320', line=0.14),
    *ground_plane(196),
    *carriage(28, 142, 156, 46, 'flat'), *carriage(192, 142, 156, 46, 'flat'),
    layer(' '.join(f'M{f(x)} {f(y + h)}V{f(y + 6)}A{f(wd / 2)} {f(wd / 2)} 0 0 1 {f(x + wd)} {f(y + 6)}V{f(y + h)}Z'
                   for x, y, wd, h in w), line=0.18),
    layer('M28 178H184M192 178H348', line=0.14),
    wheels([48, 66, 146, 164, 212, 230, 310, 328], 192),
], light=(330, 56, 16), windows=w)

# 9. Twilight Express Mizukaze: rounded observation cars with great windows
# at both ends, on the coast of the Sea of Japan.
w = windows_row(130, 152, 26, 18, 34, 4)
S['trainMizukaze'] = dict(code='train_009', layers=[
    *sea_plane(214),
    layer('M300 214L318 200L344 206L362 194L390 200V214Z', fill='forest', line=0.14),
    layer(rect(0, 196, 390, 18), fill='ground'), layer('M0 196H390', line=L),
    layer('M30 188V162Q30 140 64 138H120V188Z', fill='forest', line=L),
    layer('M40 162Q44 148 66 147H86V168H40Z M92 147H116V168H92Z', line=0.2),
    layer(rect(120, 138, 150, 50), fill='forest', line=L),
    layer('M360 188V162Q360 140 326 138H270V188Z', fill='forest', line=L),
    layer('M350 162Q346 148 324 147H304V168H350Z M298 147H274V168H298Z', line=0.2),
    *train_lines(w, 178, 30, 360),
    wheels([58, 78, 138, 158, 232, 252, 312, 332], 192),
    layer('M40 230H120M200 240H300M80 258H240', line=0.1),
], light=(196, 60, 18), windows=w)

# 10. Amandira: a phinisi, high stern, two masts with gaff sails and a long
# bowsprit, off an island.
w = [(104, 186, 6, 5), (114, 186, 6, 5), (124, 186, 6, 5), (134, 186, 6, 5)]
S['shipAmandira'] = dict(code='ship_008', layers=[
    layer('M250 206Q300 150 360 206Z', fill='forest', line=0.12),
    *sea_plane(206),
    layer('M176 190V70L130 84L112 190Z M238 190V88L204 98L192 190Z', fill='mid', line=L),
    layer('M244 92L330 176L270 190Z', fill='mid', line=L),
    layer('M58 172L66 190L80 218H296L318 192H340', fill='forest', line=L),
    layer('M58 172L96 172L100 190', line=L),
    layer(rect(96, 178, 50, 14), fill='mid', line=L),
    layer('M180 192V62M240 192V82M318 192L362 180', line=L),
    layer('M66 196H316', line=0.16),
    layer(' '.join(rect(*x) for x in w), line=0.16),
    *SEA,
], light=(70, 60, 18), windows=w)

# 11. Aqua Blu: a former naval explorer, raked bow and tall superstructure,
# among volcanic islands.
w = windows_row(150, 166, 10, 8, 16, 8)
S['shipAquaBlu'] = dict(code='ship_006', layers=[
    layer('M20 206L80 130L118 170L150 206Z M290 206L330 160L370 206Z', fill='forest', line=0.12),
    *sea_plane(206),
    layer('M50 188L80 216H312L344 176Z', fill='forest', line=L),
    layer(rect(128, 160, 170, 28) + ' ' + rect(150, 140, 120, 20) + ' ' + rect(176, 122, 64, 18), fill='mid', line=L),
    layer('M206 122V96M206 104H222M196 110H216', line=L),
    layer(' '.join(rect(*x) for x in w), line=0.14),
    layer('M60 196H336', line=0.16),
    *SEA,
], light=(300, 60, 16), windows=w)

# 12. Aqua Lares: an expedition ship among Svalbard's peaks and drift ice.
w = windows_row(148, 166, 10, 8, 16, 8)
S['shipAquaLares'] = dict(code='ship_007', layers=[
    layer('M0 206L40 140L70 170L110 110L150 160L190 206Z M250 206L300 130L340 170L390 150V206Z', fill='forest', line=0.12),
    layer('M98 130L110 110L122 130M288 150L300 130L312 150', line=0.2),
    *sea_plane(206),
    layer('M60 188L82 216H314L340 180Z', fill='forest', line=L),
    layer(rect(130, 160, 168, 28) + ' ' + rect(156, 138, 116, 22) + ' ' + rect(186, 120, 56, 18), fill='mid', line=L),
    layer('M214 120V98M214 106H230', line=L),
    layer(' '.join(rect(*x) for x in w), line=0.14),
    layer('M66 196H330', line=0.16),
    layer('M24 230L60 226L74 232L30 236Z M300 244L350 240L362 248L310 252Z', fill='ground', line=0.16),
    *SEA,
], light=(70, 56, 14), windows=w)

# 13. Aqua Mekong: a long, low river ship, two decks of panoramic windows,
# palms on the bank.
w = windows_row(70, 168, 22, 10, 28, 9) + windows_row(96, 148, 22, 10, 28, 7)
S['shipAquaMekong'] = dict(code='ship_005', layers=[
    *palm(330, 206, 80), *palm(364, 206, 66),
    layer('M0 206H390', line=0.12),
    *sea_plane(206),
    layer('M44 190L56 214H332L342 190Z', fill='forest', line=L),
    layer(rect(60, 162, 270, 28) + ' ' + rect(84, 142, 222, 20), fill='mid', line=L),
    layer(rect(90, 136, 210, 6), fill='forest', line=L),
    layer(' '.join(rect(*x) for x in w), line=0.16),
    layer('M50 198H336', line=0.16),
    *SEA,
], light=(80, 58, 16), windows=w)

# 14. Aqua Nera: a river ship with a dark hull on the Amazon, rainforest
# canopy behind.
w = windows_row(80, 166, 22, 10, 28, 8) + windows_row(106, 146, 22, 10, 28, 6)
S['shipAquaNera'] = dict(code='ship_004', layers=[
    layer('M0 206V160' + ''.join(f'Q{f(x + 15)} {f(140 + (x * 7) % 20)} {f(x + 30)} {f(160 - (x * 3) % 12)}' for x in range(0, 390, 30)) + 'V206Z',
          fill='forest', line=0.12),
    *sea_plane(206),
    layer('M54 190L64 214H330L338 190Z', fill='dark', line=L),
    layer(rect(70, 160, 256, 30) + ' ' + rect(94, 140, 208, 20), fill='mid', line=L),
    layer(rect(100, 134, 196, 6), fill='forest', line=L),
    layer(' '.join(rect(*x) for x in w), line=0.16),
    layer('M58 198H334', line=0.16),
    *SEA,
], light=(320, 52, 14), windows=w)

# 15. Napoléon: a long, flat hotel barge on the Rhône, a Provençal village
# with its bell tower on the hill.
w = windows_row(70, 180, 12, 7, 20, 12)
S['shipNapoleon'] = dict(code='ship_011', layers=[
    layer('M0 206V170Q100 140 200 160T390 150V206Z', fill='forest', line=0.12),
    layer(rect(250, 130, 60, 26) + ' ' + rect(296, 108, 12, 48), fill='forest', line=0.16),
    layer('M296 108L302 98L308 108M262 130L280 120L298 130', line=0.18),
    *sea_plane(206),
    layer('M30 196L40 214H346L356 196Z', fill='forest', line=L),
    layer(rect(56, 174, 290, 22), fill='mid', line=L),
    layer(rect(300, 156, 34, 18), fill='mid', line=L),
    layer(' '.join(rect(*x) for x in w), line=0.14),
    layer('M44 200H344', line=0.16),
    *SEA,
], light=(80, 60, 18), windows=w)

# 16. Four Seasons I: a modern yacht with long raked decks, a hill town on
# the Mediterranean shore behind.
w = windows_row(120, 172, 14, 7, 20, 9)
S['shipFourSeasonsYacht'] = dict(code='ship_001', layers=[
    layer('M0 206V180Q60 150 120 172T240 160T390 176V206Z', fill='forest', line=0.12),
    layer(rect(40, 160, 16, 14) + ' ' + rect(60, 156, 20, 18) + ' ' + rect(84, 162, 14, 12), fill='forest', line=0.16),
    *sea_plane(206),
    layer('M40 186L66 216H320L350 182Z', fill='forest', line=L),
    layer('M100 186L120 166H316L326 186Z', fill='mid', line=L),
    layer('M136 166L152 150H292L298 166Z', fill='mid', line=L),
    layer('M178 150L190 138H262L266 150Z', fill='mid', line=L),
    layer(' '.join(rect(*x) for x in w), line=0.14),
    layer('M50 196H338', line=0.16),
    *SEA,
], light=(320, 60, 16), windows=w)

# 17. Orient Express Corinthian: three masts carrying tall rigid wing sails,
# a long sleek hull.
sail = lambda x, top, bot, wd: layer(f'M{f(x - wd / 2)} {f(bot)}Q{f(x - wd / 2 - 6)} {f((top + bot) / 2)} {f(x - wd / 2 + 4)} {f(top)}'
                                    f'H{f(x + wd / 2 - 2)}Q{f(x + wd / 2 + 4)} {f((top + bot) / 2)} {f(x + wd / 2)} {f(bot)}Z'
                                    f'M{f(x - wd / 2 + 2)} {f(top + (bot - top) / 3)}H{f(x + wd / 2)}'
                                    f'M{f(x - wd / 2 + 1)} {f(top + 2 * (bot - top) / 3)}H{f(x + wd / 2 + 1)}',
                                    fill='mid', line=L)
w = windows_row(110, 182, 10, 6, 18, 10)
S['shipCorinthian'] = dict(code='ship_002', layers=[
    *sea_plane(206),
    sail(120, 62, 170, 40), sail(196, 40, 170, 46), sail(272, 62, 170, 40),
    layer('M40 180L64 216H330L360 178Z', fill='forest', line=L),
    layer(rect(96, 170, 204, 12), fill='mid', line=L),
    layer(' '.join(rect(*x) for x in w), line=0.14),
    layer('M50 194H344', line=0.16),
    *SEA,
], light=(66, 58, 16), windows=w)

# 18. Le Commandant Charcot: an icebreaker, its rounded bow riding up, the
# superstructure set forward, among ice and a berg.
w = windows_row(196, 156, 10, 8, 16, 6) + windows_row(110, 176, 10, 7, 16, 12)
S['shipCharcot'] = dict(code='ship_009', layers=[
    layer('M20 206L36 150L66 140L84 170L96 206Z', fill='forest', line=0.16),
    *sea_plane(206),
    layer('M92 190L100 216H318Q348 214 358 196L364 184Z', fill='forest', line=L),
    layer(rect(104, 166, 210, 24), fill='mid', line=L),
    layer('M186 166V140Q186 132 196 132H296Q306 132 310 146V166Z', fill='mid', line=L),
    layer('M240 132V112M240 120H256', line=L),
    layer(' '.join(rect(*x) for x in w), line=0.14),
    layer('M100 198H352', line=0.16),
    layer('M10 222L70 216L90 226L24 232Z M230 230L300 224L330 234L250 240Z M120 252L190 248L204 256L132 260Z',
          fill='ground', line=0.16),
    layer('M40 270H150M220 280H360', line=0.1),
], light=(320, 56, 14), windows=w)

# 19. Le Ponant: a three-masted sailing yacht with tall triangular sails.
w = windows_row(110, 182, 8, 6, 16, 10)
S['shipLePonant'] = dict(code='ship_010', layers=[
    *sea_plane(206),
    layer('M124 182V58L84 182Z M200 182V40L150 182Z M276 182V58L232 182Z', fill='mid', line=L),
    layer('M128 182V62L170 182Z M204 182V46L250 182Z M280 182V64L318 182Z', fill='mid', fo=0.7, line=0.16),
    layer('M60 180L78 214H320L344 178Z', fill='forest', line=L),
    layer('M124 186V54M200 186V36M276 186V54', line=L),
    layer(' '.join(rect(*x) for x in w), line=0.14),
    layer('M68 192H336', line=0.16),
    *SEA,
], light=(70, 60, 16), windows=w)

# 20. Evrima: a yacht whose stern steps down in tiers of terraces, open sea
# and a far headland.
w = windows_row(110, 174, 12, 7, 18, 10)
S['shipEvrima'] = dict(code='ship_003', layers=[
    layer('M300 206L340 180L390 186V206Z', fill='forest', line=0.12),
    *sea_plane(206),
    layer('M36 192L56 216H318L352 184Z', fill='forest', line=L),
    layer('M70 192V180H96V168H122V156H148V144H300L314 168L322 192Z', fill='mid', line=L),
    layer('M70 180H96M96 168H122M122 156H148', line=0.16),
    layer('M210 144V124H262V144M236 124V108', line=L),
    layer(' '.join(rect(*x) for x in w), line=0.14),
    layer('M44 200H340', line=0.16),
    *SEA,
], light=(70, 58, 16), windows=w)


# --- output ---------------------------------------------------------------
def dart():
    tone = {'mid': '_Tone.mid', 'forest': '_Tone.forest', 'ground': '_Tone.ground', 'dark': '_Tone.dark'}
    out = ['// GENERATED by tool/journey_drawings/build.py. Do not edit by hand:',
           '// change the script and run it again.', '',
           "part of 'cs_header_drawing.dart';", '',
           '/// Each journey\'s own drawing, by its journey_code.',
           'const Map<String, HeaderDrawingScene> _journeyScenesByCode = {']
    for name, s in S.items():
        out.append(f"  '{s['code']}': HeaderDrawingScene.{name},")
    out += ['};', '', 'final Map<HeaderDrawingScene, _Scene> _journeyScenes = {']
    for name, s in S.items():
        out.append(f'  HeaderDrawingScene.{name}: _Scene([')
        for ly in s['layers']:
            args = [f"'{ly['d']}'"]
            if ly['fill']:
                args.append(f"fill: {tone[ly['fill']]}")
            if ly['fo'] != 1.0:
                args.append(f"fillOpacity: {ly['fo']}")
            if ly['line'] is not None and ly['line'] > 0:
                args.append(f"line: {ly['line']}")
            out.append(f"    _Layer({', '.join(args)}),")
        cx, cy, r = s['light']
        out.append(f'  ], light: _Light({cx}, {cy}, {r})),')
    out += ['};', '', 'final Map<HeaderDrawingScene, List<Rect>> _journeyWindows = {']
    for name, s in S.items():
        rects = ', '.join(f'Rect.fromLTWH({f(x)}, {f(y)}, {f(wd)}, {f(h)})' for x, y, wd, h in s['windows'])
        out.append(f'  HeaderDrawingScene.{name}: [{rects}],')
    out.append('};')
    return '\n'.join(out) + '\n'


def sheet():
    tones = {'ground': '#16302A', 'mid': '#1B3B33', 'forest': '#23473D', 'dark': '#0E241F'}
    cells = []
    for i, (name, s) in enumerate(S.items()):
        x, y = (i % 4) * 400, (i // 4) * 330
        parts = [f'<g transform="translate({x},{y})"><rect width="390" height="300" fill="{tones["ground"]}"/>']
        cx, cy, r = s['light']
        parts.append(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="#F5EFE1" fill-opacity="0.08"/>')
        for ly in s['layers']:
            fill = tones[ly['fill']] if ly['fill'] else 'none'
            stroke = f'stroke="#F5EFE1" stroke-opacity="{ly["line"]}" stroke-width="1.2"' if ly['line'] else ''
            parts.append(f'<path d="{ly["d"]}" fill="{fill}" fill-opacity="{ly["fo"]}" {stroke} stroke-linecap="round" stroke-linejoin="round"/>')
        for (wx, wy, ww, wh) in s['windows'][:3]:
            parts.append(f'<rect x="{wx}" y="{wy}" width="{ww}" height="{wh}" fill="#F5EFE1" fill-opacity="0.14"/>')
        parts.append(f'<text x="8" y="318" fill="#999" font-size="13" font-family="Helvetica">{s["code"]} {name}</text></g>')
        cells.append(''.join(parts))
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="1600" height="{330 * 5}" viewBox="0 0 1600 {330 * 5}">'
            f'<rect width="1600" height="{330 * 5}" fill="#fff"/>' + ''.join(cells) + '</svg>')


if __name__ == '__main__':
    with open(os.path.join(ROOT, 'lib/core/widgets/journey_drawing_scenes.dart'), 'w') as fh:
        fh.write(dart())
    os.makedirs(os.path.join(ROOT, 'build/journey_drawings'), exist_ok=True)
    with open(os.path.join(ROOT, 'build/journey_drawings/sheet.svg'), 'w') as fh:
        fh.write(sheet())
    print(f'{len(S)} scenes written')
