---
name: agent-qa-flows
description: Write and run short QA flows that an AI agent carries out on a real build of a mobile app, judging only what the screen shows. Covers picking flows, pass conditions that can fail, an app facts file that prevents false alarms, a known starting state for every run, one agent and one emulator per flow, planting a bug to prove a flow works, and checking a FAIL before reporting it. Use when asked for agent-run QA, a smoke test of a mobile app before a release, QA flows for Expo's QA Swarm format, or a check of a feature on an emulator without writing scripted UI tests. It checks whether features work. It does not judge how easy the app is to use, and it does not replace unit tests or scripted tests in CI.
---

# Agent QA flows

A flow is a page of plain text: what to do, what must be on the screen, and what
counts as a pass. An agent with no knowledge of the code follows it on an
emulator, saves a screenshot per step and writes a verdict.

Agents are generous testers. Given a vague pass condition they explain away what
they see, and given the source code they explain away the bug. Most of this skill
is about making a PASS mean something.

Your part is coordinator: you write the flows, prepare the devices, start the
testers and check their verdicts.

| File | Use |
| --- | --- |
| [template/qa-lane.md](template/qa-lane.md) | Instructions for the tester. Give it to each one unchanged |
| [template/app-facts.md](template/app-facts.md) | What the tester must know about the app. Fill it in |
| [template/flows/edit-start-time.md](template/flows/edit-start-time.md) | An example flow, for an invented time tracker |
| [template/fresh-lane.sh](template/fresh-lane.sh) | Puts an Android emulator into a known state |

