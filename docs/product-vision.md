# Product vision

## Thesis

Lumii is not primarily a digital closet, outfit-collage tool, or AI shopping feed. It is a private, evolving model of the relationship between a person, their body, their clothes, their life, and their taste.

Its core question is:

> Given how I feel and look today, what I am doing, what I own, what I tolerate, and what I want to express, what should I wear or buy—and what will it realistically require underneath, on top, and throughout the day?

Clothes do not have one permanent score. Bodies do not feel identical every day. An outfit is not simply a top plus a bottom. Lumii must consider movement, sitting, eating, temperature changes, bloating, sensory comfort, coverage, support garments, laundry availability, transportation, venue expectations, and changing intent.

Lumii's first audience is women. It should understand real women's language and practical choices: coverage and support, body fluctuations, beauty preparation time, an outfit that looks different once a jacket comes off, a visible-bra concern, a nail length that makes an activity impractical, wanting to look attractive without discomfort, or choosing an outfit that works from class to dinner. It must treat those needs as normal user-defined constraints, never as beauty standards to impose.

## Product principles

1. **Reality before aesthetics.** A look that fails when sitting, walking, bending, eating, sweating, or taking off a coat is not a good recommendation.
2. **The user is the authority.** AI observations remain suggestions until confirmed. Never replace original user language with inferred tags.
3. **Preferences have scope.** A preference may be permanent, temporary, occasion-specific, body-state-specific, experimental, or explicitly overridden.
4. **Personalization is contextual.** “I disliked this” should retain why, when, where, and under what conditions.
5. **Use the closet before selling more clothes.** Shopping recommendations are a distinct mode.
6. **Body data is sensitive.** User photos, measurements, weight/fluctuation data, underwear, and fit notes demand local encrypted defaults and explicit consent.
7. **Generated imagery has uncertainty.** Clearly distinguish known facts, visual estimates, user-confirmed fit, and unknowns.
8. **No lock-in.** Support a complete, useful export.
9. **Delight without manipulation.** The initial experience should be women-focused, cute, and fun, while avoiding forced gamification, noisy engagement loops, and assumptions about how a woman should look or dress.
10. **Personal presentation.** Lumii's interface should be adaptable to the user's visual comfort without tying app appearance to a presumed aesthetic or collecting unnecessary data.

## Capability model

### 1. Closet graph

One physical item has multiple images and possibly multiple roles. A button-down may be a shirt, overshirt, swim cover-up, or waist layer. A dress may be worn alone, over a turtleneck, or as a skirt under a sweater.

For every item, Lumii should be able to preserve or collect:

- Front, back, side, detail, label, closure, lining, texture, defect, and worn photos.
- Category, possible roles, silhouette, fabric, stretch, opacity, lining, closure, rise, neckline, hem, hardware, pattern, exact colors, warmth, weight, formality, movement restrictions, care, condition, and sensory notes.
- Fit by body state and time: tight after eating; comfortable standing but not sitting; rides up while walking; bra strap visible; waistband folds when bloated.
- Provenance and confidence: retailer-provided, image-inferred, user-confirmed, or unknown.
- Availability: clean, worn-but-rewearable, laundry, drying, tailoring, repair, lent, packed, stored, listed for resale, donated, lost, or unavailable.

Capture must support front/back photos and fast review. Natural-language notes should remain intact while being translated into editable, useful language: “linty, so casual only,” “dusty rose rather than pink,” or “looks comfortable but hurts after dinner.”

### 2. Evolving self model

Avoid one fixed body or style profile. Model separately:

1. Relatively stable facts: measurements, proportions, sensitivities, accessibility needs.
2. Long-running tendencies: gold-jewelry preference, heel tolerance, preferred coverage.
3. Today state: bloated, tender, tired, sensory-sensitive, menstruating, hot, cold, swollen, wanting compression, or avoiding compression.
4. Session intent: sexy, invisible, authoritative, playful, low-effort, experimental, photo-ready, or physically unrestricted.

