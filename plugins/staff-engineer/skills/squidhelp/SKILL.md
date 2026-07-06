---
name: squidhelp
description: List the installed squidcode ("squid") skills with one-line descriptions, or show the full description of one. Use when the user says "squidhelp", "list squid skills", "what squid skills do I have", "what does squidX do", or "/squidhelp <name>".
---

# squidhelp

Discover the squid skills you have installed.

```bash
~/.claude/skills/squidhelp/help.sh            # one-liner per skill
~/.claude/skills/squidhelp/help.sh squidapp   # full description of one
```

- **No argument** → every installed `squid*` skill with a one-line summary.
- **With a skill name** → that skill's full description + doc body.

It scans its sibling skills, so it always reflects exactly what's installed — the free tier shows the free skills; the full pack shows all of them.
