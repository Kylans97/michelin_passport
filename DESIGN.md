---
name: Mantelier
description: A private members' club for people who travel for exceptional food, wine and hotels.
colors:
  deep-green: "#16302A"
  dark-green: "#0E241F"
  forest-green: "#23473D"
  green-light: "#25453C"
  ivory: "#F4F0E7"
  warm-white: "#FAF7F0"
  background-light: "#F7F2E9"
  text-on-dark: "#F5EFE1"
  secondary-on-dark: "#B8B0A3"
  subtle-border-dark: "#26F4F0E7"
  charcoal: "#1C1D1A"
  taupe: "#726A60"
  subtle-border-light: "#DED8CE"
  terracotta: "#9E4F35"
  terracotta-on-dark: "#D9967C"
  claret: "#6B2E36"
  claret-tint: "#F3E9EA"
  gold: "#AC8244"
  error: "#A23E32"
typography:
  display:
    fontFamily: "Spectral, Georgia, serif"
    fontSize: "36px"
    fontWeight: 300
    lineHeight: 1.11
  screen-title:
    fontFamily: "Spectral, Georgia, serif"
    fontSize: "30px"
    fontWeight: 300
    lineHeight: 1.13
  section-title:
    fontFamily: "Spectral, Georgia, serif"
    fontSize: "26px"
    fontWeight: 400
    lineHeight: 1.15
  place-title:
    fontFamily: "Spectral, Georgia, serif"
    fontSize: "20px"
    fontWeight: 400
    lineHeight: 1.3
  lead:
    fontFamily: "Spectral, Georgia, serif"
    fontSize: "17px"
    fontWeight: 400
    fontStyle: italic
    lineHeight: 1.45
  body:
    fontFamily: "Hanken Grotesk, system-ui, sans-serif"
    fontSize: "16px"
    fontWeight: 400
    lineHeight: 1.5
  metadata:
    fontFamily: "Hanken Grotesk, system-ui, sans-serif"
    fontSize: "14.5px"
    fontWeight: 400
    lineHeight: 1.45
  label:
    fontFamily: "Hanken Grotesk, system-ui, sans-serif"
    fontSize: "11.5px"
    fontWeight: 500
    letterSpacing: "0.12em"
rounded:
  tile: "4px"
  small: "8px"
  medium: "12px"
  card: "18px"
  large: "24px"
  pill: "999px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  base: "16px"
  lg: "20px"
  xl: "24px"
  xxl: "32px"
  section: "40px"
  hero: "48px"
  page-horizontal: "20px"
components:
  page-dark:
    backgroundColor: "{colors.deep-green}"
    textColor: "{colors.text-on-dark}"
  card-light:
    backgroundColor: "{colors.warm-white}"
    textColor: "{colors.charcoal}"
    rounded: "{rounded.card}"
    padding: "20px"
  tile-venue-placeholder:
    backgroundColor: "{colors.ivory}"
    rounded: "{rounded.tile}"
    size: "52px"
  tile-wine:
    backgroundColor: "{colors.claret}"
    textColor: "{colors.claret-tint}"
    rounded: "{rounded.tile}"
    size: "52px"
  button-primary:
    backgroundColor: "{colors.ivory}"
    textColor: "{colors.deep-green}"
    rounded: "{rounded.pill}"
    height: "52px"
  chip-selected:
    backgroundColor: "{colors.terracotta-on-dark}"
    textColor: "{colors.deep-green}"
    rounded: "{rounded.pill}"
---

# Mantelier

## Overview

Mantelier is a private members' club in an app: discover, plan, attend and keep the restaurants, hotels, wine estates and evenings worth travelling for. The interface should feel like a well kept travel journal in a quiet club room. Calm, warm, unhurried. It is never a database and never a promotion.

The north star from `docs/Design/DESIGN_SYSTEM.md` still holds: Mantelier never competes with the memory, it frames it. Photography leads; text supports it; the interface recedes.

High end here means restraint, not volume. A screen earns its luxury through spacing, type and one good image, not through more ornament. When in doubt, take something away.

