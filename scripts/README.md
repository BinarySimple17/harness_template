# Скрипты проверки harness — как запускать

Три вида проверок: **аудит структуры** (bash), **оценка подсистем** (Node.js) и **рабочие гейты** (guard-subagents, verify-feature, clean-state-check, new-session/close-session/archive). Все команды выполняются **из корня этой папки** (путь с пробелами — не проблема, если брать в кавычки).

Требования:

- Bash: Git Bash (есть на Windows), WSL, Linux, macOS.
- Node.js ≥ 18 — только для `validate-harness.mjs`, `verify-feature.sh`, `new-session.sh`, `close-session.sh` и `archive.sh` (разбор JSON / текстовые мутации без sed-экранирования). В этой системе установлен Node v24.

## 1. audit-harness.sh — аудит harness-структуры (bash, без зависимостей)

```bash
bash scripts/audit-harness.sh .                        # полный отчёт
bash scripts/audit-harness.sh /path/to/project         # другой репозиторий
bash scripts/audit-harness.sh . --quiet                # только FAIL/WARN + «What to fix»
bash scripts/audit-harness.sh . --json                 # машиночитаемый отчёт (для CI)
bash scripts/audit-harness.sh . --run-selftests        # + прогон scripts/tests/ этого репо
```

- Что проверяет: пять подсистем из курса (инструкции, tools, environment, state, feedback) + уроки L03–L12, а также перенесённая из обкатанного проекта механика сессий — **подсистема 6** (гейты субагентов: guard-subagents.sh, строки гейтов в шаблоне сессии, ритуал ARCH-GATE в AGENTS.md, self-test гейта), **подсистема 7** (ритуалы сессий: скрипты и make-цели new-session/close-session/archive, реестр + S00, fail-closed pre-flight, self-tests в init.sh), **подсистема 8** (гигиена контекста и диспетчеризация). Плюс семантика данных: валидные значения `state` и уникальность `id` в feature_list.json, WIP=1 в данных (не только в доках), LF-концы строк скриптов и `.gitattributes`.
- Вывод: проверки `[PASS]/[FAIL]/[WARN]` с пометками `[CRITICAL]` (обязательные) и `[RECOMMENDED]` (best practice); **у каждой проверки стабильный ID** (`S1-01`, `S6-02`, `L07-04`…) — на него ссылаются из беклогов и фикс-листов; затем Summary и блок «What to fix» с конкретными исправлениями.
- `--json`: JSON-документ с `summary` и массивом `checks` (id/level/status/description/fix), без цветов и прозы; `--run-selftests` добавляет массив `selftests`. Валидация: `bash scripts/audit-harness.sh . --json | node -e '…JSON.parse…'`.
- `--run-selftests`: исполняет `scripts/tests/test-*.sh` самого репозитория и печатает результат (хвост вывода при отказе). Результат НЕ влияет на exit-код — аудит остаётся анализом структуры; красный self-test — сигнал, а не гейт.
- Коды выхода: `0` — все CRITICAL зелёные, `1` — есть проваленные CRITICAL.
- Вариант без скачивания (для любого репозитория):

```bash
curl -fsSL https://raw.githubusercontent.com/walkinglabs/learn-harness-engineering/main/tools/audit-harness.sh | bash -s -- /path/to/project
```

## 2. validate-harness.mjs — оценка 5 подсистем от 0 до 100 (Node.js)

```bash
node scripts/validate-harness.mjs .
```

- Флаги:
  - `--json` — результат в JSON;
  - `--html report.html` — сохранить HTML-отчёт;
  - `--min-score N` — порог (по умолчанию 70), влияет на код выхода.
- Как читать: `Overall: N/100`, узкое место (`bottleneck`) и по каждой подсистеме `score/5` со списком `PASS/FAIL`. Каждая подсистема = 5 проверок (инструкции, state, verification, scope, lifecycle).
- Коды выхода: `0` — Overall ≥ порога, `1` — ниже.

## 3. guard-subagents.sh — механический гейт субагентов (architect / code-reviewer)

Двухфазный гейт раздела «Гейты субагентов» в файлах сессий; каждая строка гейта — `✅ + evidence` либо `N/A — причина`; пустые/шаблонные строки = FAIL (гейт нельзя пропустить незаметно).

