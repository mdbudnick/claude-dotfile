#!/bin/bash
# install.sh - Symlinks Claude Code configuration to ~/.claude
#
# Run from the repo directory:
#   ./install.sh

set -e

CLAUDE_DIR="$HOME/.claude"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "Setting up Claude Code configuration..."

# Create ~/.claude if it doesn't exist
mkdir -p "$CLAUDE_DIR"

# Directories and files to symlink
items=(commands hooks skills .agent_docs settings.json CLAUDE.md)

for item in "${items[@]}"; do
  source="$SCRIPT_DIR/$item"
  target="$CLAUDE_DIR/$item"

  if [ ! -e "$source" ]; then
    echo "Skipping $item (not found)"
    continue
  fi

  if [ -L "$target" ]; then
    current_target=$(readlink "$target")
    echo "Updating $item symlink. (original symlink: $current_target)"
    rm "$target"
  elif [ -e "$target" ] || [ -d "$target" ]; then
    timestamp=$(date +%Y%m%d_%H%M%S)
    backup="$target.bak.$timestamp"
    echo "Backing up existing $item to $item.bak.$timestamp"
    mv "$target" "$backup"
  fi

  ln -s "$source" "$target"
  echo "Linked: $item to $target"
done

echo ""
echo "Symlinks created in $CLAUDE_DIR"

# --- Install plugins from settings.json ---
SETTINGS="$SCRIPT_DIR/settings.json"

if ! command -v claude &>/dev/null; then
  echo "Claude CLI not found — skipping plugin installation."
  exit 0
fi

if ! command -v jq &>/dev/null; then
  echo "jq not found — skipping plugin installation. Install jq to enable."
  exit 0
fi

if [ ! -f "$SETTINGS" ]; then
  echo "No settings.json found — skipping plugin installation."
  exit 0
fi

echo ""
echo "Installing plugins from settings.json..."

# Add extra marketplaces first
existing_mkts=$(claude plugin marketplace list 2>/dev/null || true)
for name in $(jq -r '.extraKnownMarketplaces // {} | keys[]' "$SETTINGS"); do
  source_arg=$(jq -r ".extraKnownMarketplaces[\"$name\"].source | .url // .repo // empty" "$SETTINGS")
  if [ -z "$source_arg" ]; then
    echo "  Warning: no url/repo for marketplace $name — skipping"
    continue
  fi
  if echo "$existing_mkts" | grep -qE "^[[:space:]]*❯[[:space:]]+$name$"; then
    echo "Marketplace already added: $name"
  else
    echo "Adding marketplace: $name ($source_arg)"
    claude plugin marketplace add "$source_arg" || echo "  Warning: failed to add marketplace $name"
  fi
done

# Get list of already-installed plugins
installed=$(claude plugin list 2>/dev/null || true)

# Install each enabled plugin
for plugin in $(jq -r '.enabledPlugins // {} | to_entries[] | select(.value == true) | .key' "$SETTINGS"); do
  if echo "$installed" | grep -qF "$plugin"; then
    echo "Already installed: $plugin"
  else
    echo "Installing: $plugin"
    claude plugin install "$plugin" || echo "  Warning: failed to install $plugin"
  fi
done

# --- Source local secrets (gitignored) ---
ENV_FILE="$SCRIPT_DIR/.env.local"
if [ -f "$ENV_FILE" ]; then
  set -a
  # shellcheck disable=SC1090
  . "$ENV_FILE"
  set +a
fi

# --- Derive composite secrets ---
# Langfuse MCP uses HTTP transport with Basic auth = base64(public_key:secret_key)
if [ -n "${LANGFUSE_PUBLIC_KEY:-}" ] && [ -n "${LANGFUSE_SECRET_KEY:-}" ]; then
  export LANGFUSE_AUTH_BASIC=$(printf '%s:%s' "$LANGFUSE_PUBLIC_KEY" "$LANGFUSE_SECRET_KEY" | base64 | tr -d '\n')
fi

# --- Install MCP servers from mcp-servers.json ---
MCP_FILE="$SCRIPT_DIR/mcp-servers.json"

if [ ! -f "$MCP_FILE" ]; then
  echo "No mcp-servers.json found — skipping MCP installation."
else
  echo ""
  echo "Installing MCP servers from mcp-servers.json..."

  if ! command -v envsubst &>/dev/null; then
    echo "envsubst not found (install gettext) — skipping MCP installation."
  else
    existing_mcps=$(claude mcp list 2>/dev/null || true)
    for name in $(jq -r '.mcpServers | keys[]' "$MCP_FILE"); do
      if echo "$existing_mcps" | grep -qE "^${name}[[:space:]:]"; then
        echo "MCP already installed: $name"
        continue
      fi
      json=$(jq -c ".mcpServers[\"$name\"]" "$MCP_FILE" | envsubst)
      # Detect unresolved ${VAR} placeholders left after envsubst
      if echo "$json" | grep -q '\${'; then
        missing=$(echo "$json" | grep -oE '\$\{[A-Z_][A-Z0-9_]*\}' | tr '\n' ' ')
        echo "Skipping $name (missing env: $missing — add it to .env.local)"
        continue
      fi
      echo "Adding MCP: $name"
      claude mcp add-json -s user "$name" "$json" || echo "  Warning: failed to add $name"
    done
  fi
fi

echo ""
echo "Done!"
