#!/bin/bash
# task-functions.sh - Taskwarrior, Timewarrior, and Vit aliases and functions
# Source this file in your .zshrc or .bashrc:
#   source ~/path/to/task-functions.sh
#
# Dependencies: taskwarrior, timewarrior, fzf (for interactive functions), jq

# =============================================================================
# CONFIGURATION
# =============================================================================

# Base directory for client/project folders (override in your shell config before sourcing)
TASKFUNC_PROJECTS_DIR="${TASKFUNC_PROJECTS_DIR:-$HOME/Documents/Git}"

# Current project scope (set by p function)
TASKFUNC_CURRENT_PROJECT=""

# Verbose level for task commands (default: minimal output)
# Options: nothing, blank, header, footnote, label, new-id, new-uuid, affected, edit, special, project, sync, filter, override, recur
TASKFUNC_VERBOSE="${TASKFUNC_VERBOSE:-new-id}"

# Wrapper to suppress verbose taskwarrior output
task() {
    command task rc.verbose="$TASKFUNC_VERBOSE" "$@"
}

# =============================================================================
# DEPENDENCY CHECK
# =============================================================================

_taskfunc_check_deps() {
    local missing=()

    command -v task >/dev/null 2>&1 || missing+=("taskwarrior")
    command -v timew >/dev/null 2>&1 || missing+=("timewarrior")
    command -v fzf >/dev/null 2>&1 || missing+=("fzf")
    command -v jq >/dev/null 2>&1 || missing+=("jq")

    if [[ ${#missing[@]} -gt 0 ]]; then
        echo "task-functions.sh: missing dependencies: ${missing[*]}" >&2
        echo "  Install them for full functionality." >&2
        return 1
    fi
    return 0
}

# Run check on source (warnings only, doesn't block)
_taskfunc_check_deps

# =============================================================================
# ALIASES
# =============================================================================

# Basic task aliases
alias t='task'
alias ta='task add'
alias tl='task list'
alias tn='task next'
alias te='task edit'
alias ti='task info'

# Task views
alias tall='task all'
alias tcomp='task completed'
alias tblock='task blocked'
alias tunblock='task unblocked'
alias tover='task overdue'
alias tready='task ready'
alias twait='task waiting'

# Task actions (note: tstart, tstop, tdone are functions below)
alias tmod='task modify'
alias tdel='task delete'
alias tundo='task undo'

# Task filters
alias turgent='task +urgent'
alias tnext='task +next'
alias tinbox='task +inbox'
alias ttoday='task due:today'
alias tweek='task due.before:sunday'

# Timewarrior aliases
alias tw='timew'
alias tws='timew summary'
alias twst='timew start'
alias twsp='timew stop'
alias twday='timew summary :day'
alias twweek='timew summary :week'
alias twmonth='timew summary :month'
alias twtags='timew tags'
alias twids='timew summary :ids'

# Vit
alias v='vit'

# Context
alias tctx='task context'
alias tctxs='task context show'

# Clear project scope and taskwarrior context
unalias tctxn 2>/dev/null
tctxn() {
    task context none >/dev/null 2>&1
    unset TASKFUNC_CURRENT_PROJECT
    echo "Project scope cleared. Showing all tasks."
}

# Projects
alias tproj='task projects'

# List tasks for current project scope
tpl() {
    if [[ -n "$TASKFUNC_CURRENT_PROJECT" ]]; then
        task project:"$TASKFUNC_CURRENT_PROJECT" list
    else
        echo "No project scope set. Use 'p' to select a project."
    fi
}

# =============================================================================
# FUNCTIONS
# =============================================================================

# Quick add task to current project (or inbox if no project scope set)
tadd() {
    if [[ -z "$*" ]]; then
        echo "Usage: tadd <task description>"
        return 1
    fi

    if [[ -n "$TASKFUNC_CURRENT_PROJECT" ]]; then
        task add "$@" project:"$TASKFUNC_CURRENT_PROJECT"
        echo "Added to project: $TASKFUNC_CURRENT_PROJECT"
    else
        task add "$@" +inbox
        echo "Added to inbox (no project scope set - use 'p' to select a project)"
    fi
}

# Select and switch to a project using fzf
# - Scans client/project directories under TASKFUNC_PROJECTS_DIR
# - Changes to the project directory
# - Sets taskwarrior context for that project
# - Shows pending tasks and command cheatsheet
p() {
    local selection client project target_dir project_id

    # Find all client/project combinations (2 levels deep)
    selection=$(find "$TASKFUNC_PROJECTS_DIR" -mindepth 2 -maxdepth 2 -type d 2>/dev/null | \
        sed "s|^$TASKFUNC_PROJECTS_DIR/||" | \
        sort | \
        fzf --prompt="Select project: " --height=40% --reverse)

    if [[ -z "$selection" ]]; then
        return 0
    fi

    # Parse client and project from selection (client/project)
    client="${selection%%/*}"
    project="${selection##*/}"
    target_dir="$TASKFUNC_PROJECTS_DIR/$selection"
    project_id="${client}--${project}"

    if [[ ! -d "$target_dir" ]]; then
        echo "Directory not found: $target_dir" >&2
        return 1
    fi

    # Change to project directory
    cd "$target_dir" || return 1

    # Set current project scope
    export TASKFUNC_CURRENT_PROJECT="$project_id"

    # Create context if it doesn't exist, then activate it
    if ! task _context 2>/dev/null | grep -qx "$project_id"; then
        yes | task context define "$project_id" "project:$project_id" >/dev/null 2>&1
    fi
    task context "$project_id" </dev/null >/dev/null 2>&1

    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo " Project: $project_id"
    echo " Directory: $target_dir"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    echo "PENDING TASKS"
    echo "─────────────"
    task list 2>/dev/null || echo "  No pending tasks"
    echo ""
    echo "QUICK REFERENCE"
    echo "─────────────────────────────────────────────────────────────"
    echo " tpl            List tasks for this project"
    echo " tadd <desc>    Add task to this project"
    echo " tstart [id]    Start task + time tracking (fzf if no id)"
    echo " tstop          Stop current task + time tracking"
    echo " tdone [id]     Complete task (fzf if no id)"
    echo " tmodf          Modify task (fzf)"
    echo " tdelf          Delete task (fzf)"
    echo " twcurrent      Show current tracking status"
    echo " tctxn          Clear context (show all tasks)"
    echo "─────────────────────────────────────────────────────────────"
}

# Start a task with time tracking
# Usage: tstart <task_id> or tstart (interactive with fzf)
tstart() {
    local task_id="$1"

    if [[ -z "$task_id" ]]; then
        # Interactive selection with fzf
        task_id=$(task +PENDING export | jq -r '.[] | "\(.id)\t\(.description)"' | \
            fzf --prompt="Start task: " --height=40% --reverse | \
            cut -f1)
    fi

    if [[ -n "$task_id" ]]; then
        task "$task_id" start
        echo "Started task $task_id with time tracking"
    fi
}

# Stop current task and time tracking
tstop() {
    # Find active task
    local active_id
    active_id=$(task +ACTIVE ids 2>/dev/null)

    if [[ -n "$active_id" ]]; then
        task "$active_id" stop
        echo "Stopped task $active_id"
    else
        # Just stop timewarrior if no active task
        timew stop 2>/dev/null
        echo "Stopped time tracking"
    fi
}

# Complete a task (interactive if no ID given)
tdone() {
    local task_id="$1"

    if [[ -z "$task_id" ]]; then
        task_id=$(task +PENDING export | jq -r '.[] | "\(.id)\t\(.description)"' | \
            fzf --prompt="Complete task: " --height=40% --reverse | \
            cut -f1)
    fi

    if [[ -n "$task_id" ]]; then
        task "$task_id" done
    fi
}

# Week start review
weekstart() {
    echo "=== OVERDUE ==="
    task overdue
    echo ""
    echo "=== DUE THIS WEEK ==="
    task due.before:sunday
    echo ""
    echo "=== BLOCKED ==="
    task blocked
    echo ""
    echo "=== TIME TRACKED THIS WEEK ==="
    timew summary :week
}

# Daily review
dayreview() {
    echo "=== TODAY'S TASKS ==="
    task due:today
    echo ""
    echo "=== ACTIVE ==="
    task +ACTIVE
    echo ""
    echo "=== TIME TODAY ==="
    timew summary :day
}

# End of day summary
dayend() {
    echo "=== COMPLETED TODAY ==="
    task end:today completed
    echo ""
    echo "=== TIME TRACKED TODAY ==="
    timew summary :day
    echo ""
    echo "=== STILL ACTIVE ==="
    task +ACTIVE
}

# Quick time entry for past work
# Usage: twlog <duration> <tags...>
# Example: twlog 2h coding projectX
twlog() {
    if [[ $# -lt 2 ]]; then
        echo "Usage: twlog <duration> <description/tags...>"
        echo "Example: twlog 2h coding project"
        return 1
    fi

    local duration="$1"
    shift
    timew track "${duration}ago" - now "$@"
}

# Adjust start time of current tracking
# Usage: twback <minutes>
twback() {
    local minutes="${1:-30}"
    timew modify start - "${minutes}min"
    echo "Adjusted start time by -${minutes} minutes"
}

# Show what I'm currently tracking
twcurrent() {
    echo "=== CURRENT TIME TRACKING ==="
    timew
    echo ""
    echo "=== ACTIVE TASK ==="
    task +ACTIVE
}

# Start tracking a project directly (without task)
# Usage: twproj <project_name>
twproj() {
    if [[ -z "$1" ]]; then
        # Interactive project selection
        local project
        project=$(task _projects | fzf --prompt="Track project: " --height=40% --reverse)
        if [[ -n "$project" ]]; then
            timew start "$project"
            echo "Tracking: $project"
        fi
    else
        timew start "$@"
        echo "Tracking: $*"
    fi
}

# Interactive task modification with fzf
tmodf() {
    local task_id
    task_id=$(task +PENDING export | jq -r '.[] | "\(.id)\t\(.project // "none")\t\(.description)"' | \
        column -t -s $'\t' | \
        fzf --prompt="Modify task: " --height=40% --reverse | \
        awk '{print $1}')

    if [[ -n "$task_id" ]]; then
        echo "Task $task_id selected. Enter modifications:"
        echo "(e.g., +tag, -tag, project:name, due:tomorrow, priority:H)"
        read -r mods
        if [[ -n "$mods" ]]; then
            # shellcheck disable=SC2086 # Word splitting is intentional for multiple modifiers
            task "$task_id" modify $mods
        fi
    fi
}

# Interactive task deletion with fzf
tdelf() {
    local task_id
    task_id=$(task +PENDING export | jq -r '.[] | "\(.id)\t\(.description)"' | \
        fzf --prompt="Delete task: " --height=40% --reverse | \
        cut -f1)

    if [[ -n "$task_id" ]]; then
        task "$task_id" delete
    fi
}

# Add task with interactive project selection
taddp() {
    if [[ -z "$*" ]]; then
        echo "Usage: taddp <task description>"
        return 1
    fi

    local project
    project=$(task _projects | fzf --prompt="Select project: " --height=40% --reverse)

    if [[ -n "$project" ]]; then
        task add "$@" project:"$project"
    else
        task add "$@"
    fi
}

# Show time summary for a specific project
twsumproj() {
    local project="$1"

    if [[ -z "$project" ]]; then
        project=$(task _projects | fzf --prompt="Select project: " --height=40% --reverse)
    fi

    if [[ -n "$project" ]]; then
        echo "=== Time for project: $project ==="
        timew summary :week "$project"
    fi
}

# Backup tasks
tbackup() {
    local backup_dir="${1:-$HOME/.task-backups}"
    local backup_file="$backup_dir/task-backup-$(date +%Y%m%d-%H%M%S).json"

    mkdir -p "$backup_dir"
    task export > "$backup_file"
    echo "Backed up to: $backup_file"
}

# Sync tasks (if taskd configured)
tsync() {
    task sync
}

# =============================================================================
# COMPLETIONS
# =============================================================================

# Completion function for project-based commands
_taskfunc_projects() {
    local projects
    projects=$(task _projects 2>/dev/null)
    COMPREPLY=($(compgen -W "$projects" -- "${COMP_WORDS[COMP_CWORD]}"))
}

# Completion function for task IDs
_taskfunc_task_ids() {
    local ids
    ids=$(task +PENDING _ids 2>/dev/null)
    COMPREPLY=($(compgen -W "$ids" -- "${COMP_WORDS[COMP_CWORD]}"))
}

# Completion function for contexts
_taskfunc_contexts() {
    local contexts
    contexts=$(task _context 2>/dev/null)
    COMPREPLY=($(compgen -W "$contexts" -- "${COMP_WORDS[COMP_CWORD]}"))
}

# Register completions (bash)
if [[ -n "$BASH_VERSION" ]]; then
    complete -F _taskfunc_task_ids tstart tdone tmodf tdelf
    complete -F _taskfunc_projects twproj twsumproj
    complete -F _taskfunc_contexts tctx
fi

# Register completions (zsh)
if [[ -n "$ZSH_VERSION" ]]; then
    autoload -U compinit && compinit -u 2>/dev/null

    _taskfunc_zsh_projects() {
        local projects=(${(f)"$(task _projects 2>/dev/null)"})
        _describe 'project' projects
    }

    _taskfunc_zsh_task_ids() {
        local ids=(${(f)"$(task +PENDING _ids 2>/dev/null)"})
        _describe 'task' ids
    }

    _taskfunc_zsh_contexts() {
        local contexts=(${(f)"$(task _context 2>/dev/null)"})
        _describe 'context' contexts
    }

    compdef _taskfunc_zsh_task_ids tstart tdone
    compdef _taskfunc_zsh_projects twproj twsumproj
    compdef _taskfunc_zsh_contexts tctx
fi
