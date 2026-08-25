# First-screen flow: Today

## Job of the screen

The first screen is not a dashboard, a closet grid, or a chat transcript. It has one job: let someone say what they need to wear and move them directly into a useful, editable outfit decision.

It starts sparse and becomes richer only after a real request. The user should be able to get a credible first answer in roughly one minute, while retaining room to talk through a look for as long as they want.

## State 1: resting Home

At rest, the iPhone screen contains only:

- A visually quiet Lumii/menu control in the top safe area. Its actual touch target remains accessible, but it should not read like a navigation bar.
- One large, central prompt: **“What are we getting dressed for?”**
- A single-line example inside or directly below the composer, such as: *“Dinner, but I’ll be walking and it might rain.”* It is guidance, not a carousel of suggestions.
- A small attachment affordance within the composer for a photo, inspiration image, product link, calendar plan, or existing outfit. It opens only when requested.

There is no default avatar, weather card, calendar card, outfit feed, streak, or list of destinations. When a permissioned condition is genuinely important, it is stated concisely in the prompt context rather than becoming its own permanent module—for example: *“Rain after 6 — I’ll factor in what to bring.”*

The prompt wording earns familiarity gradually:

- New or low-context user: **“What are we getting dressed for?”**
- With trustworthy current context: **“What do you need for today?”**
- With sufficient approved routine evidence: a specific but editable invitation, never an assumed plan.

## State 2: focused composer

When the field is tapped, it becomes the focus of the screen without launching a separate chat page. The user can type naturally, dictate, attach something, or revise the text. The tiny navigation/escape control remains available.

Lumii does not force forms for occasion, weather, body state, level of effort, or beauty. It extracts what it can, presents only a missing high-impact constraint if needed, and accepts ordinary language such as “bloated,” “date night,” “I need to be warm later,” or “I want the full thing.”

## State 3: first answer becomes a dressing session

After submit, Lumii briefly acknowledges the interpreted constraints, then transforms the same screen into a dressing session instead of adding chat bubbles. The phone layout prioritizes:

1. A short, decisive recommendation line at the top: **“Here’s the move.”** It names the outfit in plain language and gives one consequential reason or caveat—never a paragraph.
2. The chosen representation as the central canvas, dressed in the selected layers. No representation appears before there is an outfit to inspect.
3. A small outcome cue only when useful, such as *“Bring the cardigan: cooler after 7”* or *“This neckline needs the convertible bra.”*
4. The persistent prompt dock at the bottom, ready for edits: **“Make it warmer”**, **“Less basic”**, **“What bra?”**, **“Show sitting”**, or a fully new request.

This is the first response format whether the user wants one decisive answer or a longer creative-director conversation. Lumii starts with one strong style idea, then helps edit it piece by piece. In a rush, the user can accept that direction immediately. In a deeper session, she can change one piece at a time without having to restart or choose from a giant outfit generator.

## Item interaction on the canvas

The character is not decoration. Every worn item is tappable. A first tap uses the low quick strip defined in the product vision:

- Item name and thumbnail.
- The single most useful fact for this look: fit/comfort, coverage, weather, or dependency.
- One primary action, normally **Swap**.

An upward drag or **Details** expands the item inspector. The expanded view can reveal why Lumii chose the item, fit notes, foundation needs, material/care constraints, weather/activity implications, and relevant alternatives. It should not show every stored tag by default.

### Swapping a piece

Choosing should feel like editing a good initial outfit, not searching through a database:

1. Tap the worn item on the character.
2. Tap **Swap** in the quick strip.
3. Lumii opens a short, visually led swap tray with a small ranked set of credible replacements for that role. Each option shows the garment image, name, and one reason it changes the current look—such as *more comfortable sitting*, *warmer later*, *more feminine*, or *works with your everyday bra*.
4. Tap an option to preview it on the representation immediately. The prior piece remains one-tap Undo, and **Keep** confirms the change.

The tray must not require a horizontal scavenger hunt or a full closet grid. It initially limits choices to the best few context-appropriate items; **Find something else** opens literal/natural-language search when the user wants more control. The persistent prompt works at every point, so “make the skirt black,” “show trousers instead,” or “use something I have not worn recently” can produce a targeted replacement without the user manually filtering categories.

### Copying from a lookbook or reference

Lookbooks, inspiration images, saved outfits, and products are editable source material. A user can tap a whole outfit or select a visible item in a reference, then choose **Use in this look**. This copies a temporary style recipe—not a misleading claim that the exact external garment is already owned.

- A whole-outfit paste maps the reference’s layers, silhouette, color relationship, and styling energy to the closest credible owned items, then previews that starting point on the character.
- A single-piece paste targets the corresponding current role: for example, use the reference jacket with the user’s present top and trousers, or use the reference skirt as the bottom swap.
- If Lumii has no credible equivalent, it says so clearly and offers the closest owned substitute, a targeted search, or a separately labelled shopping candidate. It never silently replaces a recognizable reference item with an unrelated one.

The paste result always has **Keep** and **Undo**. The original active outfit is preserved until Keep, so a reference is safe to try rather than a destructive edit.

## What happens when Lumii lacks closet data

Lumii should never make the first screen feel broken because a closet is incomplete.

- If the user has enough relevant items, it makes the outfit recommendation.
- If one key role is missing, it asks for that exact item next: *“Send your shoes you could walk in tonight, and I’ll finish this.”*
- If the user has not added a closet yet, it offers one contained capture mission tied to the request, plus an equally clear **Try the sample closet** or **Save this for later** route.

It must explain why the next input helps and never send the user into a broad inventory checklist.

## Acceptance criteria for the first iPhone build

- A new user understands they can simply describe the day without setting up a profile first.
- The resting screen contains no persistent cards beyond the prompt and discreet navigation/escape control.
- A submitted request visibly becomes an editable outfit session rather than a chat transcript.
- The character remains central and inspectable; the first item interaction does not hide it behind a full panel.
- Changing a piece takes two obvious actions—tap item, then Swap—and a replacement previews immediately with a clear Undo/Keep path.
- A reference outfit or a selected reference piece can be used in the active look with a clear preview, source-aware mapping, and Undo/Keep path.
- The bottom prompt remains usable throughout the session.
- The no-closet path asks for only the next useful capture and provides sample/save alternatives.
