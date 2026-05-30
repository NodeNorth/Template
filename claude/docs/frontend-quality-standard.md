# Frontend Quality Standard

> **Status:** Active · **Owner:** orchestrator + `website-designer` · **Adopted:** 2026-05-25 (ADR-0005)
> **Source:** Canonical, maintained rules live at
> `https://raw.githubusercontent.com/vercel-labs/web-interface-guidelines/main/command.md`.
> **Reviews should fetch that live** (always fresh); **this doc is the offline fallback** plus the
> Minimum Gate and your-org context. Content vendored — **not** installed (ADR-0001 Rule 2: no
> third-party installer writes into `~/.claude`).

This is the **single canonical frontend-review checklist** for all web/UI work in this
workspace. It is referenced (not copied) by the `website-designer` agent, the
`/frontend-design` command, and your-org's website `AGENTS.md`.

## How to use it

- **Reviewing** existing UI → run the relevant sections as a pass/fail gate; report
  failures with severity (Critical / High / Medium / Low) and the exact fix.
- **Building** new UI → treat the **Minimum Gate** below as acceptance criteria before merge.
- It is a *checklist applied on demand*, not an auto-firing rule — invoke it via
  `/frontend-design` or the `website-designer` agent, or pair it with the Playwright MCP
  for live inspection (keyboard nav, focus, screenshots, accessibility tree).

## Minimum Gate (must pass before merge)

- [ ] Every flow is fully keyboard-operable; every focusable element has a **visible focus ring** (`:focus-visible`).
- [ ] Forms: labelled controls, errors shown next to fields, first error focused on submit, `autocomplete`/`inputmode`/`type` correct, recovery guidance in copy.
- [ ] Meaningful state is in the **URL** — filters, tabs, pagination, expanded panels survive refresh / Back / share.
- [ ] **No `transition: all`**; motion honours `prefers-reduced-motion`.
- [ ] Loading, empty, sparse, dense, error, and success states are all designed (no dead ends).
- [ ] Images/media reserve space — **no layout shift (CLS)**.
- [ ] Responsive at mobile / laptop / ultra-wide; mobile hit targets ≥ 44px, inputs ≥ 16px.
- [ ] Error copy is specific and explains the recovery path.

---

## Full Checklist

### 1. Keyboard & Interaction
- All workflows keyboard-operable per WAI-ARIA Authoring Patterns; all interactive elements reachable.
- Hit target ≥ 24px desktop / ≥ 44px mobile; expand small visual targets to meet it.
- Inputs keep focus + value after hydration; never disable paste; never disable browser zoom.
- Links are `<a>`/`<Link>`; buttons are `<button>` — never a `<div>` for navigation.
- `touch-action: manipulation` to kill double-tap zoom; no dead zones (if it looks interactive, it is).

### 2. Focus
- Prefer `:focus-visible` over `:focus`; `:focus-within` for grouped controls.
- Focus traps + focus management per WAI-ARIA Patterns; on submit, focus the first error.
- Autofocus only on desktop with a single primary input (rarely on mobile).

### 3. Forms
- Every control has an associated `<label>`; clicking the label focuses the control.
- Don't pre-disable submit — allow submit to surface validation; disable only *during* the in-flight request (spinner + idempotency key).
- Show errors next to fields; allow any input then validate; trim trailing whitespace.
- `autocomplete` + meaningful `name`; correct `type`/`inputmode`; disable spellcheck for emails/codes/usernames.
- Placeholders show example patterns and end with `…`; warn before navigating away from unsaved changes.
- Password-manager + 2FA compatible; allow pasting one-time codes.

### 4. Loading & Async
- Loading buttons keep their label + show an indicator; processing labels end with `…`.
- Spinners/skeletons: ~150–300ms show-delay, ~300–500ms minimum visible time; skeletons mirror final layout.
- Announce toasts + inline validation via polite `aria-live`.

