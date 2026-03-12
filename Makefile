.PHONY: run start help install check clean

# Default target
.DEFAULT_GOAL := help

# Colors for output
BLUE := \033[0;34m
GREEN := \033[0;32m
YELLOW := \033[1;33m
NC := \033[0m

## run: Start HubSpot Manager (alias: start)
run start:
	@./hubspot-manager.sh

## install: Make script executable and check dependencies
install:
	@echo "$(BLUE)Setting up HubSpot Manager...$(NC)"
	@chmod +x hubspot-manager.sh
	@echo "$(GREEN)✓ Script is now executable$(NC)"
	@$(MAKE) check --no-print-directory

## check: Verify all dependencies are installed
check:
	@echo "$(BLUE)Checking dependencies...$(NC)"
	@command -v jq >/dev/null 2>&1 && echo "$(GREEN)✓ jq is installed$(NC)" || echo "$(YELLOW)✗ jq is missing (brew install jq)$(NC)"
	@command -v hs >/dev/null 2>&1 && echo "$(GREEN)✓ HubSpot CLI is installed$(NC)" || echo "$(YELLOW)✗ HubSpot CLI is missing (npm install -g @hubspot/cli)$(NC)"
	@command -v git >/dev/null 2>&1 && echo "$(GREEN)✓ Git is installed$(NC)" || echo "$(YELLOW)✗ Git is missing (brew install git)$(NC)"

## clean: Remove generated files (db/, paths-config.json, .hsaccount)
clean:
	@echo "$(YELLOW)This will remove:$(NC)"
	@echo "  - db/ (deploy history)"
	@echo "  - paths-config.json (saved paths)"
	@echo "  - .hsaccount (account override)"
	@echo ""
	@read -p "Are you sure? (y/N): " confirm && [ "$$confirm" = "y" ] || [ "$$confirm" = "Y" ] && \
		(rm -rf db/ paths-config.json .hsaccount && echo "$(GREEN)✓ Cleaned$(NC)") || \
		echo "$(BLUE)Cancelled$(NC)"

## reset: Full reset - clean + remove src/ folder
reset: clean
	@echo ""
	@echo "$(YELLOW)This will also remove src/ (all downloaded files)$(NC)"
	@read -p "Are you sure? (y/N): " confirm && [ "$$confirm" = "y" ] || [ "$$confirm" = "Y" ] && \
		(rm -rf src/ && echo "$(GREEN)✓ Source files removed$(NC)") || \
		echo "$(BLUE)Cancelled$(NC)"

## help: Show this help message
help:
	@echo ""
	@echo "$(BLUE)HubSpot Manager$(NC)"
	@echo "==============="
	@echo ""
	@echo "$(GREEN)Usage:$(NC)"
	@echo "  make <target>"
	@echo ""
	@echo "$(GREEN)Targets:$(NC)"
	@grep -E '^## ' $(MAKEFILE_LIST) | sed 's/## /  /'
	@echo ""
