#!/usr/bin/env bash
# scripts/close-session.sh — закрытие сессии solution/ (жизненный цикл: solution/README.md).
#
# Что делает:
#   1. Переносит закрытую сессию solution/sessions/<ID>_session.md → solution/sessions/archive/
#      (в git-репозитории — через git mv, история сохраняется).
#   2. Переносит закрытые беклоги solution/backlog/BL-NN-*.md → solution/backlog/archive/
#      и помечает в них «Статус: закрыт <дата>».
#   3. Переписывает раздел «Текущее состояние» в solution/sessions.md РОВНО одной строкой
#      статуса последней закрытой сессии (анти-раздувание: подробности исполнения — всегда
#      в файле сессии, после закрытия — в archive/), а строку таблицы сессии обновляет:
#      ✅ <дата> + ссылка на archive/.
#
# Использование:
#   bash scripts/close-session.sh 001                    # закрыть сессию 001 (дата — сегодня)
#   bash scripts/close-session.sh 001 BL-3 BL-7          # + закрыть беклоги BL-3 и BL-7
#   bash scripts/close-session.sh 001 --date 2026-11-15  # явная дата закрытия
#   bash scripts/close-session.sh --bl BL-3              # закрыть только беклог(и), без сессии
# Опции: --force — не требовать «Статус: … ✅» в шапке сессии.
#
# Требования: bash (Git Bash/WSL/Linux/macOS); git — опционально.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SES_DIR="$ROOT/solution/sessions"
BK_DIR="$ROOT/solution/backlog"
SESSMD="$ROOT/solution/sessions.md"

usage() {
  cat >&2 <<'EOF'
Usage: bash scripts/close-session.sh <session-id> [BL-NN ...] [--date YYYY-MM-DD] [--force]
       bash scripts/close-session.sh --bl BL-NN [BL-NN ...]
EOF
}

DATE=""
FORCE=0
BL_ONLY=0
ARGS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --date) [ -n "${2:-}" ] || { echo "ERROR: --date требует значение YYYY-MM-DD" >&2; exit 2; }; DATE="$2"; shift 2 ;;
    --date=*) DATE="${1#--date=}"; shift ;;
    --force) FORCE=1; shift ;;
    --bl) BL_ONLY=1; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "ERROR: неизвестная опция $1" >&2; usage; exit 2 ;;
    *) ARGS+=("$1"); shift ;;
  esac
done
[ -n "$DATE" ] || DATE="$(date +%Y-%m-%d)"

# перенос файла с сохранением git-истории, когда файл уже tracked
move_path() { # move_path <src> <dst-dir>
  local src="$1" dstdir="$2"
  if [ -e "$dstdir/$(basename "$src")" ]; then
    echo "ERROR: $dstdir/$(basename "$src") уже существует" >&2
    exit 2
  fi
  mkdir -p "$dstdir"
  local rel_src="${src#$ROOT/}" rel_dst="${dstdir#$ROOT/}/$(basename "$src")"
  if git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
     && git -C "$ROOT" ls-files --error-unmatch "$rel_src" >/dev/null 2>&1; then
    git -C "$ROOT" mv "$rel_src" "$rel_dst"
  else
    mv "$src" "$dstdir/"
  fi
}

ID=""
if [ "$BL_ONLY" -eq 0 ]; then
  ID_RAW="${ARGS[0]:-}"
  [ -n "$ID_RAW" ] || { echo "ERROR: не указан ID сессии" >&2; usage; exit 2; }
  ID="${ID_RAW%_session}"
  [ -d "$SES_DIR" ] || { echo "ERROR: папка $SES_DIR не найдена" >&2; exit 2; }

  SES_FILE="$SES_DIR/${ID}_session.md"
  [ -f "$SES_FILE" ] || SES_FILE="$(find "$SES_DIR" -maxdepth 1 -iname "${ID}_session.md" -print -quit 2>/dev/null || true)"
  [ -n "$SES_FILE" ] && [ -f "$SES_FILE" ] || { echo "ERROR: solution/sessions/${ID}_session.md не найден (уже в archive/?)" >&2; exit 2; }

  BASE="$(basename "$SES_FILE")"
  ID="${BASE%_session.md}"

  # защита: сессия должна быть помечена закрытой в шапке (шаблон: «Статус: [x] ✅ ГГГГ-ММ-ДД»)
  if ! head -10 "$SES_FILE" | grep -q "Статус:.*✅"; then
    if [ "$FORCE" -ne 1 ]; then
      echo "BLOCKED: в шапке $BASE нет «Статус: … ✅» — сессия не помечена закрытой." >&2
      echo "Заполните отчёт и статус сессии, затем запустите снова (или --force)." >&2
      exit 2
    fi
    echo "  WARN: --force — архивируем сессию без пометки «Статус: … ✅»" >&2
  fi
