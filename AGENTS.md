# AGENTS.md — Operating Manual for AI Coding Agents

<!-- ЗАПОЛНИТЬ: замените абзац ниже описанием ВАШЕГО проекта. Важно: строка
     "This is a ..." должна остаться в первых 10 строках файла — её ищет
     скрипт проверки audit-harness.sh ("что это за система" в начале файла). -->
This is a harness template for AI coding agents: a project skeleton that makes agent
sessions start fast, stay in scope, verify their work, and resume cleanly.

<!-- ЗАПОЛНИТЬ: 1–2 предложения о назначении проекта (что строим и для кого). -->

## Startup Workflow

Before writing code (session start / clock-in):

**Продолжение в новом чате:** стартованная (◐) сессия продолжается в новом чате без
полного ритуала — AGENTS.md уже прикреплён к контексту (шаг 2 пропускается), доки
шага 3 не перечитываются; читаются только файл сессии (`solution/sessions/`),
`git log --oneline -5` и шаг 7 (progress.md целиком — все 4 секции); шаг 4
(`./init.sh`) — как обычно; ARCH-GATE (шаг 8) не повторяется, если строка гейта в
файле сессии уже ✅/N/A; фичи — из шапки файла сессии, `feature_list.json`
перечитывается только при закрытии фичи. Один чат = одна волна работ (старт /
содержательная волна / закрытие), между волнами — новый чат по этому правилу.
Шаблоны диспетчера/исполнителя — [docs/AGENT-OPERATIONS.md](docs/AGENT-OPERATIONS.md),
раздел «Гигиена контекста».

1. Confirm working directory with `pwd`
2. Read this file completely
3. Read project docs if present: [Architecture](docs/ARCHITECTURE.md), [Product](docs/PRODUCT.md), канон проекта — [solution/sessions/S00_session.md](solution/sessions/S00_session.md)
4. Create/verify the session file first — механика: `make new-session S=<ID> TITLE="..." F=<feat-XXX> [ROLE=продолжает]` (копия TEMPLATE_session.md под ID + строка в реестре `solution/sessions.md`, per `solution/README.md` lifecycle; нарратив — предусловия/задачи/ловушки — заполняет агент), then run `./init.sh` to verify the environment is healthy — it includes the session-start gate (`scripts/guard-subagents.sh --phase start`): the gate bites only the session you START (header status flipped to `◐ в работе`; planned `[ ] не начата` sessions are skipped), auto-adds missing checkboxes (`[FIX]`), and `make check` stays RED until that session's ARCH-GATE line is `✅ + evidence` or a genuine `N/A — reason` (`N/A — сессия не начата` does not pass for a started session)
5. Read `feature_list.json` to see current feature state
6. Review recent commits with `git log --oneline -5`
7. Read `progress.md` (секции — только уникальные носители: Current State, Blockers/Risks, Decisions Made, Notes for Next Session; история — в git и файлах сессий, здесь не дублируется) — and `session-handoff.md` if present
8. Architectural gate (ARCH-GATE) — ритуал старта сессии, до любого кода:
   - **Отметь старт в файле сессии**: статус шапки → «◐ в работе» и чекбокс старта в «Предусловиях» — именно это включает гейт (запланированные «[ ] не начата» он скипает);
   - **canon-check**: сессия трогает архитектуру (границы модулей, новая зависимость, схема/ER, нерешённый дизайн-вопрос) → диспетчеризуй субагента `architect` в режиме `canon-check` по плану сессии; компактная диспетчеризация (путь плана + вопрос + канон-указатели, без простыней — он читает по требованию);
   - **запиши вердикт** в строку ARCH-GATE файла сессии: `✅ + verdict/evidence` либо внятный `N/A — причина` (например: границы модулей/зависимости/схема/ER не затрагиваются); «N/A — сессия не начата» у стартованной сессии не проходит;
   - **findings fixed or explicitly ruled before implementation starts** — находки canon-check закрыты или явно решены (rulings) до первого код-коммита;
   guard-enforced: `scripts/guard-subagents.sh --phase start` (внутри `./init.sh` / `make check`) держит `make check` красным, пока ARCH-GATE стартованной (◐) сессии не заполнен.

