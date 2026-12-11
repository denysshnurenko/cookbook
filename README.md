# cookbook

Практичні рецепти мого dev-тулінгу — за зразком [agterm cookbook](https://github.com/umputun/agterm/tree/master/cookbook):
кожен рецепт — самодостатня тека зі скриптами і двома доками: `README.md` (людині —
що це, як поставити, як користуватись) + `AGENTS.md` (AI-агенту — контракти скриптів,
процедури, інваріанти; згодовується як skill або контекст).

| Рецепт | Що робить | Потребує |
|---|---|---|
| [worktree/](worktree/) | git worktree на кожну гілку з ізольованим оточенням (БД/порти) — створення і архівація | zsh, git, jq, docker; опційно agterm, tmux, solidtime |
| [daily-brief/](daily-brief/) | бриф до стендапу, який агент збирає сам з GitHub, Slack і трекера задач — Canvas + короткий меседж у канал, окремо «що висить на мені» | Claude Code, gh, jq, python3, Slack MCP; опційно MCP трекера |
| [slack-user-token/](slack-user-token/) | агент пише в Slack від твого імені через user token — надсилає, редагує, вантажить файли, без MCP | python3; Slack app з user token (як отримати — в README) |
| [watchers/](watchers/) | демони, які самі друкують промпт у сесію агента: review на моєму PR, merge gate, зміни в тікеті, питання, Done — патерн, умови всіх шести і робочий приклад на `gh` | python3, gh, agterm |
| [ticket-skill/](ticket-skill/) | `/ticket` — десять етапів однієї задачі в своєму worktree і сесії, стан у `.harness/ticket.md`; `/epic` — бригадир і стек шарів (`gh stack`). Стартовий skill, який можна скопіювати | Claude Code, git, gh; опційно gh stack, трекер |
| [asks/](asks/) | список «що сесія чекає саме від мене»: кожне питання до людини записане, закривається лише її відповіддю, Stop hook вимагає блок «Від тебе:» у кінці відповіді | python3, Claude Code |
| [process-map/](process-map/) | один JSON про дошку команди — що означає колонка і в кого мʼяч — і генератор Claude skill з нього, щоб агенти не вгадували статус з назви | python3 |
| [nightly-retro/](nightly-retro/) | «Сон»: щоночі headless Claude читає сесії за день, знаходить промахи, що повторюються, і пропонує по одному правилу на Так/Ні зранку | Claude Code, cron/launchd |
| [reply-draft/](reply-draft/) | відповідь колезі в Slack чи тікеті: сесія пише чернетку, людина рецензує і тисне Send; lock на тред і voice lint проти «машинного» тону | Claude Code; сторінка рецензії на твій вибір |

У [daily-brief/](daily-brief/) також `agenda.py` — «на дейлік: …» з будь-якої сесії потрапляє в список, який бриф покаже зранку.

> Цей репозиторій — автоматичне дзеркало з мого приватного harness-репо: прямі
> коміти/PR-и сюди буде перезаписано наступним синком. Пропозиції — через issues.
