# Decision Log (DECISIONS.md)

<!-- ЗАПОЛНЯЕТСЯ ПО ХОДУ РАБОТЫ: журнал значимых решений (архитектура,
     зависимости, процессы). Правило из AGENTS.md: кросс-сессионные знания
     живут в трекаемых файлах, а не в контексте чата. Одна запись — одно решение.
     Архитектурно значимые решения (выбор технологий, модель данных, границы
     сервисов) оформляются полноценным ADR — см. docs/adr/README.md, — а здесь
     остаётся оперативный журнал сессий. -->

## D-001: Перенести в шаблон механику субагент-гейтов, ритуалов сессий и диспетчеризации из проекта HW

- Date: 2026-11-28
- Status: accepted <!-- accepted | superseded by D-XXX | rejected -->
- Decision: Перенести из обкатанного проекта HW (Text-to-SQL, репозиторий `otus ai agents/HW`) в шаблон: guard-subagents.sh (двухфазный ARCH-GATE/REVIEW-GATE) + self-tests, new-session/close-session/archive.sh + self-test, гейт в verify-feature, старт-гейт и условный import-linter в init.sh, docs/AGENT-OPERATIONS.md (полный операционный объём: гигиена контекста, шаблоны диспетчера/исполнителя, чеклист закрытия, Branch Hygiene как опциональный раздел), 4-секционный progress.md, новую модель закрытия беклога (правка статуса + make archive), .githooks как опциональную PR-модель. Сами определения субагентов НЕ копировать — в репо только контракты их использования; ссылки на `~/.zcode/agents/` (вне репо).
- Context: В HW механика обкатана 40+ сессиями с ревью-контуром (self-tests, fail-closed pre-flight, регрессии ревью); в шаблоне ритуалы были описательными, без механического принуждения. Цель — шаблон, который начинает проект сразу с неизбежных гейтов, а не с «просьб к агенту».
- Alternatives considered: копировать субагентов в шаблон (отвергнуто владельцем: определения — персональный уровень); перенести CI-workflow и стек uv/docker (отвергнуто: проектно-специфично, шаблон стек-агностичен); перенести .zcode/skills (вне скоупа этой волны).
- Consequences: AGENTS.md — свёртка, полный объём правил — только в docs/AGENT-OPERATIONS.md (приоритет у AGENTS.md); progress.md — 4 уникальные секции (дубли файлов сессий/git/feature_list упразднены); плейсхолдеры гейтов каноничны в двух местах (guard-константы + TEMPLATE_session.md) — менять только парой; скрипты вербатим-копии HW — их комментарии ссылаются на историю ревью HW как provenance, строки ошибок не менять (self-tests сверяют вывод); example-строка реестра `| S01 |` и placeholder «- Последняя ✅:» выровнены под якоря new-session/close-session.

## D-002: Расширить audit-harness.sh проверками механики сессий и семантики state-данных (все — RECOMMENDED)

- Date: 2026-11-28
- Status: accepted
- Decision: Добавить в audit-harness.sh: подсистемы 6–8 (гейты субагентов, ритуалы сессий, гигиена контекста/диспетчеризация — контракты перенесённой механики, без которых аудит её не видит), семантические проверки feature_list.json (валидные значения state, уникальные id), WIP=1 в данных, LF-проверки (.gitattributes + рабочее дерево), флаги --json/--quiet/--run-selftests/--help и стабильные ID проверок (S6-01, L07-04…). Все новые проверки — RECOMMENDED.
- Context: Аудит проверял только пять подсистем курса и L03–L12; перенесённая из HW механика (D-001) была для него невидимой. Единственные содержательные проверки — «поле присутствует», значения не валидируются (опечатка "passed" ломает state machine молча).
- Alternatives considered: делать новые проверки CRITICAL (отвергнуто: exit-код аудита для произвольных репозиториев затвердел бы на опциональной механике); jq для --json (отвергнуто: ноль зависимостей — JSON собирается printf'ом, строки эскейпятся json_escape).
- Consequences: exit-код аудита меняется только по CRITICAL (семантика прежняя); ID позиционные — вставка проверки сдвигает ID последующих (см. progress.md Notes); --run-selftests исполняет код проверяемого репо (opt-in, на exit-код не влияет).

<!-- Пример:
## D-002: Use Gradle as the single build tool
- Date: 2026-01-15
- Status: accepted
- Decision: All verification goes through ./gradlew; Maven is removed.
- Context: Two build systems drifted and ./init.sh was flaky.
- Alternatives considered: Keeping both (rejected: doubles verification cost).
- Consequences: ./init.sh uses ./gradlew test; docs must not mention mvn.
-->