Today-state controls should be optional and expire automatically. The user can describe the state naturally or change an adjustable body double without making medical or moral claims.

### 2a. Editable personal style system

Lumii should turn a rich style brief into a living system of controls, not assign the user one permanent aesthetic. The profile can hold multiple active style directions, their relative priority, the occasions where they apply, and a desired future direction. Each direction is editable in natural language and through clear visual controls; it can be paused, made experimental, or overridden for a session.

The system should support:

- A **style mix** rather than a single label: for example, casual Y2K, California ease, soft feminine, Northeast-preppy, and an emerging polished-work direction.
- A **style arc**: what feels right now, what the user is growing into over the next few years, and what should remain occasional rather than becoming their whole wardrobe.
- **Silhouette and fit rules** split into "love," "usually avoid," "only with a specific styling solution," and "open to experiment." These can cover rise, inseam, waist placement, top length, neckline, volume, structure, bra compatibility, support, and garment behavior.
- A palette with core colors, accents, color-to-mood associations, metal/accessory preferences, and user-defined exceptions.
- Named **occasion modes** and outfit formulas, such as campus, date night, internship, casual weekend, polished work, and a fast default formula.
- A shopping filter that recognizes what earns repeat wear, complements the existing closet, and supports the user's style arc versus an isolated micro-trend or one-photo purchase.
- A beauty finishing profile that connects hair, makeup, nails, jewelry, and outerwear to the chosen clothing direction without making any step mandatory.

Lumii should explain which part of the user’s style system drove a suggestion: "the fitted base keeps the shape you like; the cardigan brings in the soft feminine/preppy layer; the trousers make it work-ready." It should never imply that a profile is a rulebook or punish a playful deviation.

### 3. Detailed body and appearance model

Lumii should support a private, detailed model for users who want it. Setup can combine guided full-body photos in fitted clothing, optional front/side/back/turning video, manual measurements, and user review. The goal is a garment-relevant 3D representation and useful styling context—not a medical assessment.

With explicit approval, the profile can include:

- Confirmed height and detailed visual proportions and garment-relevant measurements, with user-editable confidence. Weight or weight-change context is optional private styling input, never required or treated as a quality score.
- Foot size and shoe-fit information.
- Hair type, color, texture, length, and styling behavior.
- Eye color and complexion/shade information for makeup/color matching, without dermatologic claims.
- User-described or user-confirmed patterns such as where they tend to feel bloated, need more support, prefer softness/compression, or experience a garment fitting differently.
- User-directed style goals: what they want to emphasize, soften, highlight, or leave unremarked in a particular session.
- Breast shape/support and foundation-garment preferences when the user elects to provide them.

Computer vision may produce estimated landmarks and measurements to reduce manual entry, but it must present sensitive inferences for review rather than asserting them as truth. The user can correct every field, reject an estimate, delete it, or set a temporary per-session override. Lumii must make clear that body/appearance data is private styling input, not a diagnosis or objective beauty score.

After onboarding, Lumii's first emotional payoff should be a private, editable **personal reveal**: a user-selected avatar representation and a plain-language profile that shows the style directions, fit/comfort priorities, and visible inputs Lumii understood. It should include the user's aesthetic mix, goals/style arc, specific evidence-backed strengths, and optional adjacent experiments worth exploring. It should demonstrate that understanding with a small outfit preview or comparison, preserve the user's language, show why an insight exists, and provide immediate correction controls. This recognition moment is distinct from—and should lead naturally into—the first practical magic moment of choosing an outfit for today.

### 4. Complete-outfit engine

Treat an outfit as a dependency graph, not a flat list:

- Foundation: bra, bralette, pasties, tape, underwear, shapewear, slip, hosiery, base layer.
- Main garments: top, bottom, dress, jumpsuit, set.
- Functional layers: undershirt, thermal, cardigan, jacket, coat, rain layer.
- Foot system: socks/hosiery, shoes, insoles, blister prevention.
- Accessories: jewelry, belt, bag, scarf, hat, hair accessories, glasses.
- Practical extras: umbrella, stain strategy, spare layer, fashion tape, safety pin.