Suggested places in the project: `.eas/agents/` for the first two, `.eas/qa-flows/`
for the flows, `scripts/` for the script. Expo's
[QA Swarm](https://docs.expo.dev/agentic-workflows/qa-swarm/) reads flows in this
style, so read its docs if you plan to move there. Nothing here needs Expo or a
paid service.

## 1. Pick two flows first

Start with the first launch and the action people do most. Add a flow when a bug
gets past you, or when a feature spans several screens and a restart.

Good flows check something that only shows on a running app: a value carried from
one screen to the next, data that survives a restart, recovery after a failed
upload. Leave single functions to unit tests. Leave anything that has to block
every merge to scripted tests, because an agent can do the same flow slightly
differently each time.

## 2. Write the flow

One flow checks one thing and fits on a page. It has four parts:

1. **One sentence** that says what it checks.
2. **Numbered steps**, each with the action and what must be on the screen after
   it. Use the labels the app shows.
3. **Out of scope**, so the tester does not wander into purchases or settings.
4. **The pass condition.**

The pass condition decides whether the flow is worth running. Write it so that
the bug you fear cannot satisfy it:

| Passes too easily | Can fail |
| --- | --- |
| The duration looks right | The duration is within 2 minutes of "stop time minus new start time". About 10 minutes is a FAIL: it comes from the old start time |
| The entry is saved | After a restart, the list shows one entry with the exact note "QA note 14:05" |
| The meal can be repeated | The second entry has the same items and the same amount as the first |

- Name the wrong value as well as the right one when you can predict it.
- Let the tester work out expected times from what it did. Fixed clock times in a
  flow go stale.
- Choose values that cannot appear by accident. If the default amount is 1, use 3.
- Add a stop rule for a bad start ("if the list is not empty, write FAIL with the
  reason 'list is not empty'"). Otherwise old data decides the verdict.

## 3. Write the app facts

The tester does not know the app, so it reports normal behaviour as a bug. Write
down what would surprise a stranger:

- where the main screens are and what happens after saving
- options that are hidden until a condition is met
- sheets, tips and permission dialogs that can cover a screen, and what to tap
- what the test environment cannot do, such as uploads that always fail there
- actions nobody may take: buying, inviting, deleting an account

State facts only. "Saving can be slow" invites the tester to excuse a hang; "a
save takes up to 5 seconds on this server" does not. Never list a known bug as
expected behaviour without saying it is a bug.

When a run ends in a false alarm, add the missing fact the same day. Repeated
false alarms teach everyone to ignore a FAIL.

## 4. Prepare the device

Each run starts from the same state, or yesterday's data passes today's flow.
[template/fresh-lane.sh](template/fresh-lane.sh) clears the app on an Android
emulator, opens it and can run a setup flow.

It erases app data, so it refuses anything that is not an emulator, and it
refuses a build that it cannot recognise as a test build:

- `BUILD=staging` (the default) looks inside the installed app.
- `BUILD=dev` takes a debuggable build that loads its code from a local dev
  server, and looks inside the code that server sends.

Both need your test host in there and refuse if they find the production host.
With no staging server, a backend on your own computer works: run it, name it in
the build's environment file, and list its port in `REVERSE_PORTS`.

Fill in the values at the top of the script, then try both refusals before the
first real run: a made-up phone serial, and an emulator with the production
build.

Clearing the app does not clear the server. If a flow creates data in an account,
reset that account before each run too, with a seed script that deletes and
recreates only the test account's data.

A development build can put its own tools in the tester's way. Handle them before
the tester starts, or write them into the app facts:

- A developer menu can open over the first screen after the app is cleared. Close
  it in the setup flow.
- A floating tools button can cover a button of the app. Move it in the setup flow.
- Opening it from the launcher can start the development tool instead of the app.
  The script writes a `restart` command next to `device` for this.
- Changing the code while a tester works reloads the app under them, on every
  device that uses the same dev server.
- After you plant a bug, the server can send the old code for a moment. Look for
  the change in the bundle, then restart the app before the tester starts.

If a flow needs a sign-in, use a demo account made for tests, with one account
per flow that runs at the same time. Keep the password out of the flow, the app
facts and the brief. The script reads it from a file outside the repository.

## 5. Run it

Start a new agent for each flow, with an empty context. A fork of this
conversation knows the code and what changed. Give it exactly this:

1. [template/qa-lane.md](template/qa-lane.md), unchanged
2. the app facts
3. one flow
4. its evidence folder, which git ignores

Do not mention a recent change, a suspected bug or the result you hope for.

Flows can run at the same time when each has its own emulator, account and
evidence folder. Two testers on one device spoil both runs. Android emulators
started with `-read-only` can share one virtual device.

## 6. Prove that the flow can fail

A flow that has only ever passed has told you nothing yet. Before you rely on one:

1. Break the app in the way the flow should catch. Change one line, such as using
   the old start time for the duration.
2. Run the flow with a new tester that does not know about it.
3. It has to say FAIL, at the step you expect, for that reason.
4. Undo the change, confirm with `git diff` that it is gone, and run the flow once
   more.

If it passes on the broken build, rewrite the pass condition and repeat. For a flow
written to guard a fix, the build from before the fix does the same job. If the
flow passes there too, it does not guard that fix.

Keep a table next to the flows, and write "not proven" where that is the truth:

| Flow | Last run | Result | Shown to fail on |
| --- | --- | --- | --- |
| `edit-start-time` | 2.1.0 | PASS | duration taken from the old start time |
| `first-launch` | 2.1.0 | PASS | not proven |

## 7. Check a verdict before you report it

Open the evidence for every FAIL and find the cause:

- **Bug**: the screenshot shows it, and you can repeat it or find the line in the
  code that explains it.
- **Gap in the flow or the facts**: the app is right. Fix the text and rerun.
- **Environment**: the emulator, the test server or a lane shared by mistake.
  Repair it and rerun with a new tester.

Look at the PASS evidence too, at least the screenshot that decides the pass
condition. Read the tester's list of odd things: it often contains what the flow
did not ask about. Treat each one as a question until you have repeated it.

Report per flow: the build, the device, PASS or FAIL with the exact values, whether
the flow is proven, and what was not covered.

## What this cannot tell you

- **That the release is fine.** It covers these flows on this device. Purchases,
  push, sign-in with Google or Apple, and real cameras usually need a person with
  a phone.
- **Anything about the other platform.** An Android run says nothing about iOS.
- **That a release build behaves the same**, when you ran a development build.
- **Whether people understand the screen.** A flow tells the tester what to tap.

This method was worked out on Android emulators. The script is Android only. On
iOS the flows and the tester rules stay the same, but you need your own reset and
a tool that can tap, such as Maestro or mobile-mcp.

## Done checklist

- [ ] Every flow has a pass condition that the likely bug would fail.
- [ ] The reset script was seen refusing a phone serial and a production build.
- [ ] Every run started from a fresh state with a new agent.
- [ ] No brief mentioned a change, a suspected bug or a hoped-for result.
- [ ] Every flow was seen to fail once, or is marked "not proven".
- [ ] Every FAIL was traced to a bug, a gap in the text or the environment.
- [ ] Planted bugs are out of the code.