```bash
bash scripts/guard-subagents.sh --phase start            # старт-гейт (внутри ./init.sh / make check / make session-start)
bash scripts/guard-subagents.sh                          # гейт закрытия (автоопределение; make clean-check / session-end)
bash scripts/guard-subagents.sh path/to/X_session.md     # явный файл сессии — жёсткая проверка (end)
bash scripts/guard-subagents.sh "" feat-002              # сессия, ведущая фичу feat-002 (end, strict)
```

- **ARCH-GATE** (start-фаза): кусает только СТАРТОВАННУЮ (◐) сессию — `make check` красный, пока строка не получит `✅ verdict` canon-check'а `architect` или обоснованный `N/A`; «N/A — сессия не начата» у ◐ не проходит; запланированные («[ ] не начата») скипаются; закрытые (✅) в корне — напоминание про `make archive`. Самовосстановление: недостающий раздел/строки-чекбоксы дозаполняются (`[FIX]`, идемпотентно).
- **REVIEW-GATE** (end-фаза): ревью `code-reviewer` по факту закрытия — evidence обязан содержать SHA диапазона (`BASE7..HEAD7`).
- Строгий режим: вызов с feature-id (из `verify-feature.sh`) привязывает гейт к сессии-«закрывает feat-XXX»; «сессия не начата» там тоже невалидна.
- Коды выхода: `0` — учтено (нет стартованных сессий в start-фазе — WARN, не блокер), `1` — гейт пропущен/не заполнен, `2` — некорректный вызов.

## 4. Рабочие гейты (используются в повседневной работе)

```bash
bash scripts/verify-feature.sh feat-001   # гейт фичи: state=active → гейты субагентов → верификация → passing + evidence
bash scripts/clean-state-check.sh         # чистое состояние перед коммитом (или: make clean-check)
bash scripts/clean-state-check.sh . feat-002   # многосессионная фича: feat-002 сознательно остаётся active (продолжение запланировано)
make check                                # полная верификация (вызывает ./init.sh)
make vcr                                  # VCR = passing / активированные (цель 1.0)
```

## 5. new-session.sh — механическая часть планирования сессии

```bash
make new-session S=S01 TITLE="название" F=feat-001              # закрывает (дефолт)
make new-session S=S02 TITLE="..." F=feat-001 ROLE=продолжает
make new-session S=S03 TITLE="..." FLAGS=--dry-run              # план без записи файлов
```

- Делает: копию `TEMPLATE_session.md` → `solution/sessions/<S>_session.md` (шапка: заголовок, «Фичи» из `feature_list.json` по имени, «Роль по фиче») + строку в таблицу `solution/sessions.md` (вставка после последней `| S… |`-строки). Нарратив (предусловия/задачи с самопроверками/ловушки) заполняет агент.
- Валидация: S (латиница/цифры/дефис/подчёркивание), TITLE ≤ 80 символов без `|`/переводов строк, ROLE = `закрывает|продолжает`, несуществующая фича = отказ.
- Коды выхода: `0` — создано, `1` — валидация не прошла, `2` — некорректный вызов.

## 6. close-session.sh — механический хвост End of Session

```bash
make close-session S=S01 MSG=close-msg.txt SUMMARY="feat-001 → passing" FLAGS=--push
make close-session S=S01 MSG=close-msg.txt FLAGS=--dry-run    # pre-flight + план, без мутаций
```

- Pre-flight (fail-closed, ВСЕ проверки до первой мутации): статус ◐; каноничная «Роль по фиче:»; консистентность `feature_list.json` с ролью; обе строки гейтов (guard, end-фаза); отчёт «Отчёт по сессии» не заглушка; MSG-файл непуст; дерево чистое вне allowlist коммита (`solution/`, `progress.md`, `feature_list.json`, `DECISIONS.md`, `docs/quality-document.md` + MSG); clean-state protocol.
- Мутации: шапка ◐ → `✅ дата`; ячейка реестра → ✅; «Текущее состояние» → одна строка; `make archive`; `git add` по allowlist; `git commit -F MSG`; `--push` — опционально.
- Восстановление при сбое после мутаций — `docs/AGENT-OPERATIONS.md` («Восстановление при сбое»).
- Коды выхода: `0` — закрыта, `1` — проверка не прошла, `2` — некорректный вызов.