Субагенты (`architect`, `code-reviewer`) — read-only советники/контролёры; рабочие
шаблоны их определений — в репо: [templates/agents/](templates/agents/README.md)
(установка — копирование в `~/.zcode/agents/` персонально или в `.zcode/agents/`
проектно). Контракты использования — в репо: гейты этого файла, файл сессии и
[docs/AGENT-OPERATIONS.md](docs/AGENT-OPERATIONS.md). Если определений в окружении
нет — гейты заполняются обоснованным N/A с причиной; механика проверок не ломается.

If baseline verification is failing, repair that first — do not add new scope on a broken baseline.

## Working Rules

- **One feature at a time**: pick exactly one unfinished feature from `feature_list.json` (WIP=1 — only one feature may have `state: active` at a time)
- **Verification required**: run verification commands before claiming any work done
- **Update artifacts**: before ending session, update `progress.md` and `feature_list.json`
- **Stay in scope**: do not modify files unrelated to the current feature
- **Принципы кода**: SOLID/DRY/KISS — разумно, не в ущерб простоте и здравому смыслу (ясность важнее модности паттернов; преждевременная абстракция — не лучше дубля). Магические цифры и литералы в логике — именованные константы или значения конфига с комментарием «почему такое значение»; пороги, таймауты, лимиты, повторяющиеся литералы (ключи, URL, имена событий) — обязательно. why: код правится после того, как контекст сессии забыт, — имя и комментарий несут смысл, голое число нет; литерал в двух местах разъедется при правке.
- **Leave clean state**: the repo must remain restartable — next session runs `./init.sh` immediately
- **Гигиена контекста**: расход лимита токенов ≈ (шаги × размер контекста) — каждый шаг агентного цикла переотправляет всю историю чата. Правила: один чат = одна волна (продолжение — по правилу Startup Workflow); правки батчами (непересекающиеся Edit'ы одного файла и правки разных файлов — одним сообщением), независимые read-only вызовы — одним блоком; целевые чтения (grep перед чтением, offset/limit) вместо целых файлов, не перечитывать файл после Edit; длинный вывод команд усекать (`pytest -q`, `> log 2>&1 && tail -n 20`); диспетчеризация сабагентов — пути+вопрос, итог ≤10 строк. why: микрошаг на хвосте марафон-чата стоит как размер контекста; полный объём и шаблоны — [docs/AGENT-OPERATIONS.md](docs/AGENT-OPERATIONS.md)

## Branch Hygiene (optional)

Опциональная PR-модель — по умолчанию НЕ активна (репозиторий может жить на одной
ветке). Если принята: граф веток (main/dev, milestone-ветки вех, промежуточные
ветки), правило придержки журнальных пушей и детали —
[docs/AGENT-OPERATIONS.md](docs/AGENT-OPERATIONS.md) § Branch Hygiene; локальные
гварды `.githooks/pre-commit`/`pre-push` подключаются идемпотентно в `init.sh`
(`core.hooksPath`) — каталог `.githooks` есть, модель активна; нет — не активна.

## Constraints

<!-- ЗАПОЛНИТЬ: жёсткие запреты и ограничения вашего проекта.
     Формат: правило + "why:" — причина правила (почему оно существует). -->

- MUST NOT commit secrets, tokens, or credentials. why: security.
- MUST NOT force-push to protected branches. why: git history is the system of record.
- MUST NOT set `state: passing` directly in `feature_list.json` — run `make verify-feature F=<id>`. why: passing requires verification evidence.
- MUST NOT писать код стартованной сессии (статус шапки «◐ в работе») с незаполненным ARCH-GATE: canon-check субагента `architect` (✅ verdict) или обоснованный N/A — до первого код-коммита; находки — закрыты или явно решены (rulings). Гвард (`scripts/guard-subagents.sh --phase start`) держит `make check` красным до заполнения. why: архитектурные ошибки на порядок дешевле на этапе плана; «задним числом» canon-check вырождается в формальность.
- Update docs in the same commit as the code change — no stale documentation. why: docs rot fast.
- Commits are atomic: one logical operation per commit; the repo is in a consistent state after every commit. why: clean rollback.

## Required Artifacts

- `feature_list.json` — feature state tracker (source of truth)
- `progress.md` — session continuity log (уникальные секции; история — git и файлы сессий)
- `DECISIONS.md` — decision log (decision + context + alternatives)
- `init.sh` — standard startup and verification path
- `session-handoff.md` — cross-session handoff (fill for large sessions)
- `docs/AGENT-OPERATIONS.md` — полный операционный объём ритуалов (граф веток, чеклист End of Session, гигиена контекста, шаблоны диспетчеризации)
- `docs/ARCHITECTURE.md`, `docs/PRODUCT.md`, `docs/quality-document.md` — topic docs
- `docs/adr/` — architecture decision records (реестр ключевых решений + [шаблон](docs/adr/ADR-TEMPLATE.md))
- `docs/api/openapi.yaml` — API contract (spec-first), `docs/diagrams/er-data-model.md` — canonical data model
- `solution/` — план-сессий многосессионных проектов: индекс (`solution/sessions.md`), канон ([solution/sessions/S00_session.md](solution/sessions/S00_session.md)), журнал противоречий (`solution/FIXES.md`), беклоги (`solution/backlog/`); жизненный цикл — `solution/README.md`, механика закрытия — `make close-session` + [docs/AGENT-OPERATIONS.md](docs/AGENT-OPERATIONS.md)

## Feature State Rules

`feature_list.json` is the single source of truth. State machine:

`not_started` → `active` → `passing`

- Skipping states is not allowed.
- Never set `state: passing` directly — run `make verify-feature F=<id>` (or `bash scripts/verify-feature.sh <id>`); the script runs the feature's verification command and records evidence.
- A feature should be completable in one session; a large feature may span several sessions: exactly one final session closes it via `make verify-feature F=<id>`, intermediate sessions leave it `active` with a documented continuation (clean-check allowlist) and record progress in `progress.md`
- Record evidence (command and output) in `feature_list.json` and the session file report («Отчёт по сессии»).

## Definition of Done

A feature is done only when runtime evidence passes — not when code is written. Three layers:

1. **Layer 1 — syntax/static**: build, compile, lint, type-check
2. **Layer 2 — runtime behavior**: tests and the feature's `verification` command from `feature_list.json`
3. **Layer 3 — system confirmation**: end-to-end run / manual check

Do not proceed to the next layer if the previous one fails. Done checklist:

- [ ] Target behavior implemented
- [ ] Required verification actually ran (tests / lint / type-check)
- [ ] Code review by the `code-reviewer` subagent passed — Critical/Important findings fixed or parked with a ruling; каждый Critical закрывается регрессионным тестом (падает на до-фиксовом коде и остаётся в наборе)
- [ ] Evidence recorded in `feature_list.json` and the session file report
- [ ] Repository remains restartable from the standard startup path (`./init.sh`)
- [ ] App reaches ready state, side effects are correct, no debug artifacts remain

Layer 3 (e2e) is required when changes cross component or domain boundaries.

## Verification Commands

```bash
# Full verification (recommended) — exits 0 when the repo is consistent
make check          # runs ./init.sh (stack auto-detection)
./init.sh           # direct path
```

<!-- ЗАПОЛНИТЬ: впишите реальные команды верификации вашего проекта,
     например: mvn test / ./gradlew check / npm test / pytest. -->
Required checks:

- Tests: `./init.sh` (auto-detects stack: Maven, Gradle, npm, Python, Go, Rust, .NET)
- Build/static: `./init.sh`
- Гейты сессий: `./init.sh` включает `scripts/guard-subagents.sh --phase start` (ARCH-GATE стартованной сессии до кода) и self-tests гейтов/ритуальных скриптов (`scripts/tests/`) — контур верифицирует сам себя
- Контракты импортов слоёв (опционально, import-linter): при наличии конфига (`.importlinter` или `[tool.importlinter]`) — `lint-imports` входит в `./init.sh`; нарушение границы слоёв роняет `make check` так же, как lint

The repo is in a consistent state when `make check` exits 0.

## Architecture Boundaries

<!-- ЗАПОЛНИТЬ: опишите модель слоёв/компонентов и допустимые зависимости между ними. -->

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). Constraint violations are reported with what/why/fix. Every new error category caught in code review is promoted into a rule in `.harness/arch-rules.json` (optional; create when the project grows).

