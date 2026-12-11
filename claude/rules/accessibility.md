---
paths:
  - "**/*.{html,css,scss,jsx,tsx,vue,svelte,astro}"
---

# Accessibility of interfaces

Target: WCAG 2.2 level AA. For a French public-facing site, name the matching RGAA 4 criterion.

When you create or change an interface:

- Use the native element (`<button>`, `<a>`, `<dialog>`, `<label>`) before any `role` or ARIA.
- Everything that works with a mouse works with the keyboard, with a visible focus.
- Every control and every meaningful image has an accessible name, in the language of the page.
- No information is carried by color alone. Animations respect `prefers-reduced-motion`.

Before you say it is accessible:

- Compute contrast ratios from the actual color values, in each theme. Never estimate them by eye.
- Say what you tested and what you only read in the code. An automated check that passes does not
  prove the page is usable with a keyboard or a screen reader.

For a full review of existing screens, suggest `/audit`, which has an accessibility axis.
