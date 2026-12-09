# TODO — findings from full theme review (2026-07-01)

Work plan for a fresh Claude session. Read `CLAUDE.md` first — it documents the
architecture and conventions this plan refers to. Line numbers below were correct at
commit `459d320`; treat them as hints, locate by content if they have shifted.

**Workflow for every task:**
- Verify with `cd exampleSite && hugo --printPathWarnings` (must stay warning-free)
  and, where noted, by inspecting `exampleSite/public/` output. The build wrote cleanly
  at the time of review, so any new warning is a regression.
- All new UI strings go through i18n keys in **all three** files (`i18n/nl.toml`,
  `i18n/en.toml`, `i18n/fr.toml`) — never inline.
- When a fix changes documented behaviour, update the matching CLAUDE.md paragraph in
  the same commit (task 33 is the catch-all sweep at the end).
- Where a task says "add demo content", add a minimal regression example to
  `exampleSite/` per the CLAUDE.md convention.
- Work phase by phase; commit per task or per small group of related tasks.

> **Status (2026-12-06): all 33 tasks are done**, plus five follow-ups from a second
> review: Iconoir icon subset (`head/icons.html`), a PR CI workflow
> (`.github/workflows/ci.yml` + `.github/scripts/check-icons.sh`), a data-driven
> `home.html` (`params.home.sections`), homepage limits for posts/projects, and
> page-type-specific JSON-LD. Still open: step 4 of the final verification (an HTML
> validator run) was not done.
>
> **Third review (2026-12-09), all done:** localized trophy dates, translated + noindex
> 404, dark-mode-safe route stats and section accents, eager LCP cover image, explicit
> cover selection (`cover` front matter, `cover.*`/`featured.*`), route map centred on a
> fixed window, `prefers-reduced-motion`, `aria-hidden` on the remaining icons,
> Escape-to-close for the lightbox, `ogLocale`, site-wide RSS autodiscovery, a named TOC
> landmark, descriptive lightbox/video labels. Still open: the HTML validator run, and a
> visual dark-mode pass in a real browser (the dark-mode fixes were derived from the CSS).

---

## Phase 1 — Bugs (all verified against the built exampleSite)

- [x] **1. `og:image`/`twitter:image` break on subpath deployments.**
  `layouts/_partials/seo.html:53,56` pass `params.image` (e.g. `/share.png`) through
  `absURL`, which drops the baseURL subpath: the GitHub Pages demo emits
  `https://tijder.github.io/share.png` (404) instead of `…/drogebulma/share.png`.
  Same bug class commit `459d320` fixed for avatars — apply the same
  `strings.TrimPrefix "/"`-before-`absURL` treatment in both branches (page image and
  `site.Params.image` fallback). Verify: grep `og:image` in
  `exampleSite/public/index.html` with a `baseURL` that has a subpath.

- [x] **2. Duplicate lightbox ids on list pages.**
  `layouts/_markup/render-image.html:17` uses `lb-<Ordinal>`, unique only per page.
  Shorts lists render each short's full `.Content`, so two shorts with body images
  yield two `id="lb-0"` on one page (verified on `/shorts/page/2/`) — invalid HTML and
  the `:target` lightbox opens the wrong image. Fix: page-scoped id, e.g.
  `printf "lb-%s-%d" (anchorize .Page.RelPermalink) .Ordinal`. Verify: no duplicate
  `id="lb-` values in any built page (`grep -oh 'id="lb-[^"]*"' -r exampleSite/public | sort | uniq -d`
  per file is the idea — ids may repeat across *different* pages, just not within one).

