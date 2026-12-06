
#!/bin/bash

# ==========================================
#             ONION VM
#        Powered by not Mr Onion
# ==========================================

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
WHITE='\033[1;37m'
MAGENTA='\033[0;35m'
NC='\033[0m'

STORAGE_DIR="/var/lib/onionvm"
SESSION_PREFIX="onion_"

show_branding_banner() {
    echo -e "${CYAN}┌────────────────────────────────────────┐${NC}"
    echo -e "${CYAN}│                                        │${NC}"
    echo -e "${CYAN}│              ${WHITE}🧅 ONION VM${CYAN}                │${NC}"
    echo -e "${CYAN}│          ${WHITE}ADVANCED HOSTING${CYAN}              │${NC}"
    echo -e "${CYAN}│                                        │${NC}"
    echo -e "${CYAN}└────────────────────────────────────────┘${NC}"
    echo -e "       ${WHITE}⚡ Powered by not Mr Onion${NC}\n"
}

pause_menu() {
    echo
    read -rp "👉 Press Enter to continue..."
}

validate_vm_name() {
    [[ "$1" =~ ^[a-zA-Z0-9_-]+$ ]] && [[ ${#1} -le 40 ]]
}

session_running() {
    sudo screen -list 2>/dev/null |
        grep -qE "[0-9]+\.${SESSION_PREFIX}${1}[[:space:]]"
}

init_system_check() {
    if ! command -v qemu-system-x86_64 >/dev/null 2>&1 ||
       ! command -v screen >/dev/null 2>&1; then

        echo -e "🔧 ${BLUE}[INFO]${NC} Installing QEMU Emulation Toolkit..."

        sudo apt-get update -y &&
        sudo apt-get install -y \
            qemu-system-x86 \
            qemu-utils \
            wget curl screen
    fi

    sudo mkdir -p "$STORAGE_DIR"
}

show_main_menu() {
    clear
    show_branding_banner

    echo -e "📋 ${YELLOW}Main Menu:${NC}"
    echo
    echo -e " ${GREEN}1)${NC} 🆕 Create a new VM"
    echo -e " ${GREEN}2)${NC} 📜 List Created VMs"
    echo -e " ${GREEN}3)${NC} 🛑 Stop a Running VM"
    echo -e " ${GREEN}4)${NC} 🚀 Start a Stopped VM"
    echo -e " ${GREEN}5)${NC} ❌ Delete a VM"
    echo -e " ${RED}0)${NC} 👋 Exit"
    echo

    echo -ne "🎯 ${RED}[INPUT]${NC} Enter your choice: "
    read -r main_choice

    case "$main_choice" in
        1) show_os_menu ;;
        2) list_vms ;;
        3) stop_vm ;;
        4) start_vm ;;
        5) delete_vm ;;
        0)
            echo -e "\n👋 Thank you for using ONION VM!"
            exit 0
            ;;
        *)
            echo -e "\n❌ Invalid option."
            sleep 1
            show_main_menu
            ;;
    esac
}

deploy_qemu_vm() {
    local os_label="$1"
    local image_url="$2"

    echo
    echo -ne "💾 Enter a custom unique VM name (e.g. myvm1): "
    read -r vm_name

    if [[ -z "$vm_name" ]]; then
        vm_name="${os_label}_vm"
    fi

    if ! validate_vm_name "$vm_name"; then
        echo -e "${RED}❌ Invalid VM name. Use letters, numbers, _ or - only.${NC}"
        pause_menu
        show_main_menu
        return
    fi

    local disk_path="${STORAGE_DIR}/${vm_name}.qcow2"

    if session_running "$vm_name"; then
        echo -e "${RED}❌ VM '$vm_name' is already running!${NC}"
        pause_menu
        show_main_menu
        return
    fi

    if [[ -f "$disk_path" ]]; then
        echo -e "${RED}❌ A VM with this name already exists!${NC}"
        pause_menu
        show_main_menu
        return
    fi

    echo
    echo -e "⏳ ${CYAN}Setting up ${WHITE}$vm_name${NC}"
    echo -e "⚡ Powered by not Mr Onion"
    echo

    echo -e "📦 ${BLUE}[INFO]${NC} Downloading OS image..."

    if ! sudo wget -q --show-progress "$image_url" -O "$disk_path"; then
        sudo rm -f "$disk_path"
        echo -e "${RED}❌ Image download failed!${NC}"
        pause_menu
        show_main_menu
        return
    fi

    echo -e "💾 ${BLUE}[INFO]${NC} Expanding disk by 20GB..."

    if ! sudo qemu-img resize "$disk_path" +20G; then
        echo -e "${RED}❌ Disk resize failed!${NC}"
        pause_menu
        show_main_menu
        return
    fi

    echo
    echo -e "🚀 ${BLUE}[INFO]${NC} Launching VM in background..."

    if sudo screen -dmS "${SESSION_PREFIX}${vm_name}" \
        qemu-system-x86_64 \
        -hda "$disk_path" \
        -m 32G \
        -nographic \
        -netdev user,id=net0,hostfwd=tcp::2222-:22 \
        -device e1000,netdev=net0 \
        -accel tcg; then

        echo
        echo -e "${GREEN}✓ VM $vm_name initiated successfully!${NC}"
        echo -e "${CYAN}📌 SSH Port: 2222${NC}"
        echo -e "${CYAN}📌 RAM: 32GB${NC}"
    else
        echo -e "${RED}❌ Failed to launch VM.${NC}"
    fi

    sleep 2
    show_main_menu
}