Lumii should surface dependencies with an explanation. Example: “This neckline exposes your everyday bra straps. Use the convertible bra already in your closet, embrace visible straps intentionally, or swap the top.” It should consider opacity, seams, contrast, back and side exposure, support, movement, adhesive tolerance, bathroom difficulty, and expected wear duration.

Foundation-garment and lingerie guidance is a practical fit tool, not sexual content. A user should be able to ask questions such as whether a bra will spill at the side, whether an underwear cut will show at the hip or under a garment, whether a bodysuit needs a different bra, or whether a particular set is likely to remain comfortable while moving and sitting. Lumii should answer with a clearly labelled combination of known garment measurements/materials, user-confirmed fit history, and visual-preview uncertainty—never body judgment or false certainty.

### 5. Reality-aware virtual try-on

Provide three modes:

- **Personal photo model:** encrypted pose photos and, optionally, a short reference video.
- **Measurement body double:** adjustable proportions with neutral controls; no ideal-body scoring.
- **Garment-only studio:** a layered outfit canvas without a body.

The personal-photo model and body double should be interactive rather than a single static pose. Use AI and computer vision to support front, side, back, and rotatable/inspectable perspectives, so a user can study silhouette, coverage, layering, hair, and accessories from relevant angles. Treat any generated or inferred view as a preview: identify it as such, show confidence/unknowns, and never imply that it reveals unphotographed physical detail or guarantees fit.

For foundation garments and lingerie, the default personal representation must stay covered in simple, non-sheer, neutral underwear (for example, a basic black bra and briefs) or use the body double/garment-only studio. Lumii may layer a user-selected lingerie or underwear item onto that covered representation when the user is explicitly working on it, but it must never generate full nudity, expose intimate anatomy, or shift into erotic posing or language. The same safety boundary applies to input capture, previews, sharing, and generated angles.

Target scenarios:

- Standing, front/back/side.
- Sitting normally and sitting after eating.
- Walking, reaching, bending, dancing, driving, cycling, and bowling.
- Coat on and coat removed.
- Indoor/outdoor lighting and flash photography.
- User-selected everyday variations such as bloating or swelling.

Outputs need a reality-confidence panel that identifies missing data such as an absent back view, unknown fabric stretch, missing garment dimensions, or no seated reference. It must distinguish visual preview, coverage/collision warning, probable fit behavior, and unknown physical behavior.

When confidence is low, Lumii must still move the decision forward. It should name the exact uncertainty and offer the smallest useful next action: compare the user's confirmed measurements with the retailer size chart, show the closest fit history from the closet, identify a material/stretch risk, ask one optional targeted fit question, request an optional covered reference photo, compare selected sizes, check return terms, or recommend a return-safe two-size order only when that is realistic for the user's budget and the retailer's policy. A physical try-on remains an honest outcome when necessary, but never the only advice.

### 6. Beauty, hair, nails, and accessories

A complete look may include more than clothing. Makeup, hairstyle, and hair accessories are optional but first-class styling components—not decorative afterthoughts.

Users may maintain a private beauty profile with makeup products, favorite looks, skin/sensory preferences, usual routine duration, hair texture and styling preferences, heat/hold constraints, and accessories such as clips, bows, headbands, scarves, hats, and jewelry. Nail looks are also supported: polish colors, products, shape, length, finish, art, manicure/pedicure preferences, upkeep, and practical constraints.

The outfit assistant can suggest a coherent finish: an updo that works with a neckline, jewelry that will show, makeup appropriate for an event and expected weather, or nail choices that complement a look without conflicting with the user's plans.

The Studio should eventually support user-controlled, clearly labelled visual experimentation with makeup, hairstyles, hair color, hair accessories, and nails. Each category is independent: users can catalog what they own, select what they want to wear for a look, or try new ideas visually. This is a style preview, never a promise of product performance or a beauty judgment. Users may skip any beauty category entirely.

### 7. Natural-language stylist and memory

Lumii should understand compound, human prompts:

