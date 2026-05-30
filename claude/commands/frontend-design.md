---
description: Design or review a frontend/UI — routes to website-designer, with distinctive-aesthetics guidance for greenfield work.
---

Work on the frontend/UI task: **$ARGUMENTS**

Pick the mode that fits:

- **Review / improve existing UI** (UX, visual hierarchy, branding, copy clarity, conversion, your-org pages): dispatch the **`website-designer`** agent.
- **Greenfield / new component or page**: build production-grade, working code with a deliberate aesthetic point of view.
  - Commit to one clear direction — refined-minimal *or* bold (intentionality over intensity).
  - Distinctive typography (avoid generic defaults like Inter/Roboto/Arial), cohesive color via CSS variables, purposeful high-impact motion, considered spatial composition.
  - **Avoid generic "AI-slop" aesthetics** (purple-gradient-on-white, cookie-cutter layouts).
  - For your-org / B2B infra, bias toward **refined, trustworthy, conversion-focused** — restraint over maximalism.

Match implementation complexity to the aesthetic vision; keep it responsive and accessible.

For both modes, review against the **Frontend Quality Standard**:
1. **Fetch the live canonical rules first** — WebFetch
   `https://raw.githubusercontent.com/vercel-labs/web-interface-guidelines/main/command.md`
   (always fresh; terse `file:line` output format).
2. **If the fetch fails (offline), fall back** to the vendored snapshot
   `~/.claude/docs/frontend-quality-standard.md`.
3. Either way apply that doc's **Minimum Gate** as the merge bar, plus its your-org context.

Use the Playwright MCP for live keyboard/focus/a11y checks.
