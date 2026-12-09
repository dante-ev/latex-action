#!/usr/bin/env bash

# GitHub passes every input of a Docker action as INPUT_<NAME> environment variable.

set -eo pipefail
shopt -s extglob globstar nullglob

info() {
  echo -e "\033[1;34m$1\033[0m"
}

warn() {
  echo "::warning :: $1"
}

error() {
  echo "::error :: $1"
  exit 1
}

# The workspace is owned by the runner user, not by root in the container;
# without this, git refuses to work there (e.g., gitinfo2 or pre_compile scripts).
if [[ -n "$GITHUB_WORKSPACE" ]] && command -v git &>/dev/null; then
  git config --system --add safe.directory "$GITHUB_WORKSPACE"
fi

if [[ -z "$INPUT_ROOT_FILE" ]]; then
  error "Input 'root_file' is missing."
fi

readarray -t root_file <<<"$INPUT_ROOT_FILE"

if [[ -n "$INPUT_WORKING_DIRECTORY" ]]; then
  mkdir -p "$INPUT_WORKING_DIRECTORY"
  cd "$INPUT_WORKING_DIRECTORY"
fi

# Expand glob patterns; a pattern without a match is kept as is,
# so that the missing file is reported below instead of being skipped silently.
expanded_root_file=()
for pattern in "${root_file[@]}"; do
  [[ -z "$pattern" ]] && continue
  # shellcheck disable=SC2206
  expanded=($pattern)
  if [[ ${#expanded[@]} -eq 0 ]]; then
    expanded=("$pattern")
  fi
  expanded_root_file+=("${expanded[@]}")
done
root_file=("${expanded_root_file[@]}")

if [[ -z "$INPUT_COMPILER" && -z "$INPUT_ARGS" ]]; then
  warn "Input 'compiler' and 'args' are both empty. Reset them to default values."
  INPUT_COMPILER="latexmk"
  INPUT_ARGS="-pdf -file-line-error -halt-on-error -interaction=nonstopmode"
fi

IFS=' ' read -r -a args <<<"$INPUT_ARGS"

if [[ "$INPUT_COMPILER" = "latexmk" ]]; then
  if [[ "$INPUT_LATEXMK_SHELL_ESCAPE" = "true" ]]; then
    args+=("-shell-escape")
  fi

  if [[ "$INPUT_LATEXMK_USE_LUALATEX" = "true" && "$INPUT_LATEXMK_USE_XELATEX" = "true" ]]; then
    error "Input 'latexmk_use_lualatex' and 'latexmk_use_xelatex' cannot be used at the same time."
  fi

  if [[ "$INPUT_LATEXMK_USE_LUALATEX" = "true" || "$INPUT_LATEXMK_USE_XELATEX" = "true" ]]; then
    for i in "${!args[@]}"; do
      if [[ "${args[i]}" = "-pdf" ]]; then
        unset 'args[i]'
      fi
    done
  fi

  if [[ "$INPUT_LATEXMK_USE_LUALATEX" = "true" ]]; then
    args+=("-lualatex")
  fi

  if [[ "$INPUT_LATEXMK_USE_XELATEX" = "true" ]]; then
    args+=("-xelatex")
  fi
else
  for var in "${!INPUT_LATEXMK_@}"; do
    if [[ "${!var}" = "true" ]]; then
      name="${var#INPUT_}"
      error "Input '${name,,}' is only valid if input 'compiler' is set to 'latexmk'."
    fi
  done
fi

if [[ -n "$INPUT_EXTRA_SYSTEM_PACKAGES" ]]; then
  info "Update apt index"
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -y
  for pkg in $INPUT_EXTRA_SYSTEM_PACKAGES; do
    info "Install $pkg by apt-get"
    apt-get install -y --no-install-suggests "$pkg"
  done
fi

if [[ -n "$INPUT_EXTRA_FONTS" ]]; then
  readarray -t extra_fonts <<<"$INPUT_EXTRA_FONTS"
  mkdir -p "$HOME/.local/share/fonts/"
  for pattern in "${extra_fonts[@]}"; do
    [[ -z "$pattern" ]] && continue
    # shellcheck disable=SC2206
    expanded=($pattern)
    if [[ ${#expanded[@]} -eq 0 ]]; then
      error "Font '$pattern' cannot be found from the directory '$PWD'."
    fi
    for f in "${expanded[@]}"; do
      info "Install font $f"
      cp -r "$f" "$HOME/.local/share/fonts/"
    done
  done
  fc-cache -fv
fi

if [[ -n "$INPUT_EXTRA_FONT_PACKAGES" ]]; then
  warn "Input 'extra_font_packages' is deprecated. Use 'extra_fonts' instead."
  unzip "$INPUT_EXTRA_FONT_PACKAGES.zip"
  mv "$INPUT_EXTRA_FONT_PACKAGES" /usr/share/fonts/extra_fonts/
  fc-cache -fv
  fc-list :lang=zh-cn | sort
fi

if [[ -n "$INPUT_PRE_COMPILE" ]]; then
  info "Run pre compile commands"
  eval "$INPUT_PRE_COMPILE"
fi

# Annotates errors and warnings of the LaTeX log of root file $1; best effort, never fails the build.
# Returns 3 if the log contains errors (needed for ltx2any, which exits 0 even then).
report() {
  local job log markdown_log=""
  job="$(basename "${1%.*}")"
  if [[ "$INPUT_COMPILER" = "ltx2any" ]]; then
    log="${job}_tmp/${job}.log"
    markdown_log="${job}.log.md"
  else
    log="${job}.log"
  fi
  if [[ ! -f "$log" ]]; then
    return 0
  fi
  # texlogsieve's exit status encodes what it found, not whether it worked
  { texlua /opt/texlogsieve/texlogsieve --json "$log" || true; } |
    ruby /root/report.rb "$1" "$markdown_log"
}

exit_code=0

for f in "${root_file[@]}"; do
  if [[ "$INPUT_WORK_IN_ROOT_FILE_DIR" = "true" ]]; then
    pushd "$(dirname "$f")" >/dev/null
    f="$(basename "$f")"
    info "Compile $f in $PWD"
  else
    info "Compile $f"
  fi

  if [[ ! -f "$f" ]]; then
    error "File '$f' cannot be found from the directory '$PWD'."
  fi

  ret=0
  "$INPUT_COMPILER" "${args[@]}" "$f" || ret="$?"
  report "$f" || {
    if [[ "$?" -eq 3 && "$ret" -eq 0 && "$INPUT_COMPILER" = "ltx2any" ]]; then
      ret=1
    fi
  }
  if [[ "$ret" -ne 0 ]]; then
    if [[ "$INPUT_CONTINUE_ON_ERROR" = "true" ]]; then
      warn "Compiling $f failed with exit code $ret."
      exit_code="$ret"
    else
      exit "$ret"
    fi
  fi

  if [[ "$INPUT_WORK_IN_ROOT_FILE_DIR" = "true" ]]; then
    popd >/dev/null
  fi
done

if [[ -n "$INPUT_POST_COMPILE" ]]; then
  info "Run post compile commands"
  eval "$INPUT_POST_COMPILE"
fi

exit "$exit_code"