Most screens are Operate surfaces (finding, planning, recording). Brand lives in precise details: the serif names, the ivory on green, a single terracotta note, the line drawings.

## Colors

- **Deep green** (`deep-green`) is the ground of every main screen. Darker green (`dark-green`) for heroes and bars; `forest-green` and `green-light` for quiet raised areas.
- **Ivory** (`ivory`, `warm-white`) is the second voice: light cards, buttons, tiles, the text on dark (`text-on-dark`). Secondary text on dark is `secondary-on-dark`; never lower opacity on white text instead.
- **Terracotta** is the single accent: an active filter, one small caps label that matters, a link. On dark use `terracotta-on-dark`. One or two terracotta marks per screen at most.
- **Claret** belongs to wine.
- **Gold is reserved for MICHELIN stars and Keys.** Never for an editorial pick, a member number, a badge or decoration.
- Hairlines on dark are `subtle-border-dark` (ivory at 15%); on light `subtle-border-light`.

## Typography

Two families, bundled: **Spectral** (serif) carries names, titles, quotes and numbers that matter; **Hanken Grotesk** (sans) carries interface text, metadata and labels.

- Venue, event and member names are always Spectral. A name is the most important line on a card.
- Quotes and personal words (a bio, a note) use the Spectral italic lead style.
- Metadata (city, dates, counts) is Hanken Grotesk at `metadata`, in `secondary-on-dark` or `taupe`.
- Small caps labels (`label`, letter-spaced) are for orientation only and are used sparingly: one per section at most, never stacked in front of every block.
- Two weights per family in practice. No bold sans headings.

## Layout

- Page side margin is `page-horizontal` (20). Sections are separated by space first (`section` 40), a hairline second, and a heading only when the content needs naming.
- Generous vertical rhythm; never fill space because it is there.
- Content leads, chrome follows. A section opens on its image or its first item, not on a frame around it.
- Lists of venues are rows: a tile, a serif name, one metadata line, a quiet chevron.

## Elevation & Depth

Flat. Depth comes from tone (deep green over dark green, ivory over green), not from shadows. No drop shadows, no glow, no glass. A gradient is allowed only to keep text legible over a photograph or drawing, and then it is a soft fade toward `dark-green`, never a visible band.

## Shapes

- Venue and wine tiles: `tile` (4). Cards and images: `medium` (12) to `card` (18). Buttons and chips: `pill`.
- Borders are hairlines, used to separate, not to box. A block that already has a different tone needs no border.

## Components

- **Venue tile**: the venue's own card photo. Without one, on dark grounds, an ivory tile with the small green Mantelier mark (`tile-venue-placeholder`), never a green tile on green. Wine is a claret tile with a glass.
- **Line drawings** (`CsHeaderDrawing`): the stand-in when a venue or event has no photo. Hottest Places has five of its own (an evening room, a bar counter, the pass at service, terrace lights, a street front at night), used only there. Deep green planes, a thin ivory line at low opacity, one faint round light. They are never content: no names, no dates, no gold. A venue's own photo always replaces them.
- **Editorial image card**: a full width image (photo or drawing) with the text set over a soft fade at the bottom: one small terracotta label, the name in Spectral, one metadata line. No outer border, no inner box.
- **Chips** are for choosing (filters, profile choices). Where something is only shown, prefer a line of text over a row of chips.
- **Venue logos are not used.** We do not hold the rights to them.

## Do's and Don'ts

Do:
- Let one image or one name carry a block.
- Write labels in plain words; let the content say the rest.
- Keep terracotta rare and gold for stars and Keys only.
- Prefer text over pills when nothing is being chosen.
- Check every screen on the green ground at phone size before calling it done.

Don't:
- Box a block in a bordered card when its tone or image already separates it.
- Stack an uppercase label above every section.
- Show a green placeholder on a green page.
- Use venue logos, stock icons as decoration, emoji, or badges that shout.
- Use a dash as a sentence break in copy.
- Add effects for their own sake: shadows, glow, blur, bouncing motion.
