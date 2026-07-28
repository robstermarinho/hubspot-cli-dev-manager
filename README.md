# HubSpot Manager

> **⚠️ Archived / no longer maintained.** Use [hs-dev-manager](https://github.com/robstermarinho/hs-dev-manager) instead — better option, actively maintained.

A command-line tool for managing HubSpot CMS files locally. Download, watch, and deploy HubSpot Design Manager assets with an interactive terminal interface.

## Purpose

HubSpot Manager simplifies the workflow of working with HubSpot CMS files by providing:

- **Multi-portal support** - Work with multiple HubSpot accounts from a single project
- **Local file management** - Download and organize Design Manager files locally
- **Live sync** - Watch for local changes and automatically upload to HubSpot
- **Git integration** - Automatic commit tracking for all changes
- **Deploy history** - Track all deployments with detailed logs

## Requirements

### Dependencies

| Dependency | Description | Installation |
|------------|-------------|--------------|
| **jq** | JSON processor for config management | `brew install jq` |
| **HubSpot CLI** | Official HubSpot command-line interface | `npm install -g @hubspot/cli` |
| **Git** | Version control (optional but recommended) | `brew install git` |

### System Requirements

- macOS or Linux (Bash 4.0+)
- Terminal with arrow key support

## Installation

1. Clone or download this repository:
   ```bash
   git clone <repository-url>
   cd manager
   ```

2. Install and run using Make:
   ```bash
   make install   # Setup and check dependencies
   make run       # Start the manager
   ```

   Or manually:
   ```bash
   chmod +x hubspot-manager.sh
   ./hubspot-manager.sh
   ```

### Make Commands

| Command | Description |
|---------|-------------|
| `make run` | Start HubSpot Manager |
| `make install` | Make script executable and check dependencies |
| `make check` | Verify all dependencies are installed |
| `make clean` | Remove generated files (db/, paths-config.json) |
| `make reset` | Full reset including src/ folder |
| `make help` | Show all available commands |

## Quick Start

1. **First run** - The script will prompt you to authenticate with HubSpot if no accounts are configured
2. **Select a portal** - Choose from your authenticated HubSpot accounts
3. **Configure a path** - Enter a HubSpot Design Manager path to download (e.g., `/my-theme`)
4. **Start working** - Use watch mode to sync changes or deploy when ready

## Features

### Main Menu Options

| Option | Description |
|--------|-------------|
| **Configure new path folder** | Download a new path from HubSpot Design Manager |
| **Fetch and Update Local** | Pull latest changes from HubSpot to local files |
| **Watch changes** | Live sync local changes to HubSpot |
| **Deploy changes** | Upload modified files and commit to Git |
| **Deploy history** | View past deployments with details |
| **Remove saved path** | Remove a path from tracking (optionally delete files) |
| **Change Portal** | Switch to a different HubSpot account |
| **Helper** | Quick reference and documentation |

### Configuration Sources

The script reads HubSpot accounts from multiple sources (in priority order):

1. **Global config** - `~/.hscli/config.yml` (recommended)
2. **Legacy project config** - `./hubspot.config.yml`
3. **Archived config** - `./archived.hubspot.config.yml`

### Project Structure

```
manager/
├── hubspot-manager.sh      # Main script
├── paths-config.json       # Saved paths per portal
├── db/
│   └── deploy-history.json # Deployment history
└── src/
    └── {portal-name}-{portal-id}/
        └── {downloaded-paths}/
```

## Usage Examples

### Download a theme
```
HubSpot path: /my-company/theme
```

### Download a specific module
```
HubSpot path: /my-company/modules/my-module.module
```

### Typical workflow
1. Configure and download a path
2. Make changes in your local editor
3. Use "Watch changes" for live preview
4. Press `Ctrl+C` to stop watching
5. Deploy changes with a commit message

## Git Integration

When running in a Git repository, HubSpot Manager provides:

- **Auto-commit on first download** - Initial downloads are committed automatically
- **Commit prompts** - After fetching updates, you're prompted to commit changes
- **Deploy commits** - Successful deploys are committed with your message
- **Change detection** - Only modified files are uploaded during deploy

## Deploy File Filter

During deploy, the following files are automatically ignored:

| Pattern | Description |
|---------|-------------|
| `.DS_Store` | macOS folder metadata |
| `*.backup`, `*.bak` | Backup files |
| `*.tmp`, `*.temp` | Temporary files |
| `*.swp`, `*.swo`, `*~` | Editor swap files |
| `Thumbs.db` | Windows thumbnail cache |
| `.git`, `.gitignore`, `.gitkeep` | Git files |
| `*.log` | Log files |

These files will be shown as "ignored" during deploy but won't be uploaded to HubSpot.

## Troubleshooting

### "Missing required dependencies"
Install the missing dependencies:
```bash
brew install jq
npm install -g @hubspot/cli
```

### "No HubSpot accounts found"
Authenticate with HubSpot:
```bash
hs account auth
```

### Authentication fails
1. Ensure you have the latest HubSpot CLI: `npm install -g @hubspot/cli`
2. Check your internet connection
3. Verify you have access to the HubSpot portal

## License

MIT License
