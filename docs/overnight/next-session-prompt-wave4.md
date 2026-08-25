# Copy-paste prompt: Wave 4

Continue Lumii from the published branch `mariam/wave3-closet-polish` at commit `8f2cb12`. Read `docs/overnight/handoff-2026-08-25-wave-4-closet-memory.md` completely first, plus the required product docs named there. Check `git status`, current branch, remotes, and latest remote commit before editing; preserve any new user changes.

Create a new branch named `mariam/wave4-wardrobe-memory` from the verified published Wave 3 branch. Do not merge into `main`.

Goal: complete the next wave in this order:

1. Repair or evidence-based re-baseline the five capture-quality fixture failures and run the full test gate.
2. Add local-only, explicit wardrobe-memory fields/records for favourites, wear count, last worn date, and confirmed season tags, with safe persistence/migration.
3. Add saved-look history and explicit wore/not-worn feedback with comfort, confidence, temperature, movement, support, coverage, optional note, and learning permission. Never learn silently.
4. Add honest closet sort/filter controls: favourites, most worn, least/recently worn, category/subcategory when captured, colour, season, and availability. Unknown data must remain visible rather than being guessed or hidden.
5. Verify light/dark/system changes immediately, lowercase rounded UI consistency, Dynamic Type, VoiceOver labels, touch targets, and filter empty/reset states.

Use TDD: create and run a focused RED test before each production behavior change, then make it GREEN. Run focused unit/UI tests throughout and a full gate before handoff. Commit each meaningful validated milestone and push it to the personal `origin`; report branch name, commit IDs, tests, any remaining failures, exact manual test steps, and what is deliberately parked.

Do not add weather, calendar, location, accounts, cloud/sync, retailer connections, personal body/face/pose data, intimate-fit data, or virtual try-on in this wave.
