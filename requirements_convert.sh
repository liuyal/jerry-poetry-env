#!/usr/bin/env bash
# Translate the Poetry dependencies in pyproject.toml into a requirements.txt file.
# Usage: ./pyproject_to_requirements.sh  (reads and writes files in the current folder)

INPUT="pyproject.toml"
OUTPUT="requirements.txt"

[[ -f "$INPUT" ]] || { echo "File not found: $INPUT" >&2; exit 1; }

# Convert a Poetry version constraint to a PEP 440 specifier.
# Caret and tilde constraints become a lower bound only (>=).
convert_constraint() {
    local part result=() IFS=','
    for part in $1; do
        part="${part//[[:space:]]/}"
        case "$part" in
            ""|"*") ;;
            \^*) result+=(">=${part:1}") ;;
            ~=*) result+=("$part") ;;
            \~*) result+=(">=${part:1}") ;;
            [0-9]*) result+=("==$part") ;;
            *) result+=("$part") ;;
        esac
    done
    echo "${result[*]}"
}

# Convert one dependency (name + raw TOML value) into a requirement line.
convert_dependency() {
    local name="$1" value="$2" extras="" version="*" markers=""
    if [[ $value =~ ^[\"\'](.*)[\"\']$ ]]; then
        version="${BASH_REMATCH[1]}"
    elif [[ $value == \{* ]]; then
        [[ $value =~ git[[:space:]]*=[[:space:]]*\"([^\"]+)\" ]] && {
            local url="git+${BASH_REMATCH[1]}" ref=""
            [[ $value =~ (rev|tag|branch)[[:space:]]*=[[:space:]]*\"([^\"]+)\" ]] && ref="@${BASH_REMATCH[2]}"
            echo "$name @ $url$ref"
            return
        }
        [[ $value =~ url[[:space:]]*=[[:space:]]*\"([^\"]+)\" ]] && { echo "$name @ ${BASH_REMATCH[1]}"; return; }
        [[ $value =~ version[[:space:]]*=[[:space:]]*\"([^\"]+)\" ]] && version="${BASH_REMATCH[1]}"
        [[ $value =~ extras[[:space:]]*=[[:space:]]*\[([^]]*)\] ]] && {
            extras="${BASH_REMATCH[1]//[\"\' ]/}"
            extras="[$extras]"
        }
        [[ $value =~ markers[[:space:]]*=[[:space:]]*\"([^\"]+)\" ]] && markers=" ; ${BASH_REMATCH[1]}"
    else
        return
    fi
    echo "${name}${extras}$(convert_constraint "$version")${markers}"
}

lines=()
section_re='^\[tool\.poetry\.dependencies\]$'
in_section=0

while IFS= read -r line || [[ -n $line ]]; do
    line="${line%$'\r'}"
    if [[ $line =~ ^\[ ]]; then
        [[ $line =~ $section_re ]] && in_section=1 || in_section=0
        continue
    fi
    (( in_section )) || continue
    if [[ $line =~ ^[[:space:]]*([A-Za-z0-9._-]+)[[:space:]]*=[[:space:]]*(.+)$ ]]; then
        name="${BASH_REMATCH[1]}"
        [[ ${name,,} == python ]] && continue
        req="$(convert_dependency "$name" "${BASH_REMATCH[2]}")"
        [[ -n $req ]] && lines+=("$req")
    fi
done < "$INPUT"

printf '%s\n' "${lines[@]}" > "$OUTPUT"
echo "Wrote ${#lines[@]} requirements to $OUTPUT"