> “I’m bloated, want to look hot but not be thinking about my stomach, we’re bowling and then getting dessert, and I’ll probably take photos.”

Return genuinely different strategies, not minor variations. The user can say: “Why this bra?”, “keep the pants but make it warmer,” “less basic,” “what fails if I sit?”, “show me with the jacket off,” and “do not learn from this exception.”

Feedback is contextual: wore/did not wear, confidence, comfort at the beginning/end, movement, temperature, support, coverage, sensory experience, occasion fit, outcome notes, optional photo, and rejected recommendations. Learning should respect recency, contradictions, and explicit correction.

### 8. Today: full-day outfit planning

Picking an outfit for today is Lumii's primary daily loop. It must work the night before, in the morning while getting ready, and later in the day when plans change or a shopping decision appears. It begins with the user's schedule, location, weather, body state, intent, clean/available items, and practical constraints.

The Today home should feel like a high-context personal assistant, not a dashboard full of setup fields. Its resting state is intentionally minimal. It has:

- A single main natural-language prompt that can accept any request.
- One unobtrusive persistent navigation/escape control; it stays visually secondary to the prompt and, once styling begins, to the representation.
- No default dashboard cards. Weather, schedule, and a planned look appear in the prompt or active plan only when they materially help; weather still calls out important day-long changes when relevant.
- Context-aware starting language based on the current time, permissioned calendar information, the user's clean closet, and prior approved patterns.
- Useful suggestions that feel specific rather than generic—for example, a quick morning school look, a Friday evening date-night prompt, or a recurring Saturday activity—only when Lumii has enough user-approved evidence.

The navigation control must remain reachable while the prompt is focused and during avatar, profile, and dressing-session editing. A user must never be trapped in a flow just to navigate somewhere else. It should not become a broad list of destinations by default: during an active styling session, the primary way to explore is to tap the worn item directly on the representation.

On a phone, tapping a worn top, bottom, shoe, foundation, accessory, or beauty layer should first open a low, non-blocking **quick strip** at the bottom of the screen. It identifies the item, shows its most decision-relevant note or warning, and offers the most likely next action (usually Swap). The representation remains largely visible; there should be no permanent labels, crowded hotspots, or full sheet on the first tap. Swap opens a short, ranked visual tray of context-credible replacements; tapping one previews it on the representation immediately, with clear Undo and Keep actions. **Find something else** opens literal or natural-language search when the short list is not enough. Tapping Details or dragging the strip upward expands a concise item inspector with the additional information that helps the current look: item imagery, role in the outfit, fit/comfort/coverage notes, known material or care constraints, dependencies such as the bra or underwear solution, weather or activity implications, why it was selected, and immediately relevant swaps. Deeper item editing and product details remain available on demand rather than filling the dressing canvas.

The interface should use context to reduce questions, not to make unverified claims. A user can always ignore, edit, or turn off learned routine suggestions.

Personalization should have a visible trust ramp. Early home prompts use a polished, traditional default shaped only by immediately available, permissioned context such as time and weather—for example, a clear invitation to plan the day. As the user adds items, style input, feedback, approved calendar context, and repeated patterns, Lumii can become progressively more specific: first about the current request, then about known preferences, and only later about routines. It must not mimic familiarity before the user has provided evidence for it.

Lumii should adapt its guidance depth to the user's available time and desired collaboration. It should begin with one credible, fully formed style idea, then act like a creative director who helps the user edit it piece by piece: preserve the good parts, change one role, and explain the tradeoff. In a rushed moment, it asks only what it truly needs, makes a decisive recommendation, and prioritizes a put-together look in about one minute. The user can change this preference at any time without losing the current outfit.

Each session also has a changeable **getting-ready scope**. Lumii should let the user quickly indicate how much she wants to get into today: perhaps a fast clothes-and-shoes answer, an outfit including layers and accessories, or a full look including foundations, hair, makeup, and nails. The exact labels and visual design remain open. Scope is not an exclusion system: every category remains available to add, remove, or explore later in the same session.

