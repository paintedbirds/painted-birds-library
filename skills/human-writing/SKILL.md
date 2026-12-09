---
name: human-writing
description: Write, audit or rewrite public copy so it sounds like a person wrote it and not an AI. Use for taglines, bios, LinkedIn or Instagram profiles and posts, captions, website copy, case studies, proposals and emails, in English or Spanish. Triggers on "sounds like AI", "sounds generated", "too generic", "make it sound human", "suena a IA", "muy genérico", "humanize", "remove AI tells", or any request to draft brand copy.
license: Apache-2.0. Copyright 2026 Painted Birds. See LICENSE and NOTICE.
---

# Human Writing

Copy that sounds generated gets skipped. The reader cannot say why, but they stop trusting it. This
skill finds the patterns that give a text away, removes them, and rebuilds the copy from real
material in the brand's own voice, without inventing anything.

Three modes:

- **Draft**: write new copy for a channel.
- **Audit**: list what gives a text away, with severity. Change nothing.
- **Rewrite**: fix a text and say what changed.

If the mode is not clear, audit first and offer the rewrite.

## 1. Find the voice before writing

Generic copy comes from writing with rules and no examples. Before drafting, collect:

1. **The project's voice doc.** Look for `.claude/project-context.md` with a `## Voice (human-writing)`
   section, in the current directory and its parents. It points to the brand's voice rules, banned
   words and reference texts. Read them. They win over this skill when they disagree.
2. **Reference texts.** Two to five texts the team already published and likes: blog posts, case
   taglines, past captions, emails. If the voice doc has none, ask for them. Rules describe a voice;
   examples carry it.
3. **The facts.** What actually happened in the project or with the client. Every specific in the
   copy must come from here.

Then name what the reference texts do: how they open, sentence length, person and formality,
humor, what they never say. Write to match that, not to match this skill's examples.

## 2. Draft

- Open with something the reader has lived: a scene, a situation, a real before. Not with what the
  company does.
- One idea per piece. Short lines, varied because the idea needs it.
- Tell a project as before and after, with one small real detail.
- Plain verbs people use at a table. Contractions in English. In Spanish, the register the brand
  uses, including voseo if that is how they talk.
- One call to action, as an invitation.
- Then run the audit on your own draft. A first draft always has some tells.

## 3. Audit

Read [references/patterns.md](references/patterns.md) and check the text against it. For Spanish,
also [references/spanish.md](references/spanish.md). Optionally run the scanner for the mechanical
ones:

```bash
bash scripts/scan.sh draft.txt
```

The scanner only catches words and punctuation. Structure, invented facts and voice need a read.

Report each finding as: severity, the exact text, the pattern, the fix. Highest severity first. If
the text is already good, say so and stop.

## 4. Rewrite without adding a fake voice

Removing tells has its own failure: the editor installs a stock "human" personality. Never add any
of these to a text that did not have them:

- **Invented specifics.** A number, client, tool, scene or detail with no source. It reads better
  and it is worse than the vague line, because it is false. If a detail is missing, flag it and ask.
- **Invented experience.** "We've seen this a hundred times", "in my experience", without a source.
- **Invented opinions.** "Everyone says X and they're wrong", unless the author argued it.
- **Performed candor.** "Let's be honest", "real talk", "here's the thing".
- **Staccato.** Chopping normal sentences into fragments to sound punchy.
- **Dashes for drama.**

The test for every edit: did the fact and the stance come from the source or from the person you
are writing for? If not, it stays out. Cutting filler and sharpening a buried point are always in
scope.

## 5. Check before handing it over

- Could another company publish it without changing a word? Rewrite it.
- Is there a real scene or detail? If not, it is still generic.
- Read it aloud. Would someone on the team say it to a client over coffee?
- Run the quick check in order: dashes, groups of three, "not X but Y", question then answer,
  reframes and preframes, filler words, a closing summary.
- Count characters when the channel has a limit, and say the count.
- List anything you wrote that is not backed by a source, so the person can confirm it.

## Background reading

Written in our own words after reading these. Worth a look for more patterns:

- The AI-isms of Writing Bible, a community catalog of AI writing patterns with severities.
- https://github.com/conorbronsdon/avoid-ai-writing, an audit and rewrite skill. Its "never inject"
  guardrails shaped section 4.
- Finn McAlister's LinkedIn post on twelve AI writing patterns and their human opposites.
