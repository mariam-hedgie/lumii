# UI direction

## Core feeling

Lumii should feel editorial and clean, but never cold, static, or corporate. It is a private style space with real visual life: an intelligent personal stylist’s workspace, not a generic productivity dashboard or a dress-up game.

## What that means in practice

- **Editorial restraint:** generous space, clear hierarchy, refined readable typography, focused copy, and a small number of meaningful controls at once.
- **Real visual richness:** garments, textures, color relationships, and look imagery do the visual work. Use subtle depth, shadow, layering, and motion to make objects feel handled rather than pasted into rigid cards.
- **Alive interaction:** an item can settle into a closet, a layer can move onto the chosen representation, and comparisons can respond smoothly to a swipe. Motion should clarify state or create a quiet moment of delight, never delay a rushed decision.
- **Stylist-like canvas:** during an active dressing session, the chosen representation and the outfit are central. The interaction should feel precise and human-curated: compare, swap, inspect, ask why, and make the call.
- **Calm utility at home:** the Assistant Home uses visual warmth but is intentionally almost empty at rest: one main prompt and one tiny persistent navigation/escape control. Do not fill it with dashboard cards. Weather, plan, and schedule context appear only when material to the current decision; the control remains reachable while prompting and during avatar or look editing.
- **The outfit is the interface:** in a dressing session, the character and worn layers are the primary controls. Tap an item for a concise contextual inspector—why it is there, its fit/coverage/comfort information, required underlayers, and sensible swaps—rather than surrounding the character with permanent controls or panels.
- **Phone inspector behavior:** the first tap should use a low, non-blocking bottom quick strip, not an immediate full-height sheet or labels over every garment. It shows the item name, one most-important note, and one likely action. A tap on Details or upward drag expands the inspector; tapping away returns to the clean character canvas.

## Interface language

Lumii writes in **lowercase, everywhere**. One rounded type family, one voice, no
all-caps eyebrows and no Title Case buttons. The wordmark is **lumii** even at the
start of a sentence.

The lowercase is the design, so it has to be total — a screen with a lowercase
title over sentence-case body copy reads as an unfinished decision rather than a
choice. Hierarchy comes from size, weight, tracking, and space, never from a
change of case.

What keeps its own capitalisation: **the person's own words** (a garment they
named, a note they wrote, a request they typed), which are preserved verbatim as
a matter of principle, and **values the system formats**, such as dates.

`LumiiTests/CopyStyleTests.swift` enforces the part of this a test can see.

## Accent colour

An accent does two jobs with two different contrast rules, so it is **two tokens**:

- **`accentFill`** — the primary button, the send circle, a selected chip. A
  surface, with text drawn on top of it. Held to 3:1 against every ground
  (WCAG 1.4.11). Never carries text of its own.
- **`accentInk`** — an accented word or glyph. Held to 4.5:1 against every ground
  *and* against the accent wash. Never becomes a background.

Text on a fill is **espresso ink**, not white. That is what lets a fill stay light:
a single token held to the text rule can only ever be a deep, heavy colour, which
is how Lumii ended up with a strawberry that was really a dark crimson.

Eight accents and three state colours cannot all be told apart by hue — an apricot
accent sits near caution amber, a cool accent near the "unknown" slate. Lumii
resolves that the way WCAG 1.4.1 asks: **meaning never rides on colour alone.**
Every state carries a word and a symbol as well as a colour.

## Explicitly avoid

- A static grid of generic cards, dense dashboard chrome, or excessive controls.
- Blocky, toy-like, Roblox-style, or uncanny cartoon avatars.
- Arbitrary 3D effects, progress bars, points, streaks, collectible mechanics, or confetti used as a substitute for real usefulness.
- A one-size-fits-all pink/feminine skin; the light/dark/system and accent-color controls must genuinely personalize the interface.

## Representation bar

- Flat-lay and garment-only views should feel editorial, tactile, and true to the item’s actual color/detail.
- Mannequin/body-double views should be elegant, neutral, and clearly a styling representation—not a game character or a claim of exact fit.
- Personal-photo views should preserve the person’s supplied imagery and clearly distinguish generated previews from photographs.

## First-slice visual acceptance

The iPhone capture-to-styling slice must demonstrate this direction through the Assistant Home, camera/capture review, item card, profile reveal, and dressing session. Before accepting the slice, review simulator screenshots and the live interaction for hierarchy, visual fidelity, motion restraint, loading/error states, accessibility, light/dark/system behavior, and accent-color consistency.
