# Makefile — все операции репозитория одной командой (см. AGENTS.md).
# ЗАПОЛНИТЬ: в таргетах dev/verify-feature/e2e впишите команды вашего проекта.
# Требуется make (в Git Bash может отсутствовать — тогда используйте команды напрямую).

SHELL := /bin/bash

.PHONY: setup dev check test verify-feature vcr archive new-session close-session session-start session-end clean-check

# Полная установка + верификация с чистого состояния
# (в Makefile — через `bash init.sh`: на Windows make гоняет рецепты через
# cmd.exe, который не исполняет ./init.sh напрямую)
setup:
	bash init.sh

# Локальный запуск dev-сервера
dev:
	@echo "ЗАПОЛНИТЬ: команда локального запуска (например: mvn spring-boot:run / npm run dev)"

# Полная верификация (единый критерий консистентности репозитория)
check:
	bash init.sh

# Только тесты
test:
	./init.sh

# Верификация одной фичи с записью evidence: make verify-feature F=feat-001
verify-feature:
	bash scripts/verify-feature.sh $(F)

# VCR — доля passing среди активированных фич (WIP=1 → VCR должен быть 1.0)
vcr:
	node -e "const f=require('./feature_list.json').features||[];const a=f.filter(function(x){return x.state==='active'}).length;const p=f.filter(function(x){return x.state==='passing'}).length;const t=a+p;console.log(t===0?'VCR: no activated features yet - OK to activate the first':'VCR = '+p+'/'+t+' = '+(p/t).toFixed(2));"

# --- Harness: механика жизненного цикла сессий (solution/README.md) ---

# Перенос закрытых сессий и беклогов в solution/*/archive/ + анти-раздувание
# «Текущего состояния» в sessions.md (см. scripts/archive.sh)
archive:
	bash scripts/archive.sh

# Механическая часть планирования сессии: копия шаблона + строка реестра;
# нарратив (предусловия/задачи/ловушки) — за агентом (AGENTS.md Startup шаг 4)
#   make new-session S=S01 TITLE="..." F=feat-001 [ROLE=продолжает] [FLAGS=--dry-run]
new-session:
	bash scripts/new-session.sh S="$(S)" TITLE="$(TITLE)" F="$(F)" ROLE="$(ROLE)" $(FLAGS)

# Механический хвост End of Session: гейты/отчёт/фичи → статус ✅ → реестр →
# «Текущее состояние» → archive → clean-state → commit -F MSG (docs/AGENT-OPERATIONS.md)
#   make close-session S=S01 MSG=close-msg.txt [SUMMARY="..."] [FLAGS=--push|--dry-run]
close-session:
	bash scripts/close-session.sh S="$(S)" MSG="$(MSG)" SUMMARY="$(SUMMARY)" $(FLAGS)

# Ритуалы начала/конца сессии (см. AGENTS.md: Startup Workflow / End of Session)
session-start:
	@echo "Clock-in: 1) pwd  2) прочитать AGENTS.md  3) создать файл сессии: make new-session S=<ID> TITLE=\"...\" F=<feat-XXX> (механика; нарратив — за агентом) и перевести шапку стартуемой сессии в «◐ в работе» — старт-гейт кусает только её  4) прочитать progress.md  5) выбрать ОДНУ фичу из feature_list.json  6) запустить make check"
	bash scripts/guard-subagents.sh --phase start

session-end:
	bash scripts/guard-subagents.sh
	bash scripts/clean-state-check.sh .

# Протокол чистого состояния перед коммитом; многосессионная фича:
#   bash scripts/clean-state-check.sh . feat-0XX  (фича сознательно остаётся active до финальной сессии)
clean-check:
	bash scripts/guard-subagents.sh
	bash scripts/clean-state-check.sh .
