# Onboarding design: build a closet without making it feel like chores

## Goal

Within the first session, a user should get one useful answer to “what should I wear today?” without needing to scan their full wardrobe. The remaining closet can be added gradually because every addition immediately makes Lumii more useful.

The experience should feel like creating a personal style world, not completing an inventory spreadsheet. For the initial women-focused audience, it can be soft, playful, visual, and a little collectible without becoming childish. The reward is a better, more complete outfit recommendation—not artificial points, streaks, pressure, or an endless feed.

## Minimal Home and Navigation

After onboarding, Home should not turn into a dashboard. Its resting state is a single main prompt and one tiny persistent navigation/escape control. It remains available while a user is composing a request or editing her representation, so she can leave a flow without abandoning it. Weather, schedule, and active-plan context should appear only when useful. In an active styling session, the representation itself is the main interface: tapping a worn piece reveals the small amount of information and the swaps that matter for that piece in this look.

## The first-session flow

### 1. Start with today, not the closet

Lumii first opens with a polished, traditional default prompt shaped by the current time and any permissioned weather—then asks what the user is dressing for today: timing/location, vibe, planned activities, and temporary context such as being bloated, needing comfort, or expecting photos. It should also let the user signal whether she wants a quick answer or a more conversational style session, and how much of a look she wants to build today, without making either choice feel like setup work.

As approved context and routine evidence accumulate, onboarding should gradually disappear and the home can become more personal: first drawing on known preferences and closet availability, then later on approved calendar context and repeated patterns. It must retain a single open prompt for any unexpected request and never pretend to know a new user better than it does.

This turns capture into a specific mission: “Let’s build enough of your closet to dress you for today.”

### 1a. Find the vibe before asking for inventory

Lumii should offer a short, optional, playful preference discovery moment before or alongside the first capture. It is inspiration, not a style quiz with a verdict. A user can answer in whatever way is easiest: name fictional characters, celebrities, eras, places, aesthetics, or brands; pick between a few visual directions; describe what they want to feel like; save an existing outfit; or add a few images they love, dislike, or want to understand. For example: “I want Blair Waldorf when she is off duty, not costume-prep,” or “I like this Pinterest outfit but not the shoes.”

Lumii should translate the input into editable hypotheses—silhouette, formality, color, styling energy, layers, and practical needs—and show the user what it understood. It must not overfit to a character or aesthetic, infer identity from an inspiration image, or make the user complete a lengthy quiz.

### 1b. Let the app demonstrate itself

Before a user has a closet, Lumii should be able to demonstrate the whole experience using an explicitly fictional, configurable sample person and sample closet. The sample must cover varied occasions, body-state/comfort choices, weather, foundations, a product-evaluation verdict, and a lookbook—not only the founding user's taste. A new user can adjust the sample person’s high-level context, try a prompt, inspect why a choice was made, and then replace the example with their own items whenever ready. Sample data is clearly labeled, separate from personal data, and removable.

### 2. Build the look the user actually needs

Do not impose a universal starter-set checklist. Lumii should begin from the user's first real request and calculate the smallest useful capture mission for that situation. For a rainy internship day, it might request a fitted base, one work-appropriate bottom, a weather layer, and shoes; for dinner, it might request a dress or top/bottom route plus the relevant foundation and outer layer.

Ask for the next most decision-relevant item one at a time, explain why it matters, and make an honest recommendation as soon as the available information supports one. If the user has not added enough for credible options, Lumii should state the exact missing role and offer a sample-closet demonstration or a saved-for-later path. Progress is described through real coverage—“I can now build you a rainy-day work look”—not inventory count.

### 3. Capture in short, satisfying rounds

Every round has a clear purpose and a quick visual payoff:

- **The daily essentials:** the pieces worn most often.
- **The weather layer:** sweater, jacket, rain layer, or scarf that protects the full-day plan.
- **The shoe shelf:** shoes that make the outfit physically possible.
- **The sparkle round:** jewelry, bags, belts, glasses, socks, and hair accessories.
- **The finish round:** optional makeup, hair, and foundation garments.

The user can stop after any round and get a recommendation. An incomplete closet is not a failure.

## Capture mechanics

### Individual garments

Use front/back capture with an immediate item card. Auto-detect category, color, and likely attributes; ask only the highest-value correction instead of a long form. Let the user add a natural-language note by voice or text.

### Accessories as a treasure hunt

Accessories should not require a separate perfect photo session for every tiny item. Offer an **Accessory Sweep**: place several items on a contrasting surface or in a tray, photograph the group, let Lumii separate the visible objects, then confirm the selections in a quick swipe stack. Support a later detail shot for pieces where material, color, or condition matters.

Capture categories include jewelry, bags, belts, scarves, hats, socks, glasses, hair clips, bows, headbands, and other hair accessories. Lumii should surface accessory gaps in a look: “This outfit has no warm layer,” “a gold earring would complete the neckline,” or “this hairstyle hides the hair clip you planned to wear.”

### Beauty and hair

Beauty and hair onboarding is strictly optional. A user can start with preferences such as “I like glowy makeup,” “I never wear foundation,” “I need low-heat hairstyles,” “my hair does not hold curls well,” or “I only have five minutes.” Product inventory and a reference photo can be added later.

Makeup, hair, and nails should be captured as looks, products, and practical constraints:

