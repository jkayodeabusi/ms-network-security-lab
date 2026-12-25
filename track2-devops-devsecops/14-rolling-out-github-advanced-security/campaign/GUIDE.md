# One bug, one page: "path traversal"

**What it is.** The visitor sends a file name. The app opens it. `../` means "one folder up", so the visitor walks out of the folder.

**The fix, in one sentence.** Work out the full path first, then check that it's still inside the folder, **with the slash at the end**.

```js
const full = resolve(FOLDER, name);
if (!full.startsWith(FOLDER + sep)) throw new Error('outside the folder');
```

**Two fixes that look right and aren't**

| Fix | Why not |
|---|---|
| `full.startsWith(FOLDER)` | `files-old` starts with `files` too. That's the neighbour |
| refuse every name with `..` in it | closes `rules..2026.txt`, a normal file |

**Done means:** `test/stay-inside.test.js` is green, and the alert closes by itself after the merge. Don't dismiss it.