- [x] **3. GPX without `<trk>` crashes the whole build.**
  `layouts/_partials/route/map.html:48-58` nil-derefs (`interface {}.trkseg`) on a
  waypoint- or `<rte>`-only GPX, instead of the documented warn-and-skip behaviour.
  Fix: guard with `{{ with $gpx.trk }}`, skip nil `trkseg`/`trkpt`, `warnf` when no
  trackpoints are found (mirroring `_shortcodes/route.html`'s existing warnf style).

- [x] **4. SVG resource tagged with `params.game` crashes the build.**
  `layouts/_partials/trophy/gallery.html:58` calls `$r.Fill` on every
  `.Resources.ByType "image"` result; SVGs are included and `Fill` fails the build.
  Fix: skip non-raster images (`ne .MediaType.SubType "svg"`) or wrap in `try`.

- [x] **5. Double-escaped entities in card teasers.**
  `layouts/_partials/card-summary.html:13` lacks `htmlUnescape` after `plainify`:
  "Fish & chips" renders as "Fish &amp;amp; chips" (displayed "Fish &amp; chips").
  Fix: `.Summary | plainify | htmlUnescape | strings.TrimSpace | truncate 240`,
  mirroring `seo.html:18` which already does this correctly.

- [x] **6. Game references are case-sensitive, contradicting CLAUDE.md.**
  `layouts/_partials/trophy/backlinks.html:17`, `trophy/related-shorts.html:15` and
  `trophy/gallery.html:27` match `games`/`game` front matter *literally* against
  `matchKey` (`intersect`/`eq`), while `related-games.html` and the `game`/`trophy`
  shortcodes match via `anchorize`. Result: `games: ["Shadow Realm"]` shows the
  related-games badge on the article but the article never appears under "Genoemd in",
  and case-mismatched gallery media are silently dropped. Fix: anchorize both sides
  everywhere. **Note:** task 19 rebuilds these same scans into one cached index — if
  you do task 19 in the same run, fold this fix in there instead of patching twice.
  Add demo content: give one exampleSite page a mixed-case `games` entry.

- [x] **7. `<footer>` nested in `<footer>` (invalid HTML on every page).**
  `layouts/baseof.html:38-40` wraps `{{ partial "footer.html" . }}` in a `<footer>`
  element while `footer.html:1` itself emits `<footer class="footer">`. Fix: drop the
  wrapper in `baseof.html` (the partial already provides the landmark).

- [x] **8. `<progress max="0">` for a game/source with zero trophies.**
  `layouts/_partials/trophy/progress.html:16` and the inline `<progress>` at
  `layouts/trophies/page.html:66` emit `max="0"` when `total` is 0 — invalid HTML,
  renders an indeterminate bar. Fix: guard with `gt $total 0` (or clamp max to 1).

- [x] **9. Date-less pages render "1 januari 0001".**
  `layouts/page.html:5-6`, `_partials/card-meta.html:12` and `seo.html:97` (JSON-LD
  `datePublished`) print the zero date when a page has none. Fix: guard with
  `{{ if not .Date.IsZero }}` — **not** `with .Date` (a `time.Time` struct is always
  truthy).

## Phase 2 — Accessibility

- [x] **10. Navbar burger is not keyboard-operable.**
  `layouts/_partials/header.html:11`: an `<a role="button">` without `href`/`tabindex`
  is unfocusable, so the mobile menu can't be opened by keyboard; `aria-label="menu"`
  is hardcoded English and `aria-controls` is missing. Fix: make it a real
  `<button class="navbar-burger" type="button" aria-controls="…" aria-expanded="false"
  aria-label="{{ i18n "menuToggle" }}">` (new i18n key `menuToggle` in nl/en/fr; check
  Bulma's `.navbar-burger` styling still applies to `button` — add a small reset in
  `main.css` if needed). `assets/js/main.js` already toggles `aria-expanded`.

- [x] **11. Language switcher is hover-only.**
  `layouts/_partials/header.html:26-43` (same pattern in `menu.html:41-44`): the
  dropdown trigger is an `<a class="navbar-link">` without `href`/`tabindex` and the
  dropdown relies on `is-hoverable`, so keyboard users can never reach the language
  options on desktop. Fix: focusable trigger + `aria-haspopup`, and show the dropdown
  on `:focus-within` in `main.css` (or reuse the burger JS toggle).

- [x] **12. Pagination uses `disabled` on `<a>`.**
  `layouts/_partials/pagination.html:15,20`: `disabled` is invalid on anchors and the
  placeholder is still announced as a link. Fix: render the disabled end states as
  `<span class="pagination-previous is-disabled" aria-disabled="true">` (the vendored
  Bulma styles `.is-disabled` too — verified).

- [x] **13. Alt-text issues on game art.**
  (a) `trophy/backlinks.html:42` gives the referencing article's thumbnail
  `alt="{{ $.Title }}"` — that's the *game* title, not the article's; use the article
  title or `alt=""` (the adjacent stretched-link already names it).
  (b) `layouts/trophies/page.html:12`, `trophy/game-card.html:19`,
  `trophy/game-embed.html:23`, `trophy/home-bar.html:62`: header art alt duplicates
  the game title that is visible text in the same card/link — screen readers announce
  every name twice; pass `alt=""` for these decorative uses (keep real alt on trophy
  icons).

- [x] **14. Trophy locked/earned state is visual-only.**
  `layouts/_partials/trophy/trophy-card.html:16-23`: locked vs earned is conveyed only
  by grayscale CSS and an icon font. The i18n keys `locked` (and `earned`) already
  exist in nl/en/fr but are unused. Fix: add a visually-hidden
  `{{ i18n "locked" }}`/`{{ i18n "earned" }}` span inside `.trophy-mark` and
  `aria-hidden="true"` on the icon `<i>`s. (This resolves the "unused key" part of
  task 32 for `locked`.)

- [x] **15. Card headings flatten the homepage outline.**
  `card.html:12`/`row-card.html:9` use `<h2>`, the same level as the section headings
  from `section-header.html:22`. Fix: accept an optional heading-level param in the
  card partials (h3 on home, h2 elsewhere), keeping the `title is-5` class.

## Phase 3 — SEO & performance

- [x] **16. Paginated pages canonicalize to page 1.**
  `layouts/_partials/seo.html:27`: `/shorts/page/2/` gets canonical + `og:url`
  `/shorts/` (Google advises against this), and `head.html:3` gives every pager page
  an identical `<title>`. Fix: on node pages use the current pager URL
  (`with .Paginator` → `.URL | absURL`) for canonical/og:url and append the page
  number to the title.

- [x] **17. Missing `x-default` hreflang.**
  `layouts/_partials/seo.html:31-33`: after the `.AllTranslations` range, emit
  `<link rel="alternate" hreflang="x-default" href="…">` pointing at the
  default-language translation.

- [x] **18. Body images bypass the image pipeline.**
  `layouts/_markup/render-image.html:12-13` ships original bytes (no resize, no WebP,
  no srcset) while cards/covers go through `page-image.html`; one phone photo in an
  article body is multiple MB. Fix: when the matched resource is a raster image, emit
  a capped-width WebP with 1x/2x srcset like `page-image.html` does (keep the verbatim
  fallback for remote URLs and SVG; keep intrinsic width/height and the lightbox
  wrapping intact — the lightbox `inner` just receives the new `<img>`).

- [x] **19. Trophy backlinks/gallery do O(games × pages × languages) site scans.**
  Each game page runs five full `site.RegularPages` passes
  (`trophy/gallery.html:24`, `backlinks.html:17,19`, `related-shorts.html:15,17`),
  two of which `strings.Contains` over every page's entire rendered `.Content`. A
  realistic export (200 games × 100 articles × 2 languages) means ~80k full-HTML
  substring scans per build. Fix: build one per-language reverse index
  (anchorized matchKey → {backlink pages, shorts, media resources}) in a single pass
  via `partialCached "trophy/ref-index.html" . site.Language.Lang`, then
  dictionary-lookup per game page. Fold in the case-insensitivity fix (task 6) and the
  gather-loop duplication (task 27b). Verify against exampleSite: "Genoemd in",
  gallery, and related-shorts output must be identical (modulo task 6's now-matching
  mixed-case entry).

- [x] **20. Scripts block parsing.**
  `layouts/_partials/head/js.html:9,12`: `<script>` in `<head>` without `defer` (works
  only because main.js waits for DOMContentLoaded). Add `defer` to both dev and prod
  tags.

- [x] **21. CV photo (LCP candidate) is lazy-loaded.**
  `layouts/_partials/cv/header.html:30`: drop `loading="lazy"` (optionally add
  `fetchpriority="high"`) on this one above-the-fold image.

- [x] **22. CI re-fetches all OSM tiles on every push.**
  `.github/workflows/gh-pages.yml` (build job): Hugo's remote-resource cache is
  ephemeral in CI, so each push bulk-fetches map tiles — exactly what OSM's tile
  policy blocks (CLAUDE.md documents the 403 risk). Fix: add an `actions/cache` step
  for a fixed cache dir and pass `--cacheDir` to the hugo build. While there: consider
  bumping the `HUGO_VERSION: 0.162.1` pin (2.5 years old; keep ≥ the version CI last
  built with, and keep the theme's documented v0.158 minimum intact).

## Phase 4 — Polish & consistency

- [x] **23. Hardcoded Dutch "u" in route duration.**
  `layouts/_partials/route/stats.html:66` renders "1:30 u" on en/fr pages. Move the
  suffix into an i18n key (nl/en/fr) or fold it into `routeDuration` formatting.

- [x] **24. Term pages don't paginate.**
  `layouts/term.html:6` renders all pages unbounded, unlike `section.html`. Use
  `.Paginator.Pages` + the shared `_partials/pagination.html`.

- [x] **25. Shorts never link to their own page.**
  `layouts/_partials/short.html`: no element links to the short's single page (only
  reachable via sitemap/RSS/prev-next). Fix: wrap the date line in
  `<a href="{{ .RelPermalink }}">` — the classic social-card timestamp-permalink
  pattern. Mind the card's stretched-link convention (shorts cards currently have
  none, so a plain link is fine).

