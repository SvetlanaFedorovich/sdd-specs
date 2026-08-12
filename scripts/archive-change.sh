#!/usr/bin/env bash
# Архивация изменения: bash scripts/archive-change.sh 2026-08-mfa-login
# Не архивирует, пока мастер-спека не обновлена — иначе знание теряется
# вместе с уходом change в архив.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ID="${1:-}"
[ -n "$ID" ] || { echo "Использование: $0 <change-id>" >&2; exit 1; }

DIR="$ROOT/openspec/changes/$ID"
MAN="$DIR/change.yaml"
[ -d "$DIR" ] || { echo "Ошибка: нет изменения $ID" >&2; exit 1; }
[ -f "$MAN" ] || { echo "Ошибка: нет change.yaml" >&2; exit 1; }

BLOCK=0

# Все участники завершили работу
if grep -qE 'status: (in_progress|blocked)' "$MAN"; then
  echo "Блокировка: есть участники в статусе in_progress или blocked:"
  grep -B2 -E 'status: (in_progress|blocked)' "$MAN" | grep 'competency:' || true
  BLOCK=1
fi

# Мастер-спека обновлена — главное условие
if ! grep -q 'master_spec_updated: true' "$MAN"; then
  echo "Блокировка: master_spec_updated не true."
  echo "  Перенесите дельты в openspec/specs/<capability>/ (в настоящем времени),"
  echo "  обновите capability.yaml (версии контрактов, change_log, last_reviewed),"
  echo "  затем поставьте master_spec_updated: true."
  BLOCK=1
fi

# Незакрытые задачи завершения
if [ -f "$DIR/tasks.md" ] && grep -qE '^\s*-\s*\[ \]\s*\*\*Z-' "$DIR/tasks.md"; then
  echo "Блокировка: остались незакрытые задачи завершения:"
  grep -E '^\s*-\s*\[ \]\s*\*\*Z-' "$DIR/tasks.md"
  BLOCK=1
fi

[ "$BLOCK" -eq 0 ] || { echo; echo "Архивация отменена."; exit 1; }

mkdir -p "$ROOT/openspec/changes/archive"
TODAY="$(date +%F)"
sed -i.bak "s|^\(\s*\)date: null|\1date: $TODAY|" "$MAN" && rm -f "$MAN.bak"
sed -i.bak "s|^status: .*|status: shipped|" "$MAN" && rm -f "$MAN.bak"

git mv "$DIR" "$ROOT/openspec/changes/archive/$ID" 2>/dev/null \
  || mv "$DIR" "$ROOT/openspec/changes/archive/$ID"

echo "Архивировано: openspec/changes/archive/$ID"
echo "Не забудьте: удаление фичефлага и снятие депрекированных полей контракта."
