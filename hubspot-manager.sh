#!/bin/bash

# Menu colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m' # No Color

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${PROJECT_ROOT}/hubspot.config.yml"
PATHS_CONFIG_FILE="${PROJECT_ROOT}/paths-config.json"
DB_DIR="${PROJECT_ROOT}/db"
LOCAL_BASE_DIR="${PROJECT_ROOT}/src"
SELECTED_INDEX=0
SELECTED_PATH=""
CURRENT_PORTAL_NAME=""
CURRENT_PORTAL_ID=""
CURRENT_PORTAL_DIR=""
CURRENT_PORTAL_KEY=""

read_portals_from_config() {
    PORTAL_NAMES=()
    PORTAL_IDS=()

    if [ ! -f "$CONFIG_FILE" ]; then
        echo -e "${RED}hubspot.config.yml not found!${NC}"
        return 1
    fi

    local in_portals_section=false
    local current_name=""
    local current_id=""

    while IFS= read -r line || [ -n "$line" ]; do
        if [[ "$line" =~ ^portals: ]]; then
            in_portals_section=true
            continue
        fi

        if [ "$in_portals_section" = true ]; then
            if [[ "$line" =~ ^[[:space:]]*-[[:space:]]*name:[[:space:]]*(.+)$ ]]; then
                current_name="${BASH_REMATCH[1]}"
                current_name="$(echo "$current_name" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
            elif [[ "$line" =~ ^[[:space:]]*name:[[:space:]]*(.+)$ ]]; then
                current_name="${BASH_REMATCH[1]}"
                current_name="$(echo "$current_name" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
            elif [[ "$line" =~ ^[[:space:]]*portalId:[[:space:]]*(.+)$ ]]; then
                current_id="${BASH_REMATCH[1]}"
                current_id="$(echo "$current_id" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"

                if [ -n "$current_name" ] && [ -n "$current_id" ]; then
                    PORTAL_NAMES+=("$current_name")
                    PORTAL_IDS+=("$current_id")
                    current_name=""
                    current_id=""
                fi
            elif [[ "$line" =~ ^[^[:space:]] ]] && [[ ! "$line" =~ ^[[:space:]]*- ]]; then
                in_portals_section=false
            fi
        fi
    done < "$CONFIG_FILE"

    if [ "${#PORTAL_NAMES[@]}" -eq 0 ]; then
        echo -e "${RED}No portals found in hubspot.config.yml${NC}"
        return 1
    fi

    return 0
}

add_new_portal() {
    clear_screen
    print_header "Add New Portal" "Authenticate with HubSpot"

    echo -e "${CYAN}Starting HubSpot authentication...${NC}"
    echo -e "${YELLOW}Follow the instructions to authenticate your portal.${NC}"
    echo ""

    # Check if this is the first setup (no HubSpot config exists)
    local hs_config_dir="${HOME}/.hubspot"
    local hs_config_file="${hs_config_dir}/config"
    local is_first_setup=false
    local auth_command="hs auth"

    if [ ! -f "$hs_config_file" ] && [ ! -f "${CONFIG_FILE}" ]; then
        is_first_setup=true
        auth_command="hs account auth"
        echo -e "${YELLOW}First time setup detected. Using 'hs account auth'...${NC}"
        echo ""
    fi

    if eval "$auth_command"; then
        echo ""
        echo -e "${GREEN}Portal authenticated successfully!${NC}"
        echo ""
        echo -e "${CYAN}Don't forget to add the portal configuration to hubspot.config.yml${NC}"
        echo -e "${CYAN}with the portal name and ID.${NC}"
        pause
        return 0
    else
        echo ""
        echo -e "${RED}Authentication failed.${NC}"

        # If first setup failed, provide helpful message
        if [ "$is_first_setup" = true ]; then
            echo ""
            echo -e "${YELLOW}Troubleshooting tips:${NC}"
            echo "1. Make sure you have the HubSpot CLI installed: npm install -g @hubspot/cli"
            echo "2. Check your internet connection"
            echo "3. Make sure you have access to the HubSpot portal"
        fi

        pause
        return 1
    fi
}

