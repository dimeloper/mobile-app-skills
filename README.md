# mobile-app-skills

Claude Code skills I use to ship and market my own mobile apps. Each skill lives in `skills/<name>/` with a
`SKILL.md` and whatever files it needs.

| Skill | What it does |
| --- | --- |
| [editorial-store-screenshots](skills/editorial-store-screenshots/SKILL.md) | Turns a plain App Store or Google Play screenshot set into an editorial strip. |

## editorial-store-screenshots

A plain store set describes screens: one phone per panel, a flat background, a small caption that names the
screen. The editorial set makes one claim per panel and uses the screen as evidence. It alternates brand, neutral
and dark grounds, sets a two-voice headline (a short sans setup, then the payoff in an italic serif), tilts the
phones, lifts the card that proves the claim out of the device, and lets one phone run across two panels.

![BabyTrack+ on the App Store: the plain 1.4.8 set above, the editorial 1.5.0 set below](docs/babytrack-before-after.jpg)

[BabyTrack+](https://babytrack.plus) 1.4.8 above, 1.5.0 below. The 1.5.0 set was built with this skill and went
live on both stores on 2026-11-26.

The skill gives Claude the rules and their order:

1. **Product rules first.** The app's own screenshot guide, listing copy and claim limits (no prices, no ratings,
   no medical claims) beat anything in the skill.
2. **Real captures only.** Every phone and every lifted card is a crop of an actual capture. A claim with no
   capture goes on a "needs capture" list. Claude never draws or generates a screen.
3. **One claim per panel.** The strip is written as sentences before any layout. Headlines are two lines, four
   words at most, and each passes a "so what?" test.
4. **Colour and type from the brand.** Grounds and fonts come from the app's theme file, with script coverage
   checked for every locale.
5. **Measured seams.** A script reports every phone and card's distance from the panel edges, so nothing ends as
   a sliver at a seam.
6. **Ship it as a test.** The skill sizes a Product Page Optimization or Play store listing experiment rather than
   swapping the live set on faith.

It produces a brief (audit table, the strip as sentences, palette, fonts, panel table, test plan), the rendered
strip, and per-panel PNGs at 1320 x 2868. Google Play gets its own build: upright phones and a smaller headline
block.

### The template

`skills/editorial-store-screenshots/template/` is a working six-panel deck with labelled placeholder captures, a
render script and the seam check. Copy it into your assets repo, drop your captures into `captures/<lang>/`, and
Claude edits the layout from there.

![The template rendered with its placeholder captures](docs/template-strip.png)

Rendering needs Chrome or Chromium and ImageMagick 7.

## Install

Pick one.

**Claude Code plugin.** In Claude Code:

```text
/plugin marketplace add dimeloper/mobile-app-skills
/plugin install mobile-app-skills@mobile-app-skills
```

**skills CLI.** Works with Claude Code and other agents:

```bash
npx skills add dimeloper/mobile-app-skills --skill editorial-store-screenshots
```

**By hand.** Copy the skill folder into your personal skills:

```bash
git clone https://github.com/dimeloper/mobile-app-skills.git
cp -R mobile-app-skills/skills/editorial-store-screenshots ~/.claude/skills/
```

Then ask for it in plain words: "redesign our App Store screenshots", "make the listing pop", "build a panoramic
screenshot set", "make a variant for a PPO test".

## Companion skills

This skill does one job. It leaves three neighbouring jobs to other skills, and works without them.

| Job | Skill | Notes |
| --- | --- | --- |
| Capture the app | `native-app-capture` | My own capture skill, not published. Any real capture works: `xcrun simctl io booted screenshot`, Maestro, or a device. |
| Scaffold a screenshot editor | [app-store-screenshots](https://github.com/ParthJadhav/app-store-screenshots) | A Next.js editor with device frames and export sizes. Use it when you want a GUI. This skill works on a plain HTML stage instead. |
| Audit the listing text | `aso` from [marketingskills](https://github.com/coreyhaines31/marketingskills) | Title, subtitle, keywords and description. The headlines in the artwork should agree with them. |

Headline copy also goes through [no-ai-slop](https://github.com/petergyang/no-ai-slop) before it ships, if you
have it installed.

## License

MIT, see [LICENSE](LICENSE). Copyright DK Digital Studios (Dimitrios Kyriakakis).
