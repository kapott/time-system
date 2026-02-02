#!/bin/bash
# install.sh - Install taskwarrior scripts and hooks

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="${INSTALL_DIR:-$HOME/.local/share/taskwarrior-scripts}"
TASK_HOOKS_DIR="$HOME/.task/hooks"

echo "Installing taskwarrior scripts..."
echo "Install directory: $INSTALL_DIR"
echo ""

# Create directories
mkdir -p "$INSTALL_DIR"
mkdir -p "$TASK_HOOKS_DIR"

# Copy main script
cp "$SCRIPT_DIR/task-functions.sh" "$INSTALL_DIR/"
echo "Installed: task-functions.sh"

# Copy hook
if [[ -f "$SCRIPT_DIR/hooks/on-modify.timewarrior" ]]; then
    cp "$SCRIPT_DIR/hooks/on-modify.timewarrior" "$TASK_HOOKS_DIR/"
    chmod +x "$TASK_HOOKS_DIR/on-modify.timewarrior"
    echo "Installed: on-modify.timewarrior hook"
fi

# Detect shell config
SHELL_CONFIG=""
if [[ -f "$HOME/.zshrc" ]]; then
    SHELL_CONFIG="$HOME/.zshrc"
elif [[ -f "$HOME/.bashrc" ]]; then
    SHELL_CONFIG="$HOME/.bashrc"
fi

# Add source line to shell config
if [[ -n "$SHELL_CONFIG" ]]; then
    SOURCE_LINE="source $INSTALL_DIR/task-functions.sh"

    if grep -q "task-functions.sh" "$SHELL_CONFIG" 2>/dev/null; then
        echo ""
        echo "Source line already exists in $SHELL_CONFIG"
    else
        echo ""
        read -p "Add source line to $SHELL_CONFIG? [Y/n] " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]] || [[ -z $REPLY ]]; then
            echo "" >> "$SHELL_CONFIG"
            echo "# Taskwarrior scripts" >> "$SHELL_CONFIG"
            echo "$SOURCE_LINE" >> "$SHELL_CONFIG"
            echo "Added to $SHELL_CONFIG"
        fi
    fi
fi

echo ""
echo "Installation complete!"
echo ""
echo "To activate now, run:"
echo "  source $INSTALL_DIR/task-functions.sh"
echo ""
echo "Or restart your shell."