Weather is a timeline, not a single number. Lumii must evaluate the relevant hours of the day and tell the user what to do about changes: take an umbrella before later rain, bring a sweater for an evening temperature drop, choose removable layers for a warm afternoon, or avoid shoes that will fail in expected weather. It should explain the recommendation and let the user set their personal temperature tolerance.

The result is a complete, adjustable outfit plan: what to wear now, what to pack or bring, what can come off later, any foundation-garment, beauty, hair, or accessory dependencies, and a fallback if conditions or plans change.

Once the user selects an outfit, Lumii saves it and dresses a chosen default representation: a flat lay, a customizable mannequin/body double, a private personal-photo model, or another saved representation. The user can change representations without rebuilding the outfit.

From the selected look, Lumii should offer clear continuation paths:

- **Make it more me:** refine the vibe, coverage, comfort, color, formality, or styling energy.
- **Talk it through:** open the deeper creative-director conversation for inspiration, alternatives, and reasoning.
- **Make the call:** receive Lumii's decisive best recommendation with the shortest useful explanation.
- **Try a swap:** replace one component while keeping the rest of the look stable.
- **See it through the day:** inspect outer-layer-on/off, weather transitions, sitting/movement views, and what to pack.
- **Finish the look:** choose foundations, accessories, hair, makeup, and nails when the current getting-ready scope calls for them—or add them later.
- **Save it somewhere:** add to an occasion lookbook, calendar, packing list, or favorite formulas.
- **Solve a gap:** identify a missing supporting item, save it to a wishlist, or evaluate a specific product without mixing shopping into the main recommendation.

At the end of the expected wear window, Lumii should ask for an optional, low-friction reality check rather than a diary assignment. The user can simply confirm worn/not worn and choose quick signals such as comfort, confidence, temperature, movement, support/coverage, occasion fit, and whether they would repeat it. An optional note, photo, or voice note captures the nuance. The system learns only from feedback the user approves and can treat a day as an exception.

The same style intelligence should work at two time scales: immediate decisions in roughly one minute and intentional planning over several days. Lookbooks, calendars, weather timelines, outfit repeats, packing, and shopping timing let a user plan ahead without losing the simple daily answer.

### 9. Automated shopping agent

Given a product URL, share-sheet action, screenshot, receipt, or forwarded order confirmation, Lumii should extract retailer, product, selected variants, size/color availability, materials, care, price, sale state, images, description, measurements, shipping, returns/exchanges, and canonical URL.

Lumii should also support a retailer-scoped natural-language shopping request: “find me a cream cardigan from Aritzia or Madewell,” “what should I buy from this shop for my internship outfits?”, or “show me the best low-rise trousers on these sites.” The user chooses one or more retailers and states the need; Lumii searches supported public product catalogs and evaluates the resulting candidates against the user’s closet, budget, fit history, and stated goal. It should search the retailer’s permitted public listings, structured product data, or official integrations where available, respecting site terms, robots controls, rate limits, and access boundaries. It must never bypass paywalls, anti-bot protections, login, checkout, or retailer credentials.

The result should be a small, evidence-backed edit rather than an endless storefront: decisive Buy/Wait/Skip or Try verdicts, why each candidate earns the recommendation, closest owned alternatives, relevant size/return risk, and clear source/timestamp. The user can save candidates to the appropriate wishlist/cart/watch; Lumii never purchases automatically.

For a product evaluation, Lumii should build an evidence card rather than paraphrase the retailer listing. With a source and timestamp for each claim, it should analyze the product page, size chart, material/care details, available product imagery, eligible public customer reviews, customer review photos/videos where available, recurring fit/comfort/opacity/support/quality comments, reviewer context that people voluntarily provide, and return/shipping information. It should separate retailer claims, review patterns, visible evidence, user-specific fit predictions, and unknowns. It must not present a review image as proof of how the product will look on the user, invent consensus from a small review sample, or treat demographic/body details from reviewers as sensitive facts to infer.

