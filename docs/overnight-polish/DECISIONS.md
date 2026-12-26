# Overnight polish: decisions

Made without asking (Ethan is asleep); each is the safest reasonable choice, and each change is its own commit.

1. **The cache files from the site deploy (`.wrangler/`) are ignored, not committed.** They hold Cloudflare account
   details and the repo is public.
2. **The baseline is the full run that finished at 00:05 on `347d13e`**, from a clean build: the code is the same
   as the saved version (`d22e67e` only adds a `.gitignore` line). 22 / 22 unit, 33 UI (31 passed, 2 skipped by
   time of day / hand-sent pushes), 200 / 200 API.
3. **Work notes live in `docs/overnight-polish/`**, so the repo's top level stays as Ethan asked on Dec 25.
