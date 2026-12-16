// The app's PhotoFramingEditor in the browser: drag to move the photo,
// pinch (a trackpad pinch too) or the slider to zoom, inside the frame it
// will really be shown in. Two targets, as in the app, each with only its
// own frames: the header crop (focus_x/focus_y/zoom) and the card crop
// (card_focus_x/card_focus_y/card_zoom).
//
// The header frame is the app's hero on a phone: the screen's width by
// 300 points (a private chef's 320) plus the status bar, with the status
// bar and the toolbar drawn over the top of the photo. On the website the
// shape is that of a 393-point-wide iPhone with a 59-point status bar and
// the 56-point toolbar shaded, the phones most members use; the app's
// editor measures the phone it runs on, so a frame there can differ by a
// few points from this one.
//
// The card frame is 1:1 (a chef's 4:5), with Explore's 4:3 card beneath
// for restaurants, hotels and estates, since one card crop serves both.
import { MAX_ZOOM, MIN_ZOOM, applyFraming, clamped, sameFraming, type Framing } from './venue-photos';

const PHONE_WIDTH = 393;
const STATUS_BAR = 59;
const TOOLBAR = 56;

export interface FramingEditor { el: HTMLElement; get(): Framing; set(f: Framing): void }

function make<K extends keyof HTMLElementTagNameMap>(tag: K, cls?: string, text?: string): HTMLElementTagNameMap[K] {
  const el = document.createElement(tag);
  if (cls) el.className = cls;
  if (text != null) el.textContent = text;
  return el;
}

