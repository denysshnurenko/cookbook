# How I write

<!-- Template. Fill it with YOUR rules and YOUR samples. The agent reads this file before every
     draft; the lint reads the Tells list. Every rule should trace back to something you said
     or corrected, not to a guess about your style. -->

## Rules, in my own words

1. **Who reads it decides what goes in.** <A manager: the outcome and the task link, no PR or
   branch links. A developer: the identifiers, in `code`.>
2. **Answer first, then the evidence.** No greeting, no "hope this helps", no apology.
3. **Address a person with a mention**, never a bare name.
4. **Quote the question** before the answer when there is more than one, or it came from elsewhere.
5. <Language: the language of the place it is posted in. Technical terms stay in English.>
6. <Length: what is too long for each register.>
7. <Your own rule, with the date and the draft that taught it.>

## Tells (what gives a machine away)

The lint checks these. Strict = refuse, soft = warn.

| tell | mine | the agent's | level |
|---|---|---|---|
| full stop at the end of a paragraph | <never / sometimes> | often | soft |
| dash | `<" - ">` | `—` | soft |
| quotes | `<straight ">` | `«»` / `“”` | strict |
| ellipsis | `<...>` | `…` | strict |
| chatbot phrases | never | "hope this helps", "let me know", "it's worth noting", "in summary" | strict |
| "not just X, but Y" | never | often | strict |
| the text describes itself | never | "in short:", "without technical details" | strict |
| bold, dash bullets in a chat message | <rarely> | often | soft |
| <your tell> | <yours> | <the agent's> | <level> |

## Samples — tracker / ticket comments

<!-- 5–10 real comments you confirm as yours, each with date and length. Typical length: <N> chars. -->

### <YYYY-MM-DD> · <N> chars

```
<your comment, verbatim>
```

## Samples — team channel

<!-- One section per channel if they differ (an engineering channel vs a client channel).
     Typical length: <N> chars. -->

### <YYYY-MM-DD> · <N> chars

```
<your message, verbatim>
```

## Samples — direct messages

<!-- Usually the shortest register. Typical length: <N> chars. -->

```
<your message, verbatim>
```

## Structure of a long reply

<!-- Over ~450 chars: blocks split by a blank line, one emoji heading per block, identifiers in
     `code`. Paste one long reply of yours as the model. -->

```
📄 <what this is about>

✅ <what is done>

⚠️ <what to watch>

❓ <what I need from you>
```
