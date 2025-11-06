#!/usr/bin/env bash
# workItBetter.bash
# Creates a yearly folder structure with daily .mkd files generated from templates.
# Supports Italian (ita) and English (eng).

set -u

TEMPLATE_ITA="base_ita.mkd"
TEMPLATE_ENG="base_en.mkd"

log() { printf "%s\n" "$*"; }

err_exit() {
  printf "⚠ Error: %s\n" "$*" >&2
  exit 1
}

# Get number of days in a given month/year (GNU date / BSD date / fallback)
get_days_in_month() {
  local year=$1 month=$2 days

  if days=$(date -d "${year}-${month}-01 +1 month -1 day" '+%d' 2>/dev/null); then
    printf "%d" "$days"
    return 0
  fi

  if days=$(date -j -f "%Y-%m-%d" "${year}-$(printf '%02d' "${month}")-01" -v+1m -v-1d '+%d' 2>/dev/null); then
    printf "%d" "$days"
    return 0
  fi

  case $month in
    1|3|5|7|8|10|12) printf "31";;
    4|6|9|11) printf "30";;
    2)
      if (( (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0) )); then
        printf "29"
      else
        printf "28"
      fi
      ;;
    *)
      err_exit "Invalid month passed to get_days_in_month: $month"
      ;;
  esac
}

# Return month name in selected language
get_month_name() {
  local lang=$1 monthnum=$2
  local names

  if [[ "$lang" == "ita" ]]; then
    names=(gennaio febbraio marzo aprile maggio giugno luglio agosto settembre ottobre novembre dicembre)
  else
    names=(january february march april may june july august september october november december)
  fi

  if (( monthnum >= 1 && monthnum <= 12 )); then
    printf "%s" "${names[monthnum-1]}"
  else
    err_exit "⚠ Invalid month number in get_month_name: $monthnum"
  fi
}

year=""
lang=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --year)
      year=$2
      shift 2
      ;;
    --lang)
      lang=$2
      shift 2
      ;;
    --help|-h)
      echo "Usage: ./workItBetter.bash [--year YYYY] [--lang ita|eng]"
      exit 0
      ;;
    *)
      err_exit "⚠ Unknown option: $1"
      ;;
  esac
done

# Interactive input if not provided
if [[ -z "$year" ]]; then
  read -r -p "Enter year [default: $(date +%Y)]: " input_year
  year="${input_year:-$(date +%Y)}"
fi

if ! [[ $year =~ ^[0-9]{1,4}$ ]]; then
  err_exit "⚠ Invalid year: '$year'. Use a numeric value, e.g., 2025."
fi

if [[ -z "$lang" ]]; then
  read -r -p "Enter language (ita/eng) [default: ita]: " input_lang
  lang="${input_lang:-ita}"
fi

lang=$(echo "$lang" | tr '[:upper:]' '[:lower:]')

if [[ "$lang" != "ita" && "$lang" != "eng" ]]; then
  err_exit "⚠ Invalid language: '$lang'. Must be 'ita' or 'eng'."
fi

# Select template
template_file=""
if [[ "$lang" == "ita" ]]; then
  template_file="$TEMPLATE_ITA"
else
  template_file="$TEMPLATE_ENG"
fi

if [[ ! -f "$template_file" ]]; then
  err_exit "Template not found: $template_file"
fi

log ""
log "🗀 Creating folder structure for year $year in $( [[ $lang == 'ita' ]] && printf 'Italian' || printf 'English' )..."
log ""

root_dir="$year"
mkdir -p "$root_dir" || err_exit "Unable to create directory $root_dir"

# Iterate through months
for m in {1..12}; do
  month_name=$(get_month_name "$lang" "$m")
  month_dir="$root_dir/$month_name"

  if [[ -d "$month_dir" ]]; then
    log "🗀 Folder already exists: $month_dir (skipping creation)."
  else
    mkdir -p "$month_dir" && log "🗀 Created folder: $month_dir"
  fi

  days_in_month=$(get_days_in_month "$year" "$m")
  created_count=0
  skipped_count=0
  first_created=""
  last_created=""

  for day in $(seq 1 "$days_in_month"); do
    dd=$(printf '%02d' "$day")
    mm=$(printf '%02d' "$m")
    yyyy=$(printf '%04d' "$year")
    dmy="${dd}-${mm}-${yyyy}"
    filename="${dmy}.mkd"
    filepath="$month_dir/$filename"

    if [[ -e "$filepath" ]]; then
      log "🗀 File $filename already exists, skipping."
      skipped_count=$((skipped_count+1))
      continue
    fi

    # Replace %DATE% with the filename itself
    if sed "s/%DATE%/${dmy}/g" "$template_file" > "$filepath"; then
      created_count=$((created_count+1))
      if [[ -z "$first_created" ]]; then first_created="$filename"; fi
      last_created="$filename"
    else
      log "⚠ Warning: failed to write $filepath"
    fi
  done

  if (( created_count > 0 )); then
    log "🗀 Created $created_count daily files from ${first_created} to ${last_created}"
  else
    if (( skipped_count > 0 )); then
      log "🗀 No new files created: all $days_in_month files already exist."
    else
      log "🗀 No files created for $month_name (no issues detected)."
    fi
  fi

  log ""
done

log "✓ Folder structure generation completed successfully!"

read -n 1 -s -r -p "Press any key to exit !"

echo