#!/bin/bash
# init.sh — стандартный путь инициализации и верификации harness.
# Запускается агентом в начале сессии (Startup Workflow) и перед claim'ом "done".
# ЗАПОЛНИТЬ: если ваш стек не определится автоматически — впишите свои команды
# в ветку else в конце файла (или замените весь файл на команды вашего проекта).

set -e

echo "=== Harness Initialization ==="

# Git-гигиена (опционально): локальные гварды pre-commit/pre-push (AGENTS.md §
# Branch Hygiene). Идемпотентно: hooksPath указывает на версионированные
# .githooks/; нет каталога .githooks — модель не активна, ничего не делается.
if [ -d .githooks ]; then
  git config core.hooksPath .githooks
  chmod +x .githooks/* 2>/dev/null || true
fi

# Гейт старта сессии (AGENTS.md Startup Workflow, шаг 8): кусает только сессию,
# которую СТАРТУЮТ — маркер: статус шапки «◐ в работе» (запланированные
# «[ ] не начата» скипаются; ✅ в корне — напоминание про make archive). Для
# стартованной: ARCH-GATE до кода — незаполненный/«сессия не начата» = FAIL,
# make check красный до canon-check (✅/N/A). Стартованных нет — WARN, не
# блокер (рестартуемость). Fail-fast: до стек-шагов.
if [ -f scripts/guard-subagents.sh ]; then
  bash scripts/guard-subagents.sh --phase start
fi

if [ -f package.json ]; then
  if [ -f pnpm-lock.yaml ]; then
    PM="pnpm"
  elif [ -f yarn.lock ]; then
    PM="yarn"
  elif [ -f bun.lock ] || [ -f bun.lockb ]; then
    PM="bun"
  else
    PM="npm"
  fi

  echo "=== Installing dependencies with $PM ==="
  if [ "$PM" = "npm" ]; then
    npm install
  else
    "$PM" install
  fi

  node -e "const s=require('./package.json').scripts||{}; process.exit(s.check||s.typecheck||s['type-check']?0:1)" && {
    if node -e "const s=require('./package.json').scripts||{}; process.exit(s.check?0:1)"; then
      [ "$PM" = "npm" ] && npm run check || "$PM" run check
    elif node -e "const s=require('./package.json').scripts||{}; process.exit(s.typecheck?0:1)"; then
      [ "$PM" = "npm" ] && npm run typecheck || "$PM" run typecheck
    else
      [ "$PM" = "npm" ] && npm run type-check || "$PM" run type-check
    fi
  }

  node -e "const s=require('./package.json').scripts||{}; process.exit(s.lint?0:1)" && {
    [ "$PM" = "npm" ] && npm run lint || "$PM" run lint
  }

  node -e "const s=require('./package.json').scripts||{}; process.exit(s.test?0:1)" && {
    [ "$PM" = "npm" ] && npm test || "$PM" test
  }

  node -e "const s=require('./package.json').scripts||{}; process.exit(s.build?0:1)" && {
    [ "$PM" = "npm" ] && npm run build || "$PM" run build
  }
elif [ -f pyproject.toml ] || [ -f requirements.txt ]; then
  echo "=== Running Python verification ==="
  PY="$(command -v python3 || command -v python)"
  # Layer 1 — контракты импортов слоёв (import-linter), если конфиг есть:
  # нарушение границы слоёв роняет make check так же, как lint. Конфига нет —
  # шаг пропускается (шаблон остаётся зелёным до активации проекта).
  if [ -f .importlinter ] || grep -q '\[tool.importlinter\]' pyproject.toml setup.cfg 2>/dev/null; then
    if command -v lint-imports >/dev/null 2>&1; then
      lint-imports
    elif command -v uv >/dev/null 2>&1 && [ -f pyproject.toml ]; then
      uv run lint-imports
    else
      echo "WARN: конфиг import-linter найден, но lint-imports недоступен — шаг пропущен (добавьте import-linter в dev-зависимости)"
    fi
  fi
  # pytest exits 5 when no tests are collected — not a failure for a fresh project.
  "$PY" -m pytest || [ $? -eq 5 ]
  # -x skips virtualenvs/build dirs so the syntax check doesn't compile dependencies.
  "$PY" -m compileall -q -x '(^|/)(\.?venv|env|node_modules|build|dist|__pycache__)(/|$)' .
elif [ -f go.mod ]; then
  echo "=== Running Go verification ==="
  go test ./...
elif [ -f Cargo.toml ]; then
  echo "=== Running Rust verification ==="
  cargo test
elif [ -f pom.xml ]; then
  echo "=== Running Maven verification ==="
  # ЗАПОЛНИТЬ: при необходимости замените на mvn -q test / mvn verify / свой профиль.
  mvn test
elif [ -f build.gradle ] || [ -f build.gradle.kts ]; then
  echo "=== Running Gradle verification ==="
  # ЗАПОЛНИТЬ: при необходимости замените на ./gradlew check / test / build.
  ./gradlew test
elif ls *.csproj *.sln >/dev/null 2>&1; then
  echo "=== Running .NET verification ==="
  dotnet test
else
  echo "No recognized package manifest detected."
  echo "ЗАПОЛНИТЬ: замените этот блок на команды верификации вашего проекта"
  echo "(например: mvn test, ./gradlew check, make -f project.mk test)."
fi

# Self-test гейта субагентов: он — гейт в этой цепочке, поэтому верифицируется
# на каждом прогоне (фикстурные прогонки обеих фаз, scripts/tests/).
if [ -f scripts/tests/test-guard-subagents.sh ]; then
  bash scripts/tests/test-guard-subagents.sh
fi

# Self-test ритуальных скриптов (new-session/close-session): мутации git-состояния
# в песочнице-worktree, см. шапку scripts/tests/test-ritual-scripts.sh.
# Сентинел RITUAL_SELFTEST: self-test запускает close-session с чистым clean-state →
# вложенный init.sh не должен рекурсивно звать этот же self-test.
if [ -f scripts/tests/test-ritual-scripts.sh ]; then
  if [ -n "${RITUAL_SELFTEST:-}" ]; then
    echo "  self-test ritual-scripts: пропущен (RITUAL_SELFTEST — вложенный прогон из self-test)"
  else
    bash scripts/tests/test-ritual-scripts.sh
  fi
fi

echo "=== Verification Complete ==="
echo ""
echo "Next steps:"
echo "1. Read feature_list.json to see current feature state"
echo "2. Pick ONE unfinished feature to work on"
echo "3. Implement only that feature"
echo "4. Re-run verification before claiming done"
