#!/usr/bin/env bash
# Проверка структурных инвариантов репозитория.
# Проверяет то, что openspec CLI не знает: согласованность версий контрактов
# между компетенциями, полноту манифестов, отсутствие компетенций на верхнем уровне.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHANGES="$ROOT/openspec/changes"
SPECS="$ROOT/openspec/specs"
ERR=0

fail() { printf '  FAIL  %s\n' "$1"; ERR=1; }
warn() { printf '  WARN  %s\n' "$1"; }
ok()   { printf '  ok    %s\n' "$1"; }

echo "== Структура верхнего уровня =="
# Компетенция не может быть каталогом верхнего уровня в changes/
for d in analysis backend frontend qa ops data; do
  [ -d "$CHANGES/$d" ] && fail "changes/$d — компетенция на верхнем уровне; см. docs/ANTIPATTERNS.md"
done
[ -f "$ROOT/openspec/config.yaml" ] || fail "нет openspec/config.yaml"
[ -f "$ROOT/openspec/schemas/sdd-multi/schema.yaml" ] || fail "нет schema.yaml"
[ "$ERR" -eq 0 ] && ok "верхний уровень"

echo "== Изменения =="
shopt -s nullglob
for dir in "$CHANGES"/*/; do
  id="$(basename "$dir")"
  [ "$id" = "archive" ] && continue

  [[ "$id" =~ ^[0-9]{4}-[0-9]{2}-.+ ]] || fail "$id: имя не по формату YYYY-MM-slug"

  man="$dir/change.yaml"
  if [ ! -f "$man" ]; then
    fail "$id: нет change.yaml"
    continue
  fi

  grep -q '^status:' "$man" || fail "$id: в change.yaml нет status"
  grep -q '^capabilities:' "$man" || fail "$id: в change.yaml нет capabilities"
  [ -f "$dir/proposal.md" ] || fail "$id: нет proposal.md"

  # not_involved без причины — молчаливый пропуск компетенции
  if grep -q 'status: not_involved' "$man" && ! grep -q 'reason:' "$man"; then
    fail "$id: есть not_involved без reason"
  fi

  # Согласованность версии контракта между бэкендом и фронтендом
  bv="$(grep -ohE '[A-Za-z0-9._/-]+\.yaml@[0-9]+\.[0-9]+\.[0-9]+' "$dir/backend/spec.md" 2>/dev/null | sort -u)"
  fv="$(grep -ohE '[A-Za-z0-9._/-]+\.yaml@[0-9]+\.[0-9]+\.[0-9]+' "$dir/frontend/spec.md" 2>/dev/null | sort -u)"
  if [ -n "$bv" ] && [ -n "$fv" ] && [ "$bv" != "$fv" ]; then
    fail "$id: расхождение версий контракта — backend [$bv] vs frontend [$fv]"
  fi
  if [ -f "$dir/backend/spec.md" ] && [ -z "$bv" ]; then
    warn "$id: backend/spec.md без ссылки на версию контракта"
  fi
  if [ -f "$dir/frontend/spec.md" ] && [ -z "$fv" ]; then
    warn "$id: frontend/spec.md без ссылки на версию контракта"
  fi

  # Задачи завершения обязательны — иначе мастер-спека не обновится
  if [ -f "$dir/tasks.md" ] && ! grep -q 'Z-1' "$dir/tasks.md"; then
    fail "$id: в tasks.md нет задач завершения (Z-*)"
  fi

  # Незакрытые заглушки шаблонов
  if grep -rqlE '<ЗАПОЛНИТЬ|<название фичи>|TBD' "$dir" 2>/dev/null; then
    warn "$id: остались незаполненные места шаблона"
  fi

  # Зависшее изменение
  age_src="$dir/proposal.md"
  if [ -f "$age_src" ]; then
    days=$(( ( $(date +%s) - $(date -r "$age_src" +%s) ) / 86400 ))
    [ "$days" -gt 120 ] && warn "$id: без изменений $days дней — проверьте статус"
  fi
done

echo "== Мастер-спека =="
for dir in "$SPECS"/*/; do
  [ -d "$dir" ] || continue
  cap="$(basename "$dir")"
  if [ -d "$dir" ] && [ -z "$(find "$dir" -name capability.yaml -print -quit)" ]; then
    # вложенный уровень <область>/<возможность>
    for sub in "$dir"*/; do
      [ -d "$sub" ] || continue
      [ -f "$sub/capability.yaml" ] || fail "specs/$cap/$(basename "$sub"): нет capability.yaml"
    done
  fi
done
# Прошлое время в мастер-спеке — признак журнала изменений вместо описания состояния.
# Строки-цитаты (> ...) исключаются: сам шаблон фасета перечисляет запрещённые
# формулировки в инструкции, и без этого исключения проверка срабатывает всегда.
hist="$(grep -rniE 'раньше был|ранее был|в версии [0-9]+\.[0-9]+ добавил|будет добавлен' "$SPECS" 2>/dev/null | grep -vE ':[0-9]+:>' || true)"
if [ -n "$hist" ]; then
  warn "мастер-спека содержит формулировки истории; см. docs/ANTIPATTERNS.md"
  printf '%s\n' "$hist" | sed 's/^/          /'
fi

echo "== openspec CLI =="
if command -v openspec >/dev/null 2>&1; then
  openspec validate "$ROOT/openspec/config.yaml" || fail "openspec validate вернул ошибку"
else
  warn "openspec CLI не установлен — проверены только структурные инварианты"
fi

echo
[ "$ERR" -eq 0 ] && echo "Проверка пройдена." || echo "Проверка не пройдена."
exit "$ERR"