Lumii should also retrieve and structure the applicable return and exchange policy for the user’s selected region and item. The card must make the decision-relevant terms obvious: return and exchange windows and when they start, return fee or label cost, free-return threshold, refund method, exchange availability and cost, final-sale or category exclusions, hygiene restrictions for intimate items, condition/tag/packaging rules, in-store versus mail options, and material regional or promotion-specific exceptions. It should link to and timestamp the source, flag terms it could not verify, and never assume a general retailer policy applies to a particular item.

It should retain a timestamped snapshot, identify uncertainty, detect similar closet items, generate useable outfits, predict required foundations, evaluate redundancy and care burden, and estimate closet impact.

The purchase recommendation should lead with one personalized verdict—**buy**, **wait**, **skip**, or, when appropriate, **try with a specific size/condition**—based on the user's stated goal, budget, closet, approved fit history, proportions, height, current body state, and practical constraints. A short explanation should identify the decisive reasons and uncertainty. It should offer one-tap actions to save the item to the auto-classified wishlist, add it to the appropriate in-app cart, or start/adjust monitoring; the same actions must also work through natural language. Lumii may show alternatives only when they meaningfully improve fit, value, availability, or outfit usefulness, including a better choice already owned.

The recommendation should answer the questions a person actually has before buying: what the fabric is likely to feel like and require, whether it runs small/large or varies by color, whether it is likely to be sheer/itchy/low-support, how it behaves in customer images, whether it solves a real closet gap, which size(s) are worth considering, what foundation garments it may need, and whether the return policy makes the risk acceptable. When evidence conflicts, Lumii should show the disagreement and explain its best recommendation rather than hiding it.

Wishlists and carts should calculate an itemized and total estimated cost, including known shipping/tax estimates and likely return/exchange cost, against a user-defined list, occasion, or overall budget. Monitoring includes desired size/color stock, price, sale expiration, credible retailer promotions, return deadline, exchange eligibility, and shipping. Combine changes into one useful alert rather than a stream of noise.

Cart optimization considers budget, urgency, stock risk, shipping thresholds, expected sale timing, return/exchange terms, return deadlines, outfit impact, and credible deals. It may recommend “buy now,” “wait,” or “skip,” with a plain-language explanation of why and a clear uncertainty label. After a user imports a purchase, Lumii should track the relevant return window and help compare an exchange size or a return against the user’s actual fit feedback. Checkout remains the user's decision.

### 10. Inspiration translator

From Pinterest, social posts, screenshots, films, a person, or a text prompt, identify silhouette, proportions, layers, color relationships, texture, pattern, contrast, styling gestures, and emotional effect.

Lumii must translate inspiration rather than assume the exact pictured item will reproduce the same effect for every person. It should compare the inspiration’s visible silhouette and styling choices with the user's confirmed height, proportions, fit history, body-state goals, and desired effect. It can recommend practical adaptations such as a different hem/crop length, rise, waist placement, volume, layer length, neckline, shoe scale, accessory scale, or a small heel/flat choice. It should speak in terms of the user’s intent—"to keep the long clean line you like," for example—not tell them the reference body is better or that the look "will not work" on them.

It may analyze visible image composition and approximate garment proportions from an external image, but must not claim to know the pictured person's height, weight, measurements, or body type from a photo. Any comparison is a clearly uncertain styling inference, not a ranking of bodies.

Return four useful routes:

1. A closet-only interpretation.
2. An adaptation for today’s body state and activity.
3. A version requiring one strategic purchase.
4. Search terms and monitored items for the missing component.

Inspiration must be frictionless to keep. From an external image, the user’s own photo, a saved Lumii outfit, a product, a screenshot, a keyword search, or a natural-language thought, Lumii should let the user create or add to a lookbook, retain the source/note, and attach outcome feedback. It can extract editable styling ingredients while respecting that a reference image is inspiration, not a claim about the pictured person’s body or identity.

