#!/usr/bin/env bash
# Заведение нового изменения: bash scripts/new-change.sh 2026-08-mfa-login
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TPL="$ROOT/openspec/schemas/sdd-multi/templates"

ID="${1:-}"
if [ -z "$ID" ]; then
  echo "Использование: $0 <YYYY-MM-slug>" >&2
  exit 1
fi
if ! [[ "$ID" =~ ^[0-9]{4}-[0-9]{2}-.+ ]]; then
  echo "Ошибка: имя должно быть в формате YYYY-MM-slug, например 2026-08-mfa-login" >&2
  exit 1
fi

DIR="$ROOT/openspec/changes/$ID"
if [ -e "$DIR" ]; then
  echo "Ошибка: $ID уже существует" >&2
  exit 1
fi

mkdir -p "$DIR"/{analysis,contracts,backend,frontend,qa,ops}

cp "$TPL/change.yaml"          "$DIR/change.yaml"
cp "$TPL/proposal.md"          "$DIR/proposal.md"
cp "$TPL/requirements.md"      "$DIR/analysis/requirements.md"
cp "$TPL/acceptance.md"        "$DIR/analysis/acceptance.md"
cp "$TPL/contract.md"          "$DIR/contracts/README.md"
cp "$TPL/backend-spec.md"      "$DIR/backend/spec.md"
cp "$TPL/backend-design.md"    "$DIR/backend/design.md"
cp "$TPL/frontend-spec.md"     "$DIR/frontend/spec.md"
cp "$TPL/frontend-design.md"   "$DIR/frontend/design.md"
cp "$TPL/test-plan.md"         "$DIR/qa/test-plan.md"
cp "$TPL/ops-spec.md"          "$DIR/ops/spec.md"
cp "$TPL/tasks.md"             "$DIR/tasks.md"

# Подставить идентификатор в манифест
sed -i.bak "s|^id: .*|id: $ID|" "$DIR/change.yaml" && rm -f "$DIR/change.yaml.bak"

cat <<EOF

Создано: openspec/changes/$ID

═══════════════════════════════════════════════════════════════
ВАЖНО: Перед заполнением артефактов проведите Intent Formation Session
═══════════════════════════════════════════════════════════════

Шаг 0. Формирование Intent (если ещё не сделано):

  Соберите команду (представители всех компетенций) и проведите
  Intent Formation Session с помощью промпта:

    prompts/intent-steward-core.md

  Результат сессии — Daily Intent Brief — копируется в proposal.md.

  Подробнее: docs/INTENT.md

Шаг 1. Заполнить change.yaml:

  - capabilities: какие capability мастер-спеки затронуты
  - participants: все компетенции, включая не участвующие
    (not_involved требует явной причины — иначе компетенция узнаёт о фиче поздно)

Шаг 2. Заполнить proposal.md:

  Если Intent Formation Session проведена — скопируйте Daily Intent Brief
  в разделы proposal.md.

  Если нет — сформулируйте Intent совместно всеми компетенциями
  до того, как разойдётесь по своим артефактам.

Шаг 3. Удалить неиспользуемые файлы шаблонов:

  Если компетенция не участвует (not_involved в change.yaml),
  удалите её каталог, чтобы не создавать видимость работы.

═══════════════════════════════════════════════════════════════

Проверка: bash scripts/validate.sh
EOF