select_portal() {
    read_portals_from_config
    local has_portals=$?

    # Check if there are no portals configured
    if [ $has_portals -ne 0 ] || [ "${#PORTAL_NAMES[@]}" -eq 0 ]; then
        clear_screen
        print_header "Welcome to HubSpot Manager" ""
        echo -e "${YELLOW}No portal connected yet.${NC}"
        echo ""
        read -r -p "Would you like to connect your first portal? (y/N): " response

        if [[ "$response" =~ ^[Yy]$ ]]; then
            if add_new_portal; then
                # Try reading portals again after authentication
                if read_portals_from_config; then
                    # Continue to portal selection
                    :
                else
                    echo ""
                    echo -e "${YELLOW}Please add the portal to hubspot.config.yml and restart.${NC}"
                    pause
                    return 1
                fi
            else
                return 1
            fi
        else
            return 1
        fi
    fi

    local options=()
    local i
    local separator_at

    for ((i = 0; i < ${#PORTAL_NAMES[@]}; i++)); do
        options+=("${PORTAL_NAMES[$i]} (ID: ${PORTAL_IDS[$i]})")
    done

    # Set separator before "Add New Portal"
    separator_at="${#PORTAL_NAMES[@]}"

    options+=("➕ Add New Portal")
    options+=("👋 Exit")

    interactive_menu "Select Portal" "Choose a HubSpot portal to work with" "$separator_at" "${options[@]}"

    # Check if "Add New Portal" was selected
    if [ "$SELECTED_INDEX" -eq "${#PORTAL_NAMES[@]}" ]; then
        if add_new_portal; then
            # Reload portals and call select_portal recursively
            select_portal
            return $?
        else
            return 1
        fi
    fi

    # Check if "Exit" was selected
    if [ "$SELECTED_INDEX" -eq "$((${#PORTAL_NAMES[@]} + 1))" ]; then
        return 1
    fi

    CURRENT_PORTAL_NAME="${PORTAL_NAMES[$SELECTED_INDEX]}"
    CURRENT_PORTAL_ID="${PORTAL_IDS[$SELECTED_INDEX]}"
    CURRENT_PORTAL_KEY="${CURRENT_PORTAL_NAME}-${CURRENT_PORTAL_ID}"
    CURRENT_PORTAL_DIR="${LOCAL_BASE_DIR}/${CURRENT_PORTAL_KEY}"

    # Show loading message
    clear_screen
    print_header "Loading Portal" ""
    echo -e "${CYAN}Switching to portal: ${CURRENT_PORTAL_NAME}...${NC}"

    # Set the HubSpot CLI to use this portal
    if hs accounts use "$CURRENT_PORTAL_NAME" >/dev/null 2>&1; then
        echo -e "${GREEN}✓ Portal activated${NC}"
    else
        echo -e "${YELLOW}⚠ Could not activate portal (continuing anyway)${NC}"
    fi

    echo -e "${CYAN}Initializing workspace...${NC}"
    ensure_db_initialized
    echo -e "${GREEN}✓ Workspace ready${NC}"

    sleep 0.5  # Brief pause so user can see the messages
    return 0
}

ensure_db_initialized() {
    [ -d "$DB_DIR" ] || mkdir -p "$DB_DIR"
    [ -d "$CURRENT_PORTAL_DIR" ] || mkdir -p "$CURRENT_PORTAL_DIR"

    # Initialize paths config file if it doesn't exist
    if [ ! -f "$PATHS_CONFIG_FILE" ]; then
        echo '{"portals":{}}' > "$PATHS_CONFIG_FILE"
    fi

    # Ensure portal key exists in config
    if ! jq -e ".portals[\"$CURRENT_PORTAL_KEY\"]" "$PATHS_CONFIG_FILE" > /dev/null 2>&1; then
        jq ".portals[\"$CURRENT_PORTAL_KEY\"] = {\"paths\": []}" "$PATHS_CONFIG_FILE" > "$PATHS_CONFIG_FILE.tmp" && \
        mv "$PATHS_CONFIG_FILE.tmp" "$PATHS_CONFIG_FILE"
    fi
}

clear_screen() {
    clear
}

pause() {
    echo ""
    read -r -p "Press Enter to continue..."
}

print_header() {
    local title="$1"
    local subtitle="$2"

    echo -e "${BLUE}========================================${NC}"
    echo -e "${WHITE}  ${title}${NC}"
    if [ -n "$CURRENT_PORTAL_NAME" ]; then
        echo -e "${GREEN}  Portal: ${CURRENT_PORTAL_NAME} (${CURRENT_PORTAL_ID})${NC}"
    fi
    if [ -n "$subtitle" ]; then
        echo -e "${CYAN}  ${subtitle}${NC}"
    fi
    echo -e "${BLUE}========================================${NC}"
    echo ""
}

interactive_menu() {
    local title="$1"
    local subtitle="$2"
    local separator_index="$3"
    shift 3
    local options=("$@")
    local selected=0
    local key=""
    local key2=""
    local i option_number

    while true; do
        clear_screen
        print_header "$title" "$subtitle"
        echo -e "${CYAN}Use ↑/↓ and press Enter to confirm.${NC}"
        echo ""

        for ((i = 0; i < ${#options[@]}; i++)); do
            # Add separator before the specified index
            if [ -n "$separator_index" ] && [ "$i" -eq "$separator_index" ]; then
                echo -e "${BLUE}  ────────────────────────────────────${NC}"
            fi

            option_number=$((i + 1))
            if [ "$i" -eq "$selected" ]; then
                echo -e "${GREEN}> ${option_number}) ${options[$i]}${NC}"
            else
                echo "  ${option_number}) ${options[$i]}"
            fi
        done

        IFS= read -rsn1 key
        if [ "$key" = $'\x1b' ]; then
            IFS= read -rsn2 key2
            case "$key2" in
                "[A")
                    selected=$((selected - 1))
                    if [ "$selected" -lt 0 ]; then
                        selected=$((${#options[@]} - 1))
                    fi
                    ;;
                "[B")
                    selected=$((selected + 1))
                    if [ "$selected" -ge "${#options[@]}" ]; then
                        selected=0
                    fi
                    ;;
            esac
        elif [ -z "$key" ] || [ "$key" = $'\n' ]; then
            SELECTED_INDEX="$selected"
            return 0
        fi
    done
}

normalize_remote_path() {
    local raw_path="$1"
    local normalized_path

    normalized_path="$(echo "$raw_path" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"

    if [ -z "$normalized_path" ]; then
        echo ""
        return
    fi

    if [[ "$normalized_path" != /* ]]; then
        normalized_path="/$normalized_path"
    fi

    while [[ "$normalized_path" != "/" && "$normalized_path" == */ ]]; do
        normalized_path="${normalized_path%/}"
    done

    echo "$normalized_path"
}

local_path_from_remote() {
    local remote_path="$1"
    echo "${CURRENT_PORTAL_DIR}${remote_path}"
}

read_saved_paths() {
    SAVED_PATHS=()

    if [ ! -f "$PATHS_CONFIG_FILE" ]; then
        return
    fi

    # Read paths array for current portal using jq
    while IFS= read -r path; do
        if [ -n "$path" ]; then
            SAVED_PATHS+=("$path")
        fi
    done < <(jq -r ".portals[\"$CURRENT_PORTAL_KEY\"].paths[]? // empty" "$PATHS_CONFIG_FILE")
}

is_downloaded_path() {
    local remote_path="$1"
    read_saved_paths
    for path in "${SAVED_PATHS[@]}"; do
        if [ "$path" = "$remote_path" ]; then
            return 0
        fi
    done
    return 1
}

save_downloaded_path() {
    local remote_path="$1"

    if ! is_downloaded_path "$remote_path"; then
        # Add path to portal's paths array if not already present
        jq ".portals[\"$CURRENT_PORTAL_KEY\"].paths += [\"$remote_path\"]" "$PATHS_CONFIG_FILE" > "$PATHS_CONFIG_FILE.tmp" && \
        mv "$PATHS_CONFIG_FILE.tmp" "$PATHS_CONFIG_FILE"
    fi
}

download_path() {
    clear_screen
    print_header "Configure New Path Folder" "Target local root: ./src/${CURRENT_PORTAL_KEY}"
    echo "Enter a HubSpot path to download."
    echo "Go to the Design Manager and copy the folder path and paste below."
    echo ""

    local input_path normalized_path local_path repo_path
    local before_fingerprint after_fingerprint
    local is_first_download=false

    read_saved_paths
    if [ "${#SAVED_PATHS[@]}" -eq 0 ]; then
        is_first_download=true
    fi

    read -r -p "HubSpot path: " input_path
    normalized_path="$(normalize_remote_path "$input_path")"

    if [ -z "$normalized_path" ] || [ "$normalized_path" = "/" ]; then
        echo ""
        echo -e "${RED}Invalid path.${NC}"
        pause
        return
    fi

    local_path="$(local_path_from_remote "$normalized_path")"
    repo_path="$(to_repo_relative_path "$local_path")"
    before_fingerprint=""
    after_fingerprint=""
    mkdir -p "$(dirname "$local_path")"

    echo ""
    echo -e "${YELLOW}Downloading...${NC}"
    echo -e "${YELLOW}Remote: ${normalized_path}${NC}"
    echo -e "${YELLOW}Local:  ${local_path}${NC}"
    echo ""

    if [ "$is_first_download" = true ] && is_git_repo; then
        echo -e "${CYAN}Checking git status...${NC}"
        before_fingerprint="$(git_state_fingerprint_for_path "$repo_path")"
        echo ""
    fi

    if hs cms fetch "$normalized_path" "$local_path" --overwrite; then
        echo ""
        echo -e "${CYAN}Saving path to database...${NC}"
        save_downloaded_path "$normalized_path"
        echo -e "${GREEN}✓ Path downloaded successfully.${NC}"
        if [ "$is_first_download" = true ] && is_git_repo; then
            after_fingerprint="$(git_state_fingerprint_for_path "$repo_path")"
            auto_commit_first_download_if_needed "$repo_path" "$normalized_path" "$before_fingerprint" "$after_fingerprint"
        fi
    else
        echo ""
        echo -e "${RED}Failed to download path.${NC}"
    fi

    pause
}

select_downloaded_path() {
    local action_name="$1"
    local options=()
    local i
    local separator_at

    read_saved_paths

    if [ "${#SAVED_PATHS[@]}" -eq 0 ]; then
        echo -e "${RED}No downloaded paths found. Use 'Configure new path folder' first.${NC}"
        pause
        return 1
    fi

    for ((i = 0; i < ${#SAVED_PATHS[@]}; i++)); do
        options+=("${SAVED_PATHS[$i]}")
    done

    # Set separator before "Update All Paths"
    separator_at="${#SAVED_PATHS[@]}"

    options+=("🔄 Update All Paths")
    options+=("Back")

    interactive_menu "Select Path (${action_name})" "Choose from previously downloaded paths" "$separator_at" "${options[@]}"

    # Check if "Back" was selected
    if [ "$SELECTED_INDEX" -eq "$((${#SAVED_PATHS[@]} + 1))" ]; then
        return 1
    fi

    # Check if "Update All Paths" was selected
    if [ "$SELECTED_INDEX" -eq "${#SAVED_PATHS[@]}" ]; then
        SELECTED_PATH="__UPDATE_ALL__"
        return 0
    fi

    SELECTED_PATH="${SAVED_PATHS[$SELECTED_INDEX]}"
    return 0
}

upgrade_downloaded_path() {
    if ! ensure_downloaded_projects_exist; then
        return
    fi

    if ! select_downloaded_path "Fetch & Update"; then
        return
    fi

    # Check if "Update All Paths" was selected
    if [ "$SELECTED_PATH" = "__UPDATE_ALL__" ]; then
        upgrade_all_paths
        return
    fi

    local remote_path="$SELECTED_PATH"
    local local_path
    local repo_path before_fingerprint after_fingerprint
    local_path="$(local_path_from_remote "$remote_path")"
    repo_path="$(to_repo_relative_path "$local_path")"
    before_fingerprint=""
    after_fingerprint=""

    mkdir -p "$(dirname "$local_path")"
    clear_screen
    echo -e "${YELLOW}Fetching and updating local files...${NC}"
    echo -e "${YELLOW}Remote: ${remote_path}${NC}"
    echo -e "${YELLOW}Local:  ${local_path}${NC}"
    echo ""

    if is_git_repo; then
        echo -e "${CYAN}Checking git status...${NC}"
        before_fingerprint="$(git_state_fingerprint_for_path "$repo_path")"
        echo ""
    fi

    if hs cms fetch "$remote_path" "$local_path" --overwrite; then
        echo ""
        echo -e "${GREEN}Fetch and update completed successfully.${NC}"
        if is_git_repo; then
            after_fingerprint="$(git_state_fingerprint_for_path "$repo_path")"
            offer_commit_for_upgrade_changes "$repo_path" "$before_fingerprint" "$after_fingerprint"
        fi
    else
        echo ""
        echo -e "${RED}Fetch and update failed.${NC}"
    fi

    pause
}

upgrade_all_paths() {
    clear_screen
    print_header "Update All Paths" "Fetch & Update all downloaded paths"

    read_saved_paths
    local total_paths="${#SAVED_PATHS[@]}"

    echo -e "${CYAN}Found ${total_paths} path(s) to update${NC}"
    echo ""

    for path in "${SAVED_PATHS[@]}"; do
        echo -e "${YELLOW}• ${path}${NC}"
    done
    echo ""

    read -r -p "Do you want to update all these paths? (y/N): " confirm

    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
        echo -e "${CYAN}Update cancelled.${NC}"
        pause
        return
    fi

    local success_count=0
    local failed_count=0
    local failed_paths=()
    local portal_repo_path
    portal_repo_path="$(to_repo_relative_path "$CURRENT_PORTAL_DIR")"
    local before_fingerprint=""
    local after_fingerprint=""

    if is_git_repo; then
        echo ""
        echo -e "${CYAN}Checking git status before updates...${NC}"
        before_fingerprint="$(git_state_fingerprint_for_path "$portal_repo_path")"
    fi

    echo ""
    echo -e "${CYAN}Starting updates...${NC}"
    echo ""

    for remote_path in "${SAVED_PATHS[@]}"; do
        local local_path
        local_path="$(local_path_from_remote "$remote_path")"

        echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        echo -e "${YELLOW}Updating: ${remote_path}${NC}"
        echo -e "${CYAN}Local:    ${local_path}${NC}"
        echo ""

        mkdir -p "$(dirname "$local_path")"

        if hs cms fetch "$remote_path" "$local_path" --overwrite; then
            echo -e "${GREEN}✓ Updated successfully${NC}"
            ((success_count++))
        else
            echo -e "${RED}✗ Failed to update${NC}"
            ((failed_count++))
            failed_paths+=("$remote_path")
        fi
        echo ""
    done

    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
    echo -e "${CYAN}═══════════════════════════════════${NC}"
    echo -e "${WHITE}Update Summary${NC}"
    echo -e "${CYAN}═══════════════════════════════════${NC}"
    echo -e "${GREEN}✓ Successful: ${success_count}/${total_paths}${NC}"

    if [ "$failed_count" -gt 0 ]; then
        echo -e "${RED}✗ Failed: ${failed_count}/${total_paths}${NC}"
        echo ""
        echo -e "${RED}Failed paths:${NC}"
        for failed_path in "${failed_paths[@]}"; do
            echo -e "  ${RED}•${NC} ${failed_path}"
        done
    fi

    if is_git_repo && [ "$success_count" -gt 0 ]; then
        after_fingerprint="$(git_state_fingerprint_for_path "$portal_repo_path")"

        if [ "$before_fingerprint" != "$after_fingerprint" ]; then
            echo ""
            echo -e "${YELLOW}Files were modified during the update.${NC}"
            read -r -p "Do you want to commit these changes? (y/N): " should_commit

            if [[ "$should_commit" =~ ^[Yy]$ ]]; then
                read -r -p "Commit message: " commit_message
                if [ -z "$(echo "$commit_message" | tr -d '[:space:]')" ]; then
                    echo -e "${RED}Commit aborted: message cannot be empty.${NC}"
                else
                    if ! git -C "$PROJECT_ROOT" add -A -- "$portal_repo_path"; then
                        echo -e "${RED}Could not stage changes for commit.${NC}"
                    elif git -C "$PROJECT_ROOT" diff --cached --quiet -- "$portal_repo_path"; then
                        echo -e "${CYAN}No staged changes found.${NC}"
                    elif git -C "$PROJECT_ROOT" commit -m "$commit_message" -- "$portal_repo_path"; then
                        echo -e "${GREEN}Commit created successfully.${NC}"
                    else
                        echo -e "${RED}Commit failed.${NC}"
                    fi
                fi
            else
                echo -e "${CYAN}Commit skipped.${NC}"
            fi
        else
            echo ""
            echo -e "${CYAN}No new Git diff detected after updates.${NC}"
        fi
    fi

    pause
}

watch_downloaded_path() {
    if ! ensure_downloaded_projects_exist; then
        return
    fi

    if ! select_downloaded_path "Watch Changes"; then
        return
    fi

    local remote_path="$SELECTED_PATH"
    local local_path
    local_path="$(local_path_from_remote "$remote_path")"

    if [ ! -e "$local_path" ]; then
        clear_screen
        echo -e "${RED}Local path not found:${NC} ${local_path}"
        echo -e "${YELLOW}Run 'Fetch and Update Local' first to download it again.${NC}"
        pause
        return
    fi

    clear_screen
    echo -e "${YELLOW}Starting watch...${NC}"
    echo -e "${YELLOW}Local:  ${local_path}${NC}"
    echo -e "${YELLOW}Remote: ${remote_path}${NC}"
    echo -e "${YELLOW}Press Ctrl+C to stop.${NC}"
    echo ""

    hs cms watch "$local_path" "$remote_path"

    echo ""
    echo -e "${GREEN}Watch stopped.${NC}"
    pause
}

deploy_changes() {
    if ! is_git_repo; then
        clear_screen
        print_header "Deploy Changes" ""
        echo -e "${RED}This feature requires Git to detect changes.${NC}"
        echo "Initialize a git repository first."
        pause
        return
    fi

    if ! ensure_downloaded_projects_exist; then
        return
    fi

    # Get the relative path of the portal directory from project root
    local portal_relative_path
    portal_relative_path="$(to_repo_relative_path "$CURRENT_PORTAL_DIR")"

    # Get modified files in the current portal directory
    local modified_files=()
    while IFS= read -r file; do
        if [ -n "$file" ]; then
            modified_files+=("$file")
        fi
    done < <(git -C "$PROJECT_ROOT" -c core.quotepath=false diff --name-only -- "$portal_relative_path" 2>/dev/null)

    # Also get staged files
    while IFS= read -r file; do
        if [ -n "$file" ]; then
            # Check if not already in modified_files
            local already_added=false
            for existing in "${modified_files[@]}"; do
                if [ "$existing" = "$file" ]; then
                    already_added=true
                    break
                fi
            done
            if [ "$already_added" = false ]; then
                modified_files+=("$file")
            fi
        fi
    done < <(git -C "$PROJECT_ROOT" -c core.quotepath=false diff --cached --name-only -- "$portal_relative_path" 2>/dev/null)

    clear_screen
    print_header "Deploy Changes" "Upload modified files to HubSpot"

    if [ "${#modified_files[@]}" -eq 0 ]; then
        echo -e "${YELLOW}No modified files detected in the current portal.${NC}"
        pause
        return
    fi

    echo -e "${CYAN}Modified files (${#modified_files[@]}):${NC}"
    echo ""
    for file in "${modified_files[@]}"; do
        echo -e "  ${YELLOW}•${NC} $file"
    done
    echo ""

    read -r -p "Do you want to deploy these changes? (y/N): " confirm

    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
        echo -e "${CYAN}Deploy cancelled.${NC}"
        pause
        return
    fi

    echo ""
    read -r -p "Enter a commit message: " commit_message

    if [ -z "$(echo "$commit_message" | tr -d '[:space:]')" ]; then
        echo -e "${RED}Deploy aborted: commit message cannot be empty.${NC}"
        pause
        return
    fi

    # Prepare full commit message with portal name
    local full_commit_message="${CURRENT_PORTAL_NAME}: ${commit_message}"

    echo ""
    echo -e "${CYAN}Deploying changes to HubSpot...${NC}"
    echo ""

    local upload_success=true
    local uploaded_count=0
    local failed_files=()

    for file in "${modified_files[@]}"; do
        # Convert repo-relative path to absolute path
        local absolute_file="${PROJECT_ROOT}/${file}"

        # Check if file exists
        if [ ! -f "$absolute_file" ]; then
            echo -e "${RED}File not found: ${file}${NC}"
            failed_files+=("$file")
            upload_success=false
            echo ""
            continue
        fi

        # Get the remote path by removing the portal directory prefix
        local remote_path="${file#$portal_relative_path}"

        # Remove leading slash if present (will add it back consistently)
        remote_path="${remote_path#/}"

        # Ensure remote path starts with /
        remote_path="/${remote_path}"

        echo -e "${YELLOW}Uploading: ${file}${NC}"
        echo -e "${CYAN}  → Remote path: ${remote_path}${NC}"

        # Capture output for debugging
        local upload_output
        upload_output=$(hs cms upload "$absolute_file" "$remote_path" 2>&1)
        local upload_exit_code=$?

        if [ $upload_exit_code -eq 0 ] || echo "$upload_output" | grep -qi "uploaded\|success"; then
            echo -e "${GREEN}✓ Uploaded successfully${NC}"
            ((uploaded_count++))
        else
            echo -e "${RED}✗ Failed to upload${NC}"
            if [ -n "$upload_output" ]; then
                echo -e "${RED}  Error: ${upload_output}${NC}"
            fi
            failed_files+=("$file")
            upload_success=false
        fi
        echo ""
    done

    echo ""
    echo -e "${CYAN}═══════════════════════════════════${NC}"

    if [ "$upload_success" = true ]; then
        echo -e "${GREEN}All files uploaded successfully! (${uploaded_count}/${#modified_files[@]})${NC}"
        echo ""
        echo -e "${CYAN}Committing changes to Git...${NC}"

        if git -C "$PROJECT_ROOT" add -A -- "$portal_relative_path" && \
           git -C "$PROJECT_ROOT" commit -m "$full_commit_message" -- "$portal_relative_path"; then
            echo -e "${GREEN}✓ Changes committed successfully!${NC}"
            echo -e "${CYAN}Commit: ${full_commit_message}${NC}"
        else
            echo -e "${RED}Failed to commit changes.${NC}"
        fi
    else
        echo -e "${YELLOW}Partial deployment: ${uploaded_count}/${#modified_files[@]} files uploaded${NC}"
        echo ""
        if [ "${#failed_files[@]}" -gt 0 ]; then
            echo -e "${RED}Failed files:${NC}"
            for failed in "${failed_files[@]}"; do
                echo -e "  ${RED}✗${NC} $failed"
            done
        fi
        echo ""
        echo -e "${YELLOW}Commit skipped due to upload failures.${NC}"
    fi

    pause
}

show_main_menu() {
    :
}

is_git_repo() {
    git -C "$PROJECT_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1
}

to_repo_relative_path() {
    local absolute_path="$1"
    if [[ "$absolute_path" == "$PROJECT_ROOT/"* ]]; then
        echo "${absolute_path#$PROJECT_ROOT/}"
    else
        echo "$absolute_path"
    fi
}

git_state_fingerprint_for_path() {
    local repo_path="$1"
    local tracked_diff_hash staged_diff_hash untracked_manifest untracked_hash file_path file_hash

    tracked_diff_hash="$(git -C "$PROJECT_ROOT" -c core.quotepath=false diff -- "$repo_path" | shasum | awk '{print $1}')"
    staged_diff_hash="$(git -C "$PROJECT_ROOT" -c core.quotepath=false diff --cached -- "$repo_path" | shasum | awk '{print $1}')"

    untracked_manifest=""
    while IFS= read -r file_path; do
        if [ -f "${PROJECT_ROOT}/${file_path}" ]; then
            file_hash="$(shasum "${PROJECT_ROOT}/${file_path}" | awk '{print $1}')"
            untracked_manifest="${untracked_manifest}${file_hash} ${file_path}"$'\n'
        else
            untracked_manifest="${untracked_manifest}MISSING ${file_path}"$'\n'
        fi
    done < <(git -C "$PROJECT_ROOT" -c core.quotepath=false ls-files --others --exclude-standard -- "$repo_path" | sort)
    untracked_hash="$(printf "%s" "$untracked_manifest" | shasum | awk '{print $1}')"

    printf "%s|%s|%s" "$tracked_diff_hash" "$staged_diff_hash" "$untracked_hash"
}

offer_commit_for_upgrade_changes() {
    local repo_path="$1"
    local before_fingerprint="$2"
    local after_fingerprint="$3"
    local should_commit commit_message

    if [ "$before_fingerprint" = "$after_fingerprint" ]; then
        echo ""
        echo -e "${CYAN}No new Git diff detected after this fetch and update.${NC}"
        return
    fi

    echo ""
    echo -e "${YELLOW}New files were modified after fetch and update.${NC}"
    read -r -p "Do you want to commit these changes? (y/N): " should_commit

    if [[ ! "$should_commit" =~ ^[Yy]$ ]]; then
        echo -e "${CYAN}Commit skipped.${NC}"
        return
    fi

    read -r -p "Commit message: " commit_message
    if [ -z "$(echo "$commit_message" | tr -d '[:space:]')" ]; then
        echo -e "${RED}Commit aborted: message cannot be empty.${NC}"
        return
    fi

    if ! git -C "$PROJECT_ROOT" add -A -- "$repo_path"; then
        echo -e "${RED}Could not stage changes for commit.${NC}"
        return
    fi

    if git -C "$PROJECT_ROOT" diff --cached --quiet -- "$repo_path"; then
        echo -e "${CYAN}No staged changes found for ${repo_path}.${NC}"
        return
    fi

    if git -C "$PROJECT_ROOT" commit -m "$commit_message" -- "$repo_path"; then
        echo -e "${GREEN}Commit created successfully.${NC}"
    else
        echo -e "${RED}Commit failed.${NC}"
    fi
}

auto_commit_first_download_if_needed() {
    local repo_path="$1"
    local remote_path="$2"
    local before_fingerprint="$3"
    local after_fingerprint="$4"
    local suggested_message

    if [ "$before_fingerprint" = "$after_fingerprint" ]; then
        echo -e "${CYAN}No new Git diff detected for initial download.${NC}"
        return
    fi

    suggested_message="chore(hubspot): init local download ${remote_path}"
    echo ""
    echo -e "${YELLOW}First download detected. Auto-committing with suggested message:${NC}"
    echo -e "${CYAN}${suggested_message}${NC}"

    if ! git -C "$PROJECT_ROOT" add -A -- "$repo_path"; then
        echo -e "${RED}Could not stage initial download changes.${NC}"
        return
    fi

    if git -C "$PROJECT_ROOT" diff --cached --quiet -- "$repo_path"; then
        echo -e "${CYAN}No staged changes found for ${repo_path}.${NC}"
        return
    fi

    if git -C "$PROJECT_ROOT" commit -m "$suggested_message" -- "$repo_path"; then
        echo -e "${GREEN}Initial download committed successfully.${NC}"
    else
        echo -e "${RED}Initial download commit failed.${NC}"
    fi
}

ensure_downloaded_projects_exist() {
    read_saved_paths
    if [ "${#SAVED_PATHS[@]}" -eq 0 ]; then
        clear_screen
        print_header "Action Blocked" ""
        echo -e "${RED}No downloaded projects found yet.${NC}"
        echo "Run 'Configure new path folder' first."
        pause
        return 1
    fi
    return 0
}

show_helper() {
    while true; do
        interactive_menu \
            "Helper" \
            "Quick reference for paths and commands" \
            "" \
            "Quick Start" \
            "Path Examples" \
            "Flow Overview" \
            "Back"

        case "$SELECTED_INDEX" in
            0)
                clear_screen
                print_header "Quick Start" ""
                echo "1. Select a portal from hubspot.config.yml"
                echo "2. Select 'Configure new path folder'."
                echo "3. Input a HubSpot remote path."
                if [ -n "$CURRENT_PORTAL_DIR" ]; then
                    echo "4. The script downloads it inside ${CURRENT_PORTAL_DIR}."
                else
                    echo "4. The script downloads it inside src/{portal-name}-{portal-id}/."
                fi
                echo "5. Use Upgrade or Watch from saved paths."
                pause
                ;;
            1)
                clear_screen
                print_header "Path Examples" ""
                if [ -n "$CURRENT_PORTAL_NAME" ]; then
                    echo "Remote input: /kaysun/modules/ksn-faq-accordion.module"
                    echo "Local output: ${CURRENT_PORTAL_DIR}/kaysun/modules/ksn-faq-accordion.module"
                    echo ""
                    echo "Remote input: /kaysun/kaysun-theme"
                    echo "Local output: ${CURRENT_PORTAL_DIR}/kaysun/kaysun-theme"
                    echo ""
                    echo "Each portal has its own folder: src/{portal-name}-{portal-id}/"
                else
                    echo "Select a portal first to see path examples."
                fi
                pause
                ;;
            2)
                clear_screen
                print_header "Flow Overview" ""
                echo "1. Select a portal (from hubspot.config.yml)"
                echo "   Each portal has its own folder and saved paths."
                echo ""
                echo "2. Configure new path folder:"
                echo "   Downloads and stores the remote path in history."
                echo ""
                echo "3. Fetch and update local:"
                echo "   Select one saved path and run fetch --overwrite."
                echo ""
                echo "4. Watch changes:"
                echo "   Select one saved path and sync local changes live."
                echo ""
                echo "5. Deploy changes:"
                echo "   Upload modified files to HubSpot and commit changes."
                echo ""
                echo "6. Change portal:"
                echo "   Switch to work with a different HubSpot portal."
                pause
                ;;
            3)
                return
                ;;
        esac
    done
}

main() {
    # Show initial loading
    clear_screen
    echo -e "${CYAN}Loading HubSpot Manager...${NC}"
    sleep 0.3

    # First, select a portal
    if ! select_portal; then
        clear_screen
        echo -e "${GREEN}Bye.${NC}"
        exit 0
    fi

    local menu_options=(
        "📁 Configure new path folder"
        "⬇️  Fetch and Update Local"
        "👀 Watch changes"
        "🚀 Deploy changes"
        "🔄 Change Portal"
        "❓ Helper"
        "👋 Exit"
    )

    while true; do
        read_saved_paths
        interactive_menu \
            "HubSpot Path Manager" \
            "Saved paths: ${#SAVED_PATHS[@]}" \
            "4" \
            "${menu_options[@]}"

        case "$SELECTED_INDEX" in
            0)
                download_path
                ;;
            1)
                upgrade_downloaded_path
                ;;
            2)
                watch_downloaded_path
                ;;
            3)
                deploy_changes
                ;;
            4)
                if ! select_portal; then
                    clear_screen
                    echo -e "${GREEN}Bye.${NC}"
                    exit 0
                fi
                ;;
            5)
                show_helper
                ;;
            6)
                clear_screen
                echo -e "${GREEN}Bye.${NC}"
                exit 0
                ;;
        esac
    done
}

main
