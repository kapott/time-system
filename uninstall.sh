#!/bin/bash
# uninstall.sh - Remove taskwarrior scripts and hooks

set -e

INSTALL_DIR="${INSTALL_DIR:-$HOME/.local/share/taskwarrior-scripts}"
TASK_HOOKS_DIR="$HOME/.task/hooks"

echo "Uninstalling taskwarrior scripts..."
echo ""

# Remove installed files
if [[ -f "$INSTALL_DIR/task-functions.sh" ]]; then
    rm "$INSTALL_DIR/task-functions.sh"
    echo "Removed: $INSTALL_DIR/task-functions.sh"
fi

# Remove hook
if [[ -f "$TASK_HOOKS_DIR/on-modify.timewarrior" ]]; then
    rm "$TASK_HOOKS_DIR/on-modify.timewarrior"
    echo "Removed: $TASK_HOOKS_DIR/on-modify.timewarrior"
fi

# Remove install directory if empty
if [[ -d "$INSTALL_DIR" ]] && [[ -z "$(ls -A "$INSTALL_DIR")" ]]; then
    rmdir "$INSTALL_DIR"
    echo "Removed empty directory: $INSTALL_DIR"
fi

# Check shell configs for source lines
echo ""
echo "Note: You may want to manually remove the source line from your shell config:"
for config in "$HOME/.zshrc" "$HOME/.bashrc"; do
    if [[ -f "$config" ]] && grep -q "task-functions.sh" "$config" 2>/dev/null; then
        echo "  Found in: $config"
        grep -n "task-functions.sh" "$config" | sed 's/^/    /'
    fi
done

echo ""
echo "Uninstall complete."