list_vms() {
    clear
    show_branding_banner

    echo -e "📜 ${YELLOW}ONION VM - Virtual Machines${NC}"
    echo -e "------------------------------------------------"

    shopt -s nullglob
    local files=("$STORAGE_DIR"/*.qcow2)

    if [[ ${#files[@]} -eq 0 ]]; then
        echo -e "   No VMs found."
    else
        printf "%-25s %-15s\n" "VM Name" "Status"
        printf "%-25s %-15s\n" "-------" "------"

        for f in "${files[@]}"; do
            local name
            name=$(basename "$f" .qcow2)

            if session_running "$name"; then
                printf "%-25s ${GREEN}%-15s${NC}\n" "$name" "RUNNING"
            else
                printf "%-25s ${RED}%-15s${NC}\n" "$name" "STOPPED"
            fi
        done
    fi

    echo -e "------------------------------------------------"
    pause_menu
    show_main_menu
}

stop_vm() {
    echo
    echo -ne "🛑 Enter VM name to STOP: "
    read -r vm_name

    if ! validate_vm_name "$vm_name"; then
        echo -e "${RED}❌ Invalid VM name.${NC}"
    elif session_running "$vm_name"; then
        sudo screen -S "${SESSION_PREFIX}${vm_name}" -X quit
        echo -e "${GREEN}✓ VM $vm_name stopped successfully.${NC}"
    else
        echo -e "${RED}❌ VM is not running or doesn't exist.${NC}"
    fi

    sleep 2
    show_main_menu
}

start_vm() {
    echo
    echo -ne "🚀 Enter VM name to START: "
    read -r vm_name

    if ! validate_vm_name "$vm_name"; then
        echo -e "${RED}❌ Invalid VM name.${NC}"
        sleep 2
        show_main_menu
        return
    fi

    local disk_path="${STORAGE_DIR}/${vm_name}.qcow2"

    if [[ -f "$disk_path" ]]; then
        if session_running "$vm_name"; then
            echo -e "${YELLOW}⚠️ VM is already running!${NC}"
        else
            sudo screen -dmS "${SESSION_PREFIX}${vm_name}" \
                qemu-system-x86_64 \
                -hda "$disk_path" \
                -m 32G \
                -nographic \
                -netdev user,id=net0,hostfwd=tcp::2222-:22 \
                -device e1000,netdev=net0 \
                -accel tcg

            echo -e "${GREEN}✓ VM $vm_name started successfully!${NC}"
        fi
    else
        echo -e "${RED}❌ Disk image not found!${NC}"
    fi

    sleep 2
    show_main_menu
}

delete_vm() {
    echo
    echo -ne "❌ Enter VM name to DELETE: "
    read -r vm_name

    if ! validate_vm_name "$vm_name"; then
        echo -e "${RED}❌ Invalid VM name.${NC}"
        sleep 2
        show_main_menu
        return
    fi

    local disk_path="${STORAGE_DIR}/${vm_name}.qcow2"

    if [[ -f "$disk_path" ]]; then
        echo
        echo -e "${RED}⚠️ WARNING: This will permanently delete the VM disk and its data!${NC}"
        read -rp "Type YES to confirm deletion: " confirm

        if [[ "$confirm" == "YES" ]]; then
            if session_running "$vm_name"; then
                sudo screen -S "${SESSION_PREFIX}${vm_name}" -X quit
            fi

            sudo rm -f -- "$disk_path"
            echo -e "${GREEN}✓ VM $vm_name deleted completely.${NC}"
        else
            echo -e "${YELLOW}Deletion cancelled.${NC}"
        fi
    else
        echo -e "${RED}❌ VM not found.${NC}"
    fi

    sleep 2
    show_main_menu
}

show_os_menu() {
    clear
    show_branding_banner

    echo -e "🌐 ${BLUE}[INFO]${NC} Select an OS template:"
    echo
    echo -e " ${GREEN}1)${NC} 🐧 Ubuntu 22.04"
    echo -e " ${GREEN}2)${NC} 🐧 Ubuntu 24.04"
    echo -e " ${GREEN}3)${NC} 🌀 Debian 12"
    echo -e " ${GREEN}4)${NC} 🖥️ Proxmox VE (Debian base image)"
    echo -e " ${RED}0)${NC} ↩️ Back"
    echo

    echo -ne "🎯 ${RED}[INPUT]${NC} Enter your choice: "
    read -r os_choice

    case "$os_choice" in
        1)
            deploy_qemu_vm "ubuntu22" \
            "https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64-disk-kvm.img"
            ;;
        2)
            deploy_qemu_vm "ubuntu24" \
            "https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img"
            ;;
        3)
            deploy_qemu_vm "debian12" \
            "https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2"
            ;;
        4)
            deploy_qemu_vm "proxmox" \
            "https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2"
            ;;
        0)
            show_main_menu
            ;;
        *)
            echo -e "❌ Invalid choice!"
            sleep 1
            show_os_menu
            ;;
    esac
}

# ==========================================
#              START ONION VM
# ==========================================

init_system_check
show_main_menu
