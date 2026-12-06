#!/usr/bin/env bash
# Source only inside a compute allocation (or to inspect the R executable).
if [[ -n "${R_MODULE:-}" ]]; then
    if ! type module >/dev/null 2>&1; then
        for f in /etc/profile.d/modules.sh /usr/share/Modules/init/bash /etc/profile.d/lmod.sh; do
            if [[ -r "$f" ]]; then
                # shellcheck source=/dev/null
                source "$f"
                break
            fi
        done
    fi
    type module >/dev/null 2>&1 || { echo 'Environment modules unavailable.' >&2; return 1; }
    module load "$R_MODULE" || return 1
fi
if [[ -n "${EDEN_R_BIN:-}" ]]; then
    [[ -x "$EDEN_R_BIN/Rscript" ]] || {
        echo "No Rscript in EDEN_R_BIN=$EDEN_R_BIN" >&2
        return 1
    }

    _r_prefix="$(dirname "$EDEN_R_BIN")"

    # Activate the full Micromamba environment when applicable.
    if [[ -d "$_r_prefix/conda-meta" ]]; then

        export MAMBA_ROOT_PREFIX="${MAMBA_ROOT_PREFIX:-$HOME/.local/micromamba}"

        _mamba="$HOME/.local/bin/micromamba"

        [[ -x "$_mamba" ]] || {
            echo "Micromamba executable not found." >&2
            return 1
        }

        _hook="$("$_mamba" shell hook --shell bash)" || return 1

        # Activation scripts may reference unset variables.
        _nounset=0
        if [[ $- == *u* ]]; then
            _nounset=1
            set +u
        fi

        if ! eval "$_hook" || ! micromamba activate "$_r_prefix"; then
            if [[ "$_nounset" == 1 ]]; then set -u; fi
            return 1
        fi

        if [[ "$_nounset" == 1 ]]; then set -u; fi

        unset _mamba _hook _nounset
    fi

    export PATH="$EDEN_R_BIN:$PATH"

    unset _r_prefix
fi
command -v Rscript >/dev/null || { echo 'Rscript unavailable: configure R_MODULE or EDEN_R_BIN.' >&2; return 1; }
# Use the project autoloader even if the submitting shell had another R project.
unset R_LIBS R_LIBS_USER R_LIBS_SITE R_PROFILE_USER
export RENV_PROJECT="$EXPERIMENT_ROOT"
# The R version appears before package versions in the committed renv.lock.
_required_r=$(awk -F '"' '/"Version"[[:space:]]*:/ {print $4; exit}' renv.lock)
_actual_r=$(Rscript --vanilla -e 'cat(as.character(getRversion()))')
if [[ -z "$_required_r" || "$_actual_r" != "$_required_r" ]]; then
    echo "Expected R $_required_r from renv.lock; found $_actual_r ($(command -v Rscript))." >&2
    echo 'Select/install the matching R runtime. Do not edit the scientific lockfile.' >&2
    return 1
fi
printf 'R runtime: %s (%s)\n' "$_actual_r" "$(command -v Rscript)"
unset _required_r _actual_r