## 7. archive.sh — перенос закрытых сессий и беклогов в archive/

```bash
make archive     # или bash scripts/archive.sh
```

- Сессия закрыта, если в шапке (первые 20 строк) «Статус:» содержит ✅ → перенос в `solution/sessions/archive/` (S00 и TEMPLATE не переносятся никогда).
- Беклог закрыт, если в шапке «Статус:» содержит «закрыт» → перенос в `solution/backlog/archive/`; HTML-комментарии в строке статуса срезаются перед проверкой (легенда не должна архивировать открытую запись).
- Анти-раздувание: раздел «Текущее состояние» в `solution/sessions.md` приводится к ОДНОЙ строке статуса последней закрытой сессии.
- Идемпотентен; повторный запуск ничего не ломает. Требуется node.

## 8. Self-tests — контур верифицирует сам себя (внутри ./init.sh)

```bash
bash scripts/tests/test-guard-subagents.sh    # фикстурные прогонки обеих фаз гейта (SESSIONS_DIR-override)
bash scripts/tests/test-ritual-scripts.sh     # 20 assert'ов new-session/close-session в worktree-песочнице
```

- Self-tests запускаются на каждом `./init.sh` (после стек-шагов) — они защищают гейты и ритуалы от регрессий.
- `test-ritual-scripts.sh` создаёт одноразовый `git worktree` в mktemp-каталоге: мутации git-состояния — только в песочнице; скрипты и Makefile копируются из ИСХОДНОГО дерева (текущий код, не последний коммит). Сентинел `RITUAL_SELFTEST` предотвращает рекурсию self-test → close-session → clean-state → init.sh → self-test.
- Отказы диагностируемы: `assert_last_out` сверяет текст ошибки, а не только код выхода.

## Что ожидать на пустом (незаполненном) шаблоне

- `validate-harness.mjs` — высокий балл: все структурные маркеры уже расставлены.
- `audit-harness.sh` — единственный ожидаемый провал CRITICAL: **«Dependency lockfile present»**. Это проверка проекта, а не harness: скрипт ждёт `package-lock.json`, `uv.lock`, `poetry.lock`, `go.sum` и т.п. Она позеленеет, когда в вашем проекте появится lockfile.
- `guard-subagents.sh --phase start` — «стартованных (◐) сессий нет» → WARN, exit 0: рестартуемость сохранена (гейт кусает только при старте сессии).
- `clean-state-check.sh` — один ожидаемый FAIL: «progress.md has been updated» — журнал сессий ещё не заполнялся ни разу. Он станет PASS после первой рабочей сессии, когда в `progress.md` будет вписана реальная дата.
- Self-tests обоих контуров — зелёные на пустом шаблоне (фикстуры создаются во временных каталогах).
- `RECOMMENDED`-замечания — подсказки по опциональным усилениям; добавляйте по мере роста проекта.

## Устранение неполадок

- **`$'\r': command not found`** или «bad interpreter» — файлы сохранены с CRLF. Лечится переводом в LF:

```bash
sed -i 's/\r$//' scripts/*.sh scripts/tests/*.sh init.sh Makefile .githooks/*
```

  (В репозитории это уже сделано; `.gitattributes` не даст проблеме вернуться.)

- **`node: command not found`** — установите Node.js ≥ 18; для `audit-harness.sh` и `guard-subagents.sh` он не нужен.
- **Скрипты не находят файлы** — запускайте из корня этой папки (`cd <путь к harness_template>`), а путь к проверяемому репозиторию передавайте первым аргументом.
- **`make: command not found`** (типично для «голого» Git Bash) — используйте команды напрямую: `bash scripts/verify-feature.sh feat-001`, `bash init.sh`.
- **Права на запуск** — если предпочитаете `./scripts/audit-harness.sh`: один раз выполните `chmod +x scripts/*.sh scripts/tests/*.sh init.sh .githooks/*`.
- **`BLOCKED: прямые коммиты в 'main' запрещены'`** — активна PR-модель (`core.hooksPath` установлен `./init.sh`): работайте в рабочих ветках (`git switch -c feat-0XX-slug` / `harness/<тема>`) или снимите модель (удалите `.githooks/` — раздел Branch Hygiene опционален).