export function framingEditor(opts: {
  src: string;
  target: 'header' | 'card';
  isChef: boolean;
  initial: Framing;
  defaultFraming: Framing;
  onChange?: (f: Framing) => void;
}): FramingEditor {
  const isHeader = opts.target === 'header';
  let framing = clamped(opts.initial);
  const root = make('div', 've-framer');
  root.append(make('p', 've-label', isHeader ? 'As the header' : 'As a card'));
  root.append(make('p', 've-hint', isHeader
    ? 'Drag to position, pinch to zoom. The shaded strip sits behind the status bar and buttons.'
    : 'Drag to position, pinch to zoom.'));

  const frame = make('div', `ve-frame ${isHeader ? 'header' : opts.isChef ? 'card chef' : 'card'}`);
  frame.tabIndex = 0;
  frame.setAttribute('role', 'group');
  frame.setAttribute('aria-label', 'Photo position and zoom. Arrow keys move the photo, plus and minus zoom.');
  if (isHeader) {
    const heroHeight = (opts.isChef ? 320 : 300) + STATUS_BAR;
    frame.style.aspectRatio = `${PHONE_WIDTH} / ${heroHeight}`;
    const strip = make('div', 've-covered');
    strip.style.height = `${((STATUS_BAR + TOOLBAR) / heroHeight) * 100}%`;
    frame.append(strip);
  }
  const img = make('img');
  img.src = opts.src;
  img.alt = '';
  img.draggable = false;
  frame.prepend(img);

  const zoomRow = make('div', 've-zoom');
  const slider = make('input');
  slider.type = 'range';
  slider.min = String(MIN_ZOOM);
  slider.max = String(MAX_ZOOM);
  slider.step = '0.01';
  slider.setAttribute('aria-label', 'Zoom');
  const reset = make('button', 've-link', 'Reset');
  reset.type = 'button';
  zoomRow.append(make('span', 've-zoom-icon', '−'), slider, make('span', 've-zoom-icon', '+'), reset);

  const previews: HTMLImageElement[] = [img];
  root.append(frame, zoomRow);
  if (!isHeader && !opts.isChef) {
    root.append(make('p', 've-label', 'In Explore'));
    const explore = make('div', 've-frame explore');
    const ei = make('img');
    ei.src = opts.src;
    ei.alt = '';
    explore.append(ei);
    root.append(explore);
    previews.push(ei);
  }

  function render() {
    for (const p of previews) applyFraming(p, framing);
    slider.value = String(framing.zoom);
    slider.setAttribute('aria-valuetext', `Zoom ${framing.zoom.toFixed(1)} times`);
    reset.disabled = sameFraming(framing, opts.defaultFraming);
  }
  function set(next: Framing, notify = true) {
    const c = clamped(next);
    if (sameFraming(c, framing)) return;
    framing = c;
    render();
    if (notify) opts.onChange?.(framing);
  }

  // A drag moves the photo with the finger. With cover-fit the image is
  // shown at s0 = max(W/iw, H/ih), then zoomed by z around its focus, so
  // its left edge sits at fx * (W - iw * s0 * z); moving it by dx needs
  // dfx = dx / (W - iw * s0 * z). No slack on an axis, nothing to move.
  function panBy(dx: number, dy: number) {
    const iw = img.naturalWidth;
    const ih = img.naturalHeight;
    const W = frame.clientWidth;
    const H = frame.clientHeight;
    if (!iw || !ih || !W || !H) return;
    const s0 = Math.max(W / iw, H / ih);
    const slackX = W - iw * s0 * framing.zoom;
    const slackY = H - ih * s0 * framing.zoom;
    set({
      ...framing,
      focusX: Math.abs(slackX) < 0.5 ? framing.focusX : framing.focusX + dx / slackX,
      focusY: Math.abs(slackY) < 0.5 ? framing.focusY : framing.focusY + dy / slackY,
    });
  }

  const pointers = new Map<number, { x: number; y: number }>();
  let pinchStart = 0;
  let zoomAtPinch = 1;
  const distance = () => {
    const [a, b] = [...pointers.values()];
    return Math.hypot(a.x - b.x, a.y - b.y);
  };
  frame.addEventListener('pointerdown', (e) => {
    frame.setPointerCapture(e.pointerId);
    pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (pointers.size === 2) { pinchStart = distance(); zoomAtPinch = framing.zoom; }
  });
  frame.addEventListener('pointermove', (e) => {
    const last = pointers.get(e.pointerId);
    if (!last) return;
    const dx = e.clientX - last.x;
    const dy = e.clientY - last.y;
    pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (pointers.size === 2 && pinchStart > 0) {
      set({ ...framing, zoom: (zoomAtPinch * distance()) / pinchStart });
      panBy(dx / 2, dy / 2);
    } else if (pointers.size === 1) {
      panBy(dx, dy);
    }
  });
  const end = (e: PointerEvent) => { pointers.delete(e.pointerId); if (pointers.size < 2) pinchStart = 0; };
  frame.addEventListener('pointerup', end);
  frame.addEventListener('pointercancel', end);
  // A trackpad pinch arrives as a wheel event with ctrlKey set.
  frame.addEventListener('wheel', (e) => {
    if (!e.ctrlKey) return;
    e.preventDefault();
    set({ ...framing, zoom: framing.zoom * Math.exp(-e.deltaY / 100) });
  }, { passive: false });
  frame.addEventListener('keydown', (e) => {
    const step = 8;
    const moves: Record<string, [number, number]> = { ArrowLeft: [-step, 0], ArrowRight: [step, 0], ArrowUp: [0, -step], ArrowDown: [0, step] };
    if (moves[e.key]) { e.preventDefault(); panBy(...moves[e.key]); }
    else if (e.key === '+' || e.key === '=') { e.preventDefault(); set({ ...framing, zoom: framing.zoom + 0.1 }); }
    else if (e.key === '-') { e.preventDefault(); set({ ...framing, zoom: framing.zoom - 0.1 }); }
  });
  slider.addEventListener('input', () => set({ ...framing, zoom: Number(slider.value) }));
  reset.addEventListener('click', () => set(opts.defaultFraming));

  render();
  return { el: root, get: () => framing, set: (f) => set(f, false) };
}
