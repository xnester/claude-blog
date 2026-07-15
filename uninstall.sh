#!/usr/bin/env bash
set -euo pipefail

# claude-blog uninstaller
# Cleanly removes all blog skills, agents, templates, and scripts from every
# detected Claude profile (~/.claude and any ~/.claude-a* roots), mirroring the
# multi-profile layout install.sh writes to.

# Populated by detect_claude_homes(); the list of profile roots to clean.
CLAUDE_HOMES=()

# detect_claude_homes
# Builds CLAUDE_HOMES from ~/.claude and any ~/.claude-a* profile roots that
# exist. Under bash an unmatched glob expands to the literal pattern, which the
# `[ -d ]` guard skips, so no nullglob is required.
detect_claude_homes() {
    local d
    CLAUDE_HOMES=()
    for d in "${HOME}/.claude" "${HOME}"/.claude-a*; do
        [ -d "${d}" ] && CLAUDE_HOMES+=("${d}")
    done
    # Explicit success: the loop's last `[ -d ] && ...` can evaluate false,
    # which would otherwise return non-zero and trip `set -e` at the call site.
    return 0
}

# uninstall_from_home CLAUDE_HOME
# Removes the blog skill ecosystem from a single Claude profile root.
uninstall_from_home() {
    local CLAUDE_HOME="$1"
    local SKILL_DIR="${CLAUDE_HOME}/skills"
    local AGENT_DIR="${CLAUDE_HOME}/agents"
    local skill_dir agent_file s

    echo "→ Cleaning ${CLAUDE_HOME}..."

    # Remove main skill (includes references, templates, scripts)
    if [ -d "${SKILL_DIR}/blog" ]; then
        rm -rf "${SKILL_DIR}/blog"
        echo "  Removed: ${SKILL_DIR}/blog/"
    fi

    # Remove sub-skills (auto-discovers all blog-* directories)
    for skill_dir in "${SKILL_DIR}"/blog-*; do
        if [ -d "${skill_dir}" ]; then
            rm -rf "${skill_dir}"
            echo "  Removed: ${skill_dir}/"
        fi
    done

    # Remove agents via glob (closes meta-audit follow-up: prior static list
    # missed blog-translator added in v1.7.0; mirror the install.ps1 pattern).
    if [ -d "${AGENT_DIR}" ]; then
        for agent_file in "${AGENT_DIR}"/blog-*.md; do
            if [ -f "${agent_file}" ]; then
                rm -f "${agent_file}"
                echo "  Removed: ${agent_file}"
            fi
        done
    fi

    # Remove root-level scripts copied to <profile>/scripts/ by install.sh
    # (v1.8.6: install.sh now copies all scripts/*.py to that location).
    local helper_scripts=(
        "analyze_blog.py" "blog_preflight.py" "blog_render.py" "cognitive_load.py"
        "discourse_research.py" "generate_hero.py" "load_untrusted_root.py"
        "lint_prose.py" "sync_flow.py"
    )
    for s in "${helper_scripts[@]}"; do
        if [ -f "${CLAUDE_HOME}/scripts/${s}" ]; then
            rm -f "${CLAUDE_HOME}/scripts/${s}"
            echo "  Removed: ${CLAUDE_HOME}/scripts/${s}"
        fi
    done
    # Remove the dir if empty (defensive: don't nuke if user has other tools)
    if [ -d "${CLAUDE_HOME}/scripts" ] && [ -z "$(ls -A "${CLAUDE_HOME}/scripts" 2>/dev/null)" ]; then
        rmdir "${CLAUDE_HOME}/scripts" 2>/dev/null || true
    fi
}

main() {
    local claude_home cred_path

    echo "=== Uninstalling claude-blog ==="
    echo ""

    detect_claude_homes
    if [ "${#CLAUDE_HOMES[@]}" -eq 0 ]; then
        echo "No Claude profile directories found (~/.claude, ~/.claude-a*)."
        echo "Nothing to uninstall."
    else
        for claude_home in "${CLAUDE_HOMES[@]}"; do
            uninstall_from_home "${claude_home}"
        done
    fi

    # Purge credential artifacts once (profile-independent; mirrors
    # uninstall.ps1 audit fix VULN-805 follow-up: cookies/tokens left behind
    # post-uninstall is a meaningful exposure window).
    for cred_path in \
        "${HOME}/.config/claude-seo/oauth-token.json" \
        "${HOME}/.config/claude-seo/google-api.json"
    do
        if [ -f "${cred_path}" ]; then
            rm -f "${cred_path}"
            echo "  Removed credential: ${cred_path}"
        fi
    done

    echo ""
    echo "=== claude-blog uninstalled ==="
    echo ""
    echo "Restart Claude Code to complete removal."
}

main "$@"
