# Step Controller – One Prompt at a Time

**How this system works:**
1. `current_step.txt` contains only a number (example: 1)
2. You give Grok Build the start command below
3. It reads the number, executes **only that one prompt**, writes a summary, increases the number by 1, then **STOPS**
4. You run the same start command again to continue

---

## START COMMAND (copy this to Grok Build every time)

```text
You are a senior Godot 4 developer. You must follow the step controller strictly.

1. Read the file `current_step.txt`. It contains a single number.
2. Read `15_TOP_TIER_PROMPTS.md`.
3. Execute **ONLY** the prompt that matches the number in `current_step.txt`.
4. Do not execute any other prompt.
5. After you finish the single prompt:
   - Append a clear summary to `progress_logs/06_toptier.md`
   - Overwrite `current_step.txt` with the next number (current + 1)
6. Then STOP completely. Do not continue to the next prompt.

Rules:
- One prompt only.
- Keep existing systems working.
- Prefer small safe changes.
- If the prompt number is higher than 500, write the whole list complete and stop.

Begin now.
```

---

## Example flow
- current_step.txt = 1 → runs Prompt 1 → writes 2 into the file → stops
- You paste the start command again → runs Prompt 2 → writes 3 → stops
- Continue until 500