fi

BL=()
if [ "$BL_ONLY" -eq 1 ]; then
  BL=("${ARGS[@]}")
elif [ "${#ARGS[@]}" -gt 1 ]; then
  BL=("${ARGS[@]:1}")
fi

# 1. сессия → solution/sessions/archive/
if [ "$BL_ONLY" -eq 0 ]; then
  move_path "$SES_FILE" "$SES_DIR/archive"
  echo "  сессия: $BASE → solution/sessions/archive/"
fi

# 2. беклоги → solution/backlog/archive/
shopt -s nullglob
for bl in ${BL[@]+"${BL[@]}"}; do
  [ -n "$bl" ] || continue
  matches=( "$BK_DIR/${bl}"-*.md "$BK_DIR/${bl}.md" )
  found=0
  for f in "${matches[@]}"; do
    if [ -f "$f" ]; then found=1; break; fi
  done
  if [ "$found" -eq 0 ]; then
    echo "  WARN: $bl не найден в solution/backlog/ — пропущен" >&2
    continue
  fi
  for f in "${matches[@]}"; do
    [ -f "$f" ] || continue
    sed -i 's/\r$//' "$f" 2>/dev/null || true
    sed -i "s/^- \*\*Статус:\*\* открыт.*/- **Статус:** закрыт $DATE/" "$f" 2>/dev/null || true
    move_path "$f" "$BK_DIR/archive"
    echo "  беклог: $(basename "$f") → solution/backlog/archive/"
  done
done

# 3. «Текущее состояние» в solution/sessions.md — ровно одна строка
if [ "$BL_ONLY" -eq 0 ]; then
  if [ ! -f "$SESSMD" ] || ! grep -q "^## Текущее состояние" "$SESSMD"; then
    echo "  WARN: solution/sessions.md без раздела «Текущее состояние» — переписывание пропущено" >&2
  else
    sed -i 's/\r$//' "$SESSMD"
    grep -qF "| $ID |" "$SESSMD" || echo "  WARN: строка таблицы для $ID не найдена в solution/sessions.md" >&2
    TMP="$(mktemp)"
    awk -v id="$ID" -v date="$DATE" '
      function emit() {
        print ""
        print "> РОВНО одна строка — статус последней закрытой сессии; раздел не раздувается: подробности исполнения — в файле сессии (архив: `solution/sessions/archive/`), план и статусы всех сессий — в таблице ниже."
        print ""
        print "- Последняя закрытая: **" id "** — " date " ✅"
      }
      BEGIN { sec = 0 }
      /^## / {
        if (sec) { sec = 0; emit(); print "" }
        if ($0 ~ /^## Текущее состояние/) { sec = 1; print; next }
        print; next
      }
      sec == 1 { next }
      {
        line = $0
        if (line ~ ("^\\| " id " \\|")) {
          gsub("sessions/" id "_session\\.md", "sessions/archive/" id "_session.md", line)
          sub("\\|[^|]*\\|$", "| ✅ " date " |", line)
        }
        print line
      }
      END { if (sec) emit() }
    ' "$SESSMD" > "$TMP"
    mv "$TMP" "$SESSMD"
    echo "  sessions.md: «Текущее состояние» → одна строка ($ID — $DATE); строка таблицы обновлена"
  fi
fi

echo ""
if [ "$BL_ONLY" -eq 1 ]; then
  echo "=== Backlog closed ($DATE) ==="
else
  echo "=== Session closed: $ID — $DATE ==="
  echo "Напоминание (End of Session — AGENTS.md): progress.md обновлён; фичи закрыты"
  echo "(make verify-feature F=<id>) или переданы (clean-check allowlist); коммит зафиксирован."
fi
