#!/usr/bin/env bash
# Checks that every literal `iconoir-<name>` class used in the theme's templates is in
# the icon subset list (layouts/_partials/head/icons.html) and exists in the vendored
# assets/css/iconoir.css. Run from the repository root.
set -euo pipefail

list=layouts/_partials/head/icons.html
status=0

used=$(grep -rhoE 'iconoir-[a-z0-9]+(-[a-z0-9]+)*' layouts --exclude="$(basename "$list")" \
  | sed 's/^iconoir-//' | sort -u)

for name in $used; do
  if ! grep -qE "^[[:space:]]*\"$name\"[[:space:]]*$" "$list"; then
    echo "Icon \"$name\" is used in a template but missing from $list"
    status=1
  fi
done

for name in $(grep -oE '^[[:space:]]*"[a-z0-9-]+"[[:space:]]*$' "$list" | tr -d ' "'); do
  if ! grep -qF ".iconoir-$name::before" assets/css/iconoir.css; then
    echo "Icon \"$name\" in $list does not exist in assets/css/iconoir.css"
    status=1
  fi
done

if [ "$status" -eq 0 ]; then
  echo "Icon subset list is complete."
fi
exit "$status"