## Tools & Permissions

<!-- ЗАПОЛНИТЬ: какие инструменты/MCP/интеграции доступны агенту и их границы. -->

- File edits: allowed inside project scope only
- Shell: read/debug commands freely; destructive commands require explicit user approval
- MCP/integrations: document here when added

## Observability

- Before each feature, agree on scope via a sprint contract: [templates/sprint-contract.md](templates/sprint-contract.md)
- Record verification runtime signals (command and output) in `feature_list.json` (evidence) and the session file report («Отчёт по сессии»)
- Score completed work against [templates/evaluator-rubric.md](templates/evaluator-rubric.md) — every dimension must reach B or above

## End of Session

Before ending a session (session end / clock-out) — нарратив делает агент, механику делает скрипт:

1. Нарратив: обнови `progress.md` (Current State, Notes for Next Session), `feature_list.json` (state + evidence: фича-«закрывает» — `make verify-feature F=<id>`; промежуточная — фича остаётся `active` с allowlist), `docs/quality-document.md`, отчёт в файле сессии («Отчёт по сессии» + строка REVIEW-GATE: вердикт ревью + диапазон `BASE7..HEAD7`). Диспетчеризация `code-reviewer` — после зелёного `make check` по диапазону (BASE = merge-base с `main` или последний отревьюенный коммит); каждый Critical закрывается регрессионным тестом, Minor → `solution/backlog/`; отчёт ревью — по формату из определения агента ([templates/agents/code-reviewer.md](templates/agents/code-reviewer.md), § «Формат отчёта»)
2. Риски/блокеры → `progress.md` и `DECISIONS.md`; вне скоупа → `solution/backlog/` (BL-NN files)
3. Механика: запусти `make close-session S=<ID> MSG=<файл-сообщение-коммита>` — скрипт проверит гейты, отчёт, фичи и чистоту дерева вне allowlist (весь КОД закоммичен до запуска; грязь = отказ), перевернёт статус шапки `◐ → ✅ дата`, обновит строку реестра и «Текущее состояние» (одна строка), прогонит clean-state protocol + `make archive` и закоммитит из MSG-файла
4. Leave the repo clean and restartable: next session runs `./init.sh` immediately

If running low on context, do not rush to finish — stop, update `progress.md`, and commit a clean checkpoint. Полный чеклист закрытия и детали: [docs/AGENT-OPERATIONS.md](docs/AGENT-OPERATIONS.md).

Cleanup is dual-mode: immediate cleanup after every session + periodic (weekly) full sweep for structural drift.

## Escalation

- **Architecture decisions**: consult `docs/ARCHITECTURE.md` and the ADR index (`docs/adr/`); for complex trade-off decisions dispatch the `architect` subagent (`consult` mode: options + tradeoffs + recommendation, token-compact dispatch); significant decisions get a new ADR, otherwise ask the user
- **Data/API changes**: sync `docs/diagrams/er-data-model.md` and `docs/api/openapi.yaml` in the same commit as the migration/code
- **Unclear requirements**: check `docs/PRODUCT.md`, otherwise ask the user
- **Repeated test failures**: update `progress.md`, flag for human review
- **Scope ambiguity**: re-read the feature's definition of done in `feature_list.json`
