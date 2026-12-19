---
description: Overnight self-paced loop with usage guards. Args - <wake time> <task>
argument-hint: <wake time, e.g. 07:30> <task>
---

The user is going to sleep now. Make the most of the user's Claude Pro plan to get the task fully done, within the limits below.

Input: `$ARGUMENTS`. First token is the user's wake time, the rest is the task. If either is missing, ask once.

Use the `/loop` skill with no interval to run the task. Requirements:

- Each wake, check usage before anything else.
- Weekly cap is an even-pace line, not a fixed number: `cap = 100 × (hours since the weekly reset) / 168`, using the reset timestamp from usage, with fractional hours. Compare the absolute weekly usage % against it and recompute on every wake. Example: weekly resets Mon 10:00, now Thu 02:00 → 88h elapsed → cap = 52.4%. If weekly usage is 50%, there are 2.4 points left. Stop for good once usage reaches the cap.
- Front-load the work. Don't spread usage across a window. Work hard and continuously in the current 5-hour window until it reaches about 90%, then sleep until the next window opens (the `/loop` skill caps each sleep at 1 hour, so chain sleeps until the reset) and do the same there. The user may wake up early and wants the best possible results as soon as possible.
- Never stop early because a run found no improvement or the task seems done. Keep going until a limit is hit, trying a different idea or angle each time: go broad (new areas), go deep (dig further into a promising one), branch off from an earlier finding, or try a variation of an earlier idea. Variations are fine; repeating the exact same thing is not.
- Keep two separate things:
  - The task output: always the best current version of what the user asked for, kept clean and usable at any moment. Fold improvements into it as you go.
  - An ideas log, separate from the output: one entry per idea tried, with what it was and what came of it. Read it before each run so no idea is repeated, and so a later wake can continue where the last left off.
- Hard stop: the 5-hour window that contains the user's wake time must stay completely unused. Before doing any work, check when the current window resets. If the current window's reset is after the wake time (the window the user will wake into), or there is no current window and the wake time is less than 5 hours away, do not start work. Stop for good instead. Do not wait for the wake time itself.
- When you stop, for any reason, stop wherever you are and leave a short report with links.
