# latte.lol UI

1. Make a public GitHub repo (e.g. `latte-ui`) and upload `Library.lua`.
2. Open the file on GitHub, click **Raw**, copy the URL.
3. In your script:
```lua
local Library = loadstring(game:HttpGet("PASTE_RAW_URL"))()
```
See `Example.lua` for every control. `src/` holds the separate modules; after editing them run
`python3 build.py src Library.lua` to rebuild the single file.
