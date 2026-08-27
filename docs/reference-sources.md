# Reference sources

Curated external reading, loaded on demand rather than kept in context. Referenced
from `CLAUDE.md`. Verified August 2026.

---

## UX principles

The laws are empirical psychology, not taste. Cite them when a decision rests on one.

- [Laws of UX](https://lawsofux.com/) — Jon Yablonski's canonical reference. Each law
  has its origin, the research behind it, and the design consequence.
- [UX Design Institute — all 21 laws explained](https://www.uxdesigninstitute.com/blog/laws-of-ux/)
- [Toptal — Laws of UX infographic](https://www.toptal.com/designers/ux/laws-of-ux-infographic)
- [Parallel — UX laws and design principles reference (2026)](https://www.parallelhq.com/blog/ux-laws-design-principles)
- [Nielsen Norman Group](https://www.nngroup.com/articles/) — the research arm of the
  field. Slower, more rigorous, and worth more than any listicle.
- [Apple Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/)
  — Jakob's Law in practice for iOS. Deviate only with a reason.

Most load-bearing for Lumii: **Fitts** (thumb reach on a phone), **Hick** (swap tray
size), **Miller** (a rushed morning has less working memory), **Jakob** (iOS
convention), **peak–end** (the outfit reveal and the save confirmation).

---

## Design inspiration — go wide, avoid the house style

If Dribbble and Awwwards are the only sources, the output looks like everyone else's.

**Real shipped products (best for UX research):**
- [Mobbin](https://mobbin.com/) — 50,000+ searchable real mobile app screens. The single
  most useful reference for how a pattern actually ships.
- [Refero](https://refero.design/) — real product UI, searchable by flow.
- [Page Flows](https://pageflows.com/) — recorded user flows end to end.

**Craft and typography:**
- [Godly](https://godly.website/) — restrained, editorial, typographically considered.
  Favours craft over novelty.
- [Typewolf](https://www.typewolf.com/) — type pairings in the wild.
- [Fonts In Use](https://fontsinuse.com/) — typography by industry and era.
- [SiteInspire](https://www.siteinspire.com/) — quieter and better curated than the
  award galleries.

**Deliberately outside the app-design bubble** — this is where Lumii's visual identity
should come from, given the warm-editorial direction:
- Fashion editorial layout, lookbooks, and magazine grids
- Pattern-drafting and sewing-pattern packaging
- Print, packaging, and book design
- [Are.na](https://www.are.na/) — for following a visual thread rather than a feed
- [Awwwards](https://www.awwwards.com/) — use for technique, not for identity

**Ultimate lists** when you need breadth:
- [toools.design — 100 best inspiration sites](https://www.toools.design/blog-posts/ultimate-list-100-best-inspiration-sites-to-inspire-designers)
- [Dribbble alternatives, curated](https://gist.github.com/spdrman/70910187aca74fcc564d0aef14c6b26f)

---

## On-device AI, CV, and NLP

**Apple, first-party — the stack Lumii actually uses:**
- [Foundation Models framework](https://developer.apple.com/documentation/foundationmodels)
  — the on-device LLM. `@Generable`, `@Guide`, guided generation, tool calling.
- [What's new in Foundation Models — WWDC26](https://developer.apple.com/videos/play/wwdc2026/241/)
  — **important:** WWDC 2026 opened the framework to additional backends, including
  `MLXLanguageModel` running open-source MLX models from Hugging Face, plus Private
  Cloud Compute and custom weights. This means a better model can be swapped in behind
  the same `StyleIntelligence` protocol without a rewrite. Read before revisiting the
  AI stack decision.
- [Vision framework](https://developer.apple.com/documentation/vision) — two dozen
  on-device operations. Lumii uses foreground instance masking only; face, body, and
  pose requests are forbidden here.
- [Vision framework: on-device CV most devs skip](https://blakecrosley.com/blog/vision-framework-built-in)
- [Core ML](https://developer.apple.com/documentation/coreml) and
  [Create ML](https://developer.apple.com/documentation/createml) — for a trained
  garment classifier later, if user-confirmed data ever justifies one.
- [A developer's guide to Foundation Models in iOS 26](https://hackernoon.com/a-developers-guide-to-apples-foundation-models-framework-in-ios-26)

**Model ecosystems:**
- [Hugging Face — Apple org](https://huggingface.co/apple) — FastVLM, Depth Anything V2,
  FastViT, DETR, all in Core ML format.
- [Hugging Face Core ML models](https://huggingface.co/models?library=coreml)
- [MLX](https://github.com/ml-explore/mlx) and
  [mlx-swift](https://github.com/ml-explore/mlx-swift) — Apple silicon array framework.
- [OpenRouter](https://openrouter.ai/) — model routing and price/latency comparison.
  **Reference only.** Any cloud provider crosses Lumii's privacy boundary and needs
  Mariam's explicit approval first.

**Colour science** (load-bearing for garment colour naming):
- CIELAB and ΔE2000 — perceptual colour difference. ΔE < 2 is imperceptible to most
  people; > 10 is a different colour. RGB distance is not perceptual distance.
- [Bruce Lindbloom](http://www.brucelindbloom.com/) — the reference for colour maths.

---

## Frontend / SwiftUI craft

- [Swift with Majid](https://swiftwithmajid.com/), [Hacking with Swift](https://www.hackingwithswift.com/),
  [Point-Free](https://www.pointfree.co/) — architecture and idiom.
- [SwiftUI Lab](https://swiftui-lab.com/) — the hard edges of the framework.
- [Apple HIG — Layout](https://developer.apple.com/design/human-interface-guidelines/layout)
  and [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)
- [WCAG 2.2](https://www.w3.org/WAI/WCAG22/quickref/) — contrast and accessibility
  conformance. Lumii targets AA in both themes.

---

## Backend — for when accounts are approved

Nothing here is built. Read before the sync benchmark, not before.

- [Supabase](https://supabase.com/docs) — the approved direction. Auth, Postgres, RLS,
  Storage, Edge Functions. Row-level security must be deny-by-default and policy-tested.
- [PostgreSQL RLS](https://www.postgresql.org/docs/current/ddl-rowsecurity.html)
- [CRDTs](https://crdt.tech/) and local-first sync — relevant to the offline,
  append-only mutation log the architecture calls for.
- [OWASP ASVS](https://owasp.org/www-project-application-security-verification-standard/)
  and [Mobile Top 10](https://owasp.org/www-project-mobile-top-10/)
- [Apple Keychain](https://developer.apple.com/documentation/security/keychain_services)
  — device-held keys for the encrypted sensitive vault.

---

## 3D, rendering, and virtual try-on

Parked until the privacy gate is cleared, but this is the reading when it is.

- [RealityKit](https://developer.apple.com/documentation/realitykit) and
  [SceneKit](https://developer.apple.com/documentation/scenekit) — first-party 3D.
- [Model I/O](https://developer.apple.com/documentation/modelio) and
  [USD / USDZ](https://openusd.org/) — Apple's asset pipeline.
- [Object Capture](https://developer.apple.com/documentation/realitykit/realitykit-object-capture)
  — photogrammetry from photos, on-device.
- [Metal](https://developer.apple.com/metal/) — when RealityKit is not enough.
- Cloth simulation and garment drape: [NVIDIA Warp](https://github.com/NVIDIA/warp),
  and the academic line from *Position-Based Dynamics* onward.
- Digital garment tooling for reference on how the industry models drape:
  [CLO3D](https://www.clo3d.com/), [Marvelous Designer](https://www.marvelousdesigner.com/),
  [Blender cloth](https://docs.blender.org/manual/en/latest/physics/cloth/index.html).
- [Polycam](https://poly.cam/) / [Luma AI](https://lumalabs.ai/) — scanning references.

**The rule that outranks all of it:** generated imagery is a visual preview with stated
uncertainty. It is never fit proof, never a body judgement, and never crosses the
covered-representation boundary in `docs/product-decisions.md`.

---

## Claude Code itself

- [Claude Code docs](https://docs.claude.com/en/docs/claude-code) and
  [best practices](https://www.anthropic.com/engineering/claude-code-best-practices)
- [Claude Docs — agents and skills](https://docs.claude.com/en/docs/agents-and-tools)
- [CLAUDE.md best practices, 2026](https://dev.to/nishilbhave/claudemd-best-practices-the-complete-2026-guide-435j)
  — the useful mental model: CLAUDE.md is RAM, skills and subagents are disk. Keep the
  always-loaded file small; push situational knowledge into files that load lazily.
- [Claude Code memory guide](https://www.productbuilder.net/learn/claude-code-memory)

Decision rule for where a thing belongs: **must be enforced** → hooks or permissions.
**Contextual knowledge** → a skill or a doc. **A delegation boundary** → a subagent.
**Always-on project guidance** → keep it short, in `CLAUDE.md`.
