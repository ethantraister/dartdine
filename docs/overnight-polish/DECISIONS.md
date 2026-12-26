# Overnight polish: decisions

Made without asking (Ethan is asleep); each is the safest reasonable choice, and each change is its own commit.

1. **The cache files from the site deploy (`.wrangler/`) are ignored, not committed.** They hold Cloudflare account
   details and the repo is public.
2. **The baseline is the full run that finished at 00:05 on `347d13e`**, from a clean build: the code is the same
   as the saved version (`d22e67e` only adds a `.gitignore` line). 22 / 22 unit, 33 UI (31 passed, 2 skipped by
   time of day / hand-sent pushes), 200 / 200 API.
3. **Work notes live in `docs/overnight-polish/`**, so the repo's top level stays as Ethan asked on Dec 25.
4. **The meal slider keeps the system's Liquid Glass control** with every label in ink and a white (dark mode: a
   step lighter) thumb, rather than a custom control. That's how iOS's own segmented controls read, it keeps the
   glass lens while sliding, and measured contrast is 9.1:1 or better everywhere.
5. **The ⋯ list's red "Block" (2.5:1 over glass) is left as is.** It's Apple's destructive color in its own action
   list; apps can't recolor it, and Increase Contrast darkens it. On the iPhone checklist.
6. **Fetching the week ahead stays as it was.** Last night's tour waited over a minute for dinner, which looked like
   the background fetch crowding out the meal on screen. Measured on a fresh install with the live feed: lunch took
   6.6 s and 5.7 s; with the background fetch one week at a time, 6.8 s and 8.5 s. No difference beyond Dining's
   own speed (about 6 s for one meal's week), so the change was reverted. After the first open, saved menus make
   every meal instant for 12 hours.
7. **Changing meal or day still switches instantly; the fade was tried and removed.** Recorded frame by frame: the
   list faded some cards, swapped the dessert tiles at once, and cross-faded the status line so two times showed on
   top of each other ("Starts at 2:30 AM" between 7:30 AM and 9:30 PM). Instant is cleaner, and never in the way.
8. **Ideas 8 and 9 (warmer copy for nothing posted / can't reach Dining, and placeholder cards while loading) were
   left as they are.** The existing copy is short and says what to do; and since the menu is fetched ahead and
   kept for 12 hours, loading now shows only on a fresh install.