References must also be usable as **style source material**, not merely saved. From a lookbook entry, image, saved outfit, or product, a user can select either a whole outfit or a specific visible piece and choose **Use in this look**. Lumii places the selected idea into a temporary style clipboard, then applies it to the active character outfit in the right way: a whole outfit becomes a layered starting formula mapped to credible owned equivalents; one selected piece becomes a targeted replacement for its role. It must preserve the intended silhouette/layering/color logic, identify any missing owned match honestly, and offer a closest-owned substitute, a search, or a purchase candidate as distinct options. The user can preview, Keep, or Undo the paste without losing the current outfit.

### 10a. Universal search and natural-language translation

Lumii needs one prominent search entry point spanning owned items, outfits, foundations, beauty items, lookbooks, saved inspiration, and shoppable products. It must serve both literal retrieval (exact keywords, categories, colors, brands, fabrics, sizes, availability, price, and other filters) and intent retrieval (natural-language descriptions of mood, occasion, a remembered outfit, a practical need, or a shopping goal). The system should translate an intent query into visible, editable constraints and explain matches; it must not bury exact search under an opaque chat interaction.

### 11. Lookbooks, wardrobe operations, and access

Users can make named lookbooks for an occasion, season, trip, milestone, or style exploration—examples include “Euro summer,” “college week 1,” and “internship fits.” A lookbook can collect inspiration, saved or proposed outfits, the required closet items, practical checklists, packing context, and deliberately selected purchase candidates. It should support planning without becoming an infinite public social feed.

Lumii must also support intentional access outside the primary phone: for example, a responsive companion on web, tablet, or desktop. Cross-device access must honor the privacy model, with explicit sync and device controls.

Wardrobe operations include:

- Outfit calendar with weather and optional calendar-event context.
- Packing optimizer considering luggage constraints, laundry, repeats, weather, and outfit dependencies.
- Care, repair, tailoring, resale, donation, borrowing, and return workflows.
- Physical-location tracking: closet, drawer, storage, luggage, other home.
- Rotation and rediscovery without guilt-inducing language.
- Purchase/return history, cost per wear, and cost per comfortable wear.

### 11a. Trip and packing planner

Packing should be a conversational planning mode whose goal is to prevent overpacking without leaving the user unprepared. A user can describe a trip naturally or provide an itinerary—dates, places, transport, activities, dress expectations, desired vibes, luggage limits, planned laundry, and non-negotiable items. With permission, Lumii should add practical destination context such as the forecast across the trip, likely temperature shifts, rain, and relevant timing.

Lumii should default to a compact, editable **day-by-day plan with a small safety buffer**: a rewear/laundry plan, a small set of flexible bases and layers, activity-specific shoes and foundations, accessories/beauty/technology/toiletry reminders when requested, and a clear packing checklist. It should show which items cover several itinerary moments, flag redundant or one-purpose items, account for luggage space/weight when available, and preserve the user-chosen backup buffer rather than pretending uncertainty does not exist. It should use the existing closet first and identify a genuine gap only when no credible substitute exists.

The user can ask Lumii to make the plan more minimal, more expressive, warmer, more photo-ready, more formal, or safer for a specific activity. It should explain why an item earns a place in the bag and make late changes easy; a trip lookbook can retain the outfits, inspiration, packing list, purchases, and actual-wear feedback for future trips.

## Additional signature ideas

- **Outfit failure pre-mortem:** test the likely points of irritation before committing: sitting, bathroom access, temperature changes, straps, static, sheerness, pockets, rain, eating, and shoe duration.
- **Two-outfit transitions:** solve changes across a day, such as class to dinner or outdoor commute to overheated venue.
- **Outfit rescue:** start with “I have to wear this dress” and solve supports, layers, tailoring tricks, accessories, and fallback options.
- **Dressing-energy mode:** zero-decision, five-minute, willing-to-steam, willing-to-use-tape, or full styling project.
- **Confidence/experimentation dial:** choose known-safe formulas or deliberate novelty.
- **Counterfactual learning:** teach through “what single change most improves this?”—shoe, jacket, bra, jewelry metal, tuck, or hem.
- **Private recurring body-state patterns:** available only through explicit opt-in; never diagnose, moralize, or leak private state through notifications.
- **Tailoring simulator:** preview plausible alterations and compare alteration cost with replacement value.
- **Private social help:** time-limited decision cards can hide sensitive information and the rest of the closet.

