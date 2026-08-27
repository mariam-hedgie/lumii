# Parked: personal-photo try-on and body model

**Decision needed from Mariam.** This is the most sensitive item on the list
and the one where building first would be hardest to undo.

## Why it is parked

The Slice 1 privacy boundary forbids, in code, fixtures, tests and screenshots:
personal body/face/pose imagery, measurements, weight, and intimate-fit data.
The charter also forbids any face, body, pose or person detection — **not even
incidentally**. The Vision layer honours this today: it segments garments and
refuses to run person detection at all.

A body model or personal-photo try-on crosses that line by definition. It is
not blocked by a missing entitlement or a missing dependency; it is blocked
because the product has not yet decided how it would hold that data.

## What would have to exist first

1. **An encrypted local vault** with file protection at
   `.completeUnlessOpen` or stronger, and a defined behaviour when the device
   is locked.
2. **A consent centre** — not a checkbox. What is stored, where, for how long,
   how to see it, how to delete it, and what breaks when it is deleted.
3. **A deletion guarantee** that is real, including derived artefacts. A body
   measurement that survives in a cached recommendation is not deleted.
4. **A stated honesty boundary**: `CLAUDE.md` already requires that generated
   imagery is a preview and never a fit guarantee. Try-on makes that promise
   load-bearing rather than decorative.

## The narrower thing that is not parked

"Show me this on something" does **not** require a body model. A neutral
mannequin or flat-lay representation — clearly a styling representation, never
a claim of exact fit, per `docs/ui-direction.md` — gets most of the value with
none of the exposure. That is buildable now and is the recommended next step if
the goal is "I want to see it".

**Recommendation:** build the neutral representation. Leave the body model
parked until items 1–4 exist and are worth building for their own sake.