- Favorite everyday, night-out, professional, and experimental makeup looks.
- Products and shades, if the user wants product-aware suggestions.
- Hairstyle options, routine time, heat tolerance, hold, weather/humidity behavior, and hair accessories.
- Nail colors, finishes, shape/length, art, favorite manicure/pedicure looks, upkeep, and activity constraints.

### Detailed private avatar setup

Detailed avatar setup is optional and should never block the first outfit recommendation. Lumii should invite the user to do it during onboarding, plainly explain the benefit and privacy boundary, and make “skip for now” equally easy. When a user chooses it, Lumii can guide fitted-clothing photographs and optional turning video, then propose a detailed body/appearance model for review. It may estimate useful garment measurements, visual proportions, hair/eye color, complexion/shade for makeup matching, and other visible features.

Sensitive fields must be reviewed rather than silently inferred. The user should explicitly control and correct information about body distribution, where they tend to bloat, support needs, breast shape/foundation preferences, and what they want to emphasize or soften. All of this can be changed later in Settings or temporarily for one session.

### The personal reveal: “Lumii gets me”

After the user has supplied enough style/body/appearance input to want a personal model, Lumii should show a private, editable reveal: their chosen representation (flat lay, body double, or personal-photo avatar), the style directions it understood, selected fit/comfort priorities, and a small preview of how those inputs change a real outfit recommendation. This is the emotional onboarding payoff—not a beauty score, body report, or fixed label.

The reveal should have four warm, useful sections:

- **Your aesthetic mix:** the multiple directions, color/finish preferences, and styling energy the user recognizes in herself.
- **What you are building toward:** current goals and the user's future style arc, expressed in her own terms.
- **What already works:** specific, evidence-backed strengths such as a recurring color relationship, silhouette, styling instinct, or practical formula—not generic compliments or judgments about her body.
- **Fun places to explore:** optional, clearly labelled experiments inspired by the profile, such as a different third piece, a new accessory scale, a beauty variation, or an adjacent style direction. Each needs a "not for me," "save for later," and "show me why" path.

The reveal should use the user's own language where possible, explain the evidence behind each insight, and offer immediate paths to refine it, select a different representation, add a first look, or ask “dress me today.” It must work gracefully for users who skip photos or body details: their profile can still be a visual style card plus a mannequin or flat-lay preview.

### Lookbook and inspiration capture

At any point, a user should be able to add a look to a lookbook from a photo of herself, a private reference image of someone else, an item/product page, a saved Lumii outfit, a screenshot, a search result, or a short natural-language note. Lumii should ask only for a lookbook name when necessary, preserve the original source and user note, and extract editable styling ideas rather than treating another person's image as a body template. The user can attach feedback such as “love the color story, not the cut,” “this worked on me,” “need a bra solution,” or “save for internship.”

### Search that understands both exact words and intent

Search should be visible and useful from the first session across the closet, outfits, lookbooks, inspiration, and Shop. It must support exact words and filters (for example, “cream cardigan,” “clean only,” “low-rise,” “under $80”) alongside natural language (“what can I wear to feel like this but not get cold?” or “find the skirt I wore with the trench”). Lumii should translate an intent query into editable filters, show why results matched, preserve literal search when that is what the user asked for, and let the user save a useful search as a lookbook or shopping watch.

## Delighting without manipulation

- After a small batch, immediately show real outfits, swaps, and weather solutions that the user has unlocked.
- Reveal a growing visual wardrobe wall and a “most useful next five” capture suggestion.
- Use gentle optional quests tied to real needs: “Add one bag so tomorrow’s outfit can be complete,” not “maintain your streak.”
- Let a user import from a retailer URL, screenshot, receipts, or purchases to avoid photographing everything.
- Offer an “I’ll do this later” path for all optional questions and let the user scan while doing laundry, unpacking, or getting dressed.
- Celebrate discoveries: “You already own two pieces that recreate this saved look.”

## Visual and interaction direction

- Use delight in small moments: a garment settling into a wardrobe wall, a subtle sparkle when an accessory completes a look, or a satisfying before/after outfit comparison.
- Keep the home calm; reserve the more tactile “dress this look” interaction for an active styling session, where garments can visibly layer onto the user’s chosen representation and a stylist-like explanation accompanies each meaningful change.
- Let users immediately choose light, dark, or system appearance and an accessible accent color; this should feel like a small ownership moment, not another required setup task.
- Keep the interface calm when the user is rushed. The Today flow should prioritize the answer, weather preparation, and simple swaps over decoration.
- Avoid noisy badge counts, mandatory streaks, confetti on routine actions, fake urgency, infantilizing copy, and infinite scrolling.
- Treat the user as stylish and capable. The app can be friendly and playful without talking down to her.

## Completion criteria

### Personal-recognition moment

The first “Lumii gets me” moment is the optional profile-and-avatar reveal after onboarding. The user should recognize herself in the style and practical priorities reflected there, understand exactly what Lumii will use, and be able to correct it instantly.

### First useful outfit moment

Lumii is ready to make a useful first recommendation when it has enough clean/available items to propose at least two distinguishable outfits for the requested day, plus enough contextual data to flag key missing information. It should be honest when it cannot recommend a full look yet and say exactly which one or two items would increase confidence most.

The first selected outfit is automatically saved to Today. The user can see it as a flat lay immediately, and may opt into a mannequin/body double or private-photo representation later. This avoids blocking the first useful moment on a body-photo setup.