- [x] **26. Stats dashboard hardcodes platforms/types.**
  `layouts/_partials/trophy/stats.html:42,54`: `steam`/`psn` and the type list are
  hardcoded, so a new platform in the export (e.g. Xbox) shows up in the taxonomy
  filter tags but silently not in the dashboard. Derive keys from the aggregated
  `platformTotal`/`typeTotal` page params instead.

- [x] **27. Deduplicate repeated logic.**
  (a) The image-presence glob `or (.Resources.GetMatch "*.{jpg,jpeg,png,webp}") .Params.image`
  is repeated in `card.html:2`, `row-card.html:1`, `short.html:37`, `page.html:11`,
  `seo.html:47` and inside `page-image.html:23` — extract one shared partial that
  returns the match, used by all six.
  (b) The pct→Bulma-colour mapping exists five times (`trophies/page.html:3-5,47-48`,
  `game-card.html:11-13`, `game-embed.html:16-18`, `progress.html:13-14`) — extract a
  `trophy/pct-color.html` return-partial. (The backlinks/related-shorts gather-loop
  duplication is covered by task 19.)

- [x] **28. Print CSS de-styles links on every page, not just the CV.**
  `assets/css/main.css:964-969`: `a { color: inherit !important; … }` under
  `@media print` makes links in a printed *article* indistinguishable from text (the
  rationale only holds for the CV). Scope it to the CV page (body class or `.cv-…`
  ancestor), or print URLs via `a[href]::after` for articles.