### 5. Animation & Motion
- Provide a reduced-motion variant; honour `prefers-reduced-motion`.
- **Never `transition: all`** — list intended properties; animate GPU-friendly `transform`/`opacity`, avoid reflow.
- CSS > Web Animations API > JS libs; animations cancelable by user input; no autoplay; correct `transform-origin`.
- SVG transforms on `<g>` with `transform-box: fill-box; transform-origin: center;`.

### 6. Layout & Spacing
- Every element aligns intentionally (grid / baseline / edge / optical centre); ±1px optical nudges allowed.
- Responsive on mobile / laptop / ultra-wide (test ultra-wide at 50% zoom); honour safe-area insets/notches.
- Prefer flex/grid/intrinsic layout over JS measurement; avoid layout thrash; suppress unwanted scrollbars.

### 7. Content & Copy
- Every screen offers a next step or recovery path; design empty/sparse/dense/error states.
- `<title>` reflects context; `scroll-margin-top` for anchored headers.
- Don't rely on colour alone — pair status with text/icon labels; icon-only buttons need `aria-label`.
- Tabular figures (`font-variant-numeric: tabular-nums`) for number comparison; locale-aware dates/numbers/currency.
- Active voice, concise, action-oriented, specific button labels ("Save API Key", not "Continue"); error copy guides the exit.
- `…` not `...`; non-breaking space for units ("10 MB"); `translate="no"` on brand/code/identifiers.

### 8. Accessibility & ARIA
- Native semantics first (`button`, `a`, `label`, `table`) before `aria-*`.
- Hierarchical `<h1>`–`<h6>`; "Skip to content" link; verify the accessibility tree.
- Accurate `aria-label`; `aria-hidden` on decoration; polite `aria-live` for async updates.

### 9. URL & State
- Persist state in the URL — deep-link filters, tabs, pagination, expanded panels.
- Back/Forward restores prior scroll position.

### 10. Optimistic & Destructive Actions
- Update UI optimistically when success is likely; on failure, show error + roll back or Undo.
- Destructive actions require confirmation or an Undo window; disable selection + apply `inert` during drag.

### 11. Performance
- Test iOS Low Power Mode, Safari, CPU + network throttling; track/minimise re-renders.
- `POST/PATCH/DELETE` < 500ms; prefer uncontrolled inputs; virtualize large lists or `content-visibility: auto`.
- Reserve image dimensions (no CLS); preload above-the-fold only, lazy-load the rest; `preconnect` CDNs.
- Preload + subset critical fonts (unicode-range); move long tasks to Web Workers.

### 12. Touch & Mobile
- Inputs ≥ 16px (prevents iOS auto-zoom); hit targets ≥ 44px; rarely autofocus.
- Safe-area variables for notches; `webkit-tap-highlight-color` per design.

### 13. Visual Polish
- Layered shadows (≥ 2 layers); child `border-radius` ≤ parent (concentric); tint borders/shadows toward background hue.
- Colour-blind-friendly chart palettes; prefer APCA over WCAG 2 for perceptual contrast; raise contrast on `:hover`/`:active`/`:focus`.
- `<meta name="theme-color">` + `color-scheme: dark` in dark themes; avoid gradient banding (CSS masks).

---

## your-org context

- **Stack:** Astro 6 + Tailwind 4 on Cloudflare Workers (`@astrojs/cloudflare` + `wrangler`).
  These guidelines are framework-agnostic — apply them regardless of Vercel-vs-Cloudflare hosting.
- **Live inspection:** use the **Playwright MCP** (already available) for keyboard/focus/screenshot/a11y-tree checks — no separate browser CLI needed.
- **Known open gaps** (from `your-org-website/docs/REVIEW.md`): keyboard/focus was reactively fixed once (WEB-008) but never systematically gated; `prefers-reduced-motion`, URL-state, and form UX are not yet covered. This standard closes that gap.
- The website's own checks (`npm run test:mvp`, Lighthouse > 90, 7-breakpoint responsive pass) remain complementary — they cover copy/routes/structure/perf, not the interaction-quality items above.