## Product structure

Lumii should open as a single high-context **Assistant Home**, not a five-tab utility. Its resting state is one main prompt plus a tiny persistent navigation/escape control; it surfaces a planned look, weather timeline, or calendar context only when useful to the current request. Calendar and Lookbooks remain reachable, but should not compete with the prompt as visible Home content.

The Assistant Home should be a calm prompt-and-plan surface rather than an avatar dashboard. Once a user begins a styling session, Lumii can transition into an interactive **dressing session**: the chosen representation becomes the working canvas, garments and finishing pieces visibly layer on, and the user can tap any worn item to inspect its live outfit context, compare, swap, ask why, or accept a decisive recommendation. This should feel like working with a thoughtful personal stylist—tactile and satisfying, but never scored, timed, streak-based, or game-like for its own sake.

The deeper product areas remain distinct destinations, but should be reached contextually from the Assistant Home, global search, an item/outfit, or a compact library/overflow path rather than competing for attention in a persistent five-tab bar:

1. **Today:** the Assistant Home and active daily plan: body state, schedule, hour-by-hour weather, outfit request, what to wear, what to bring, and active recommendations.
2. **Closet:** items, outfits, foundations, accessories, beauty/hair/nail items, locations, care, availability.
3. **Studio:** build, layer, try on, pose, compare, inspect reality warnings.
4. **Shop:** monitored wishlist, cart, imports, evaluations, stock, price changes.
5. **Memory:** preferences, history, discoveries, corrections, privacy controls, and cross-device access.

Search is a cross-cutting primary action, not a hidden subfeature of any one tab.

## Interface appearance

From the first release, Lumii should provide an easy Settings control for **light**, **dark**, or **system** appearance plus a user-selected accent color that is applied consistently and accessibly across devices. This is independent from a user's style profile and should never be inferred from their closet, body, or stated aesthetic. Full curated themes, richer layout personalization, and seasonal visual treatments can come later; they must preserve legibility, contrast, and calm when the user is rushed.

AI belongs inside these tasks, not as an unavoidable chatbot around the whole product.

## Device experience

Lumii is phone-first: the phone is the fastest place to capture items, decide what to wear, and receive day-of weather preparation. The iPhone and Android experience should be touch-first and equally coherent.

iPad and Mac are first-class companion experiences, not stretched phone screens. They should make the visual work easier: larger outfit canvases, lookbooks, calendar planning, side-by-side comparisons, shopping/cost review, and detailed Studio inspection. All devices share the same private closet, representations, preferences, and plan state through explicit user-controlled sync.

## Permission and data control

At setup, Lumii should explain each optional context source in normal language and permit a user to enable all of them if desired: body/appearance capture, calendar, location/weather, routine learning, shopping imports, and cross-device sync. A single settings area should make the current state, purpose, export, and deletion path of each category obvious. Turning a source off should stop future use; users retain control over whether existing data is kept or removed.

## Horizons

The horizons sequence dependencies; it does not delete the broader vision.

1. **Personal style memory and Today:** minimum closet capture, NLP notes, batch accessory capture, dynamic preferences, complete outfit objects, availability, export, contextual feedback, and a useful full-day outfit recommendation.
2. **Reality-aware stylist and lookbooks:** compound requests, foundation/beauty/hair reasoning, hour-by-hour weather/calendar/activity logic, failure pre-mortems, inspiration translation, occasion lookbooks, and closet-impact analysis.
3. **Automated shopping:** URL/screenshot/receipt parsing, retailer monitoring, alerts, cart optimization, returns, purchase ingestion.
4. **Visual studio:** private body setup, garment-only canvas, layered standing try-on, makeup/hair/nail/accessory preview, confidence labels, comparison, body-state adjustments.
5. **Dynamic try-on:** seated/movement scenarios, outer-layer transitions, motion previews, alteration simulation, stronger garment-physics estimates.