- [x] **29. `theme.toml` is incomplete.**
  Add `demosite` (README has the live demo URL) and `licenselink`; extend
  `features`/`tags` with the headline features (trophies, cv, route maps, lightbox,
  video).

- [x] **30. Dev-mode fingerprinting doesn't match the docs.**
  `layouts/_partials/head/css.html:2-7`: `bulma.css`/`iconoir.css` are fingerprinted
  even in development; CLAUDE.md claims dev output is non-fingerprinted (only
  `main.css`/`main.js` actually switch). Either add the `hugo.IsDevelopment` branch
  for the vendored files or correct CLAUDE.md — pick one, keep them consistent.

- [x] **31. Burger `aria-label` i18n** — covered by task 10 (listed here so the i18n
  sweep isn't forgotten if task 10 is done differently).

- [x] **32. Unused i18n keys.**
  `locked` and `completion` are defined in all three language files but referenced
  nowhere. `locked` gets used by task 14; for `completion`, either wire it in where
  completion percentage is shown or delete it from nl/en/fr.

- [x] **33. CLAUDE.md sync sweep (do last).**
  Known drift found during review: `trophy/related-shorts.html` + i18n key
  `relatedShorts` are undocumented; the backlinks section still says "every page"
  while shorts are split into their own section; documented stats key `completion` is
  unused while actual keys `sourcesCompleted`/`averageProgress` and home-bar keys
  `trophiesSubtitle`/`recentlyEarned`/`recentlyCompleted` are undocumented; trophy
  i18n keys are documented as "(nl/en)" but exist in fr too. Additionally document
  every behaviour changed in phases 1–4 (lightbox id scheme, render-hook image
  pipeline, reverse index, burger markup, pagination markup, …).

---

## Final verification (after all phases)

1. `cd exampleSite && hugo --printPathWarnings --printUnusedTemplates` — zero warnings.
2. Spot-check built output: subpath `og:image`, no duplicate `id="lb-…"` within a page,
   canonical on `/shorts/page/2/`, valid `<progress>` values, no `<footer>` in
   `<footer>`, no "0001" dates.
3. `hugo server` the exampleSite and keyboard-test: burger, language switcher,
   pagination, lightbox, trophy pages in nl/en/fr.
4. Run an HTML validator (e.g. `vnu`/validator.nu) over a handful of built pages if
   available.
