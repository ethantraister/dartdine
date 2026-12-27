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
9. **The menu's meal times show only once Dining has posted that meal.** The hours are the regular term's (A5), so
   with nothing posted the line could say "Serving now" over "No lunch posted". Hidden while loading too, so it
   never says a meal is on before the menu says it exists. A posted meal on a short break day can still be wrong.
10. **The last-half-hour countdown is on both the menu and Foco's line**, so the two never disagree.
11. **The remembered side is cleared at sign-out**, with the other things the phone keeps per account.
12. **The Release archive was built to check the code, not to ship:** it's still build 17 (already in App Store
    Connect). Bumping to 18 is part of the upload step, so left to Ethan.

After Ethan's first look (Dec 27):

13. **The slider is the ink thumb again (his "this looks good"), with only the label switching to ink while a
    finger is down.** iOS ignores the pressed-state label colors inside the glass lens, so this needs a small
    wrapper around Apple's control rather than a custom one: same glass, same accessibility. Last night's white
    thumb (0370413) is replaced.
14. **A held card shows as a single-card preview**, which iOS places just above the menu rather than exactly where
    the card sits. That's how it presents one item. A preview shape alone didn't stop the row lifting.
15. **With the menu's meal line removed, "Pad Thai is on now" stays**, from a plain is-it-being-served check. Foco's
    own line ("Dinner · until 8:30 PM", counting down in the last half hour) also stays: it was there before, and
    only the menu's line was called useless.
16. **The Friends sheet keeps the "Friends" heading only while signing up**, where its title is "Add your friends".
    Friend requests and requests you sent keep their headings.
