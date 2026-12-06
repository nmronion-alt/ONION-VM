
#!/bin/bash
set -Eeuo pipefail

# ==========================================
#              ONION VM
#         Powered by not Mr Onion
# ==========================================

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
WHITE='\033[1;37m'
NC='\033[0m'

VM_DIR="/var/lib/onionvm"

banner() {
    clear 2>/dev/null || true
    echo -e "${CYAN}"
    echo "  ┌────────────────────────────────────────┐"
    echo "  │                                        │"
    echo -e "  │              ${WHITE}ONION VM${CYAN}                 │"
    echo "  │          ADVANCED VIRTUALIZATION       │"
    echo "  │                                        │"
    echo "  └────────────────────────────────────────┘"
    echo -e "${NC}"
    echo -e "       ${WHITE}Powered by not Mr Onion${NC}\n"
}

pause() {
    echo
    read -rp "Press Enter to continue..."
}

fail() {
    echo -e "${RED}[ERROR] $1${NC}"
    exit 1
}

require_number() {
    [[ "$2" =~ ^[0-9]+$ ]] || fail "$1 must be a number."
}

install_dependencies() {
    banner
    echo -e "${BLUE}[INFO] Checking dependencies...${NC}"

    command -v sudo >/dev/null 2>&1 || fail "sudo is required."

    sudo apt-get update -y
    sudo apt-get install -y \
        qemu-system-x86 \
        qemu-utils \
        cloud-image-utils \
        wget curl openssl

    sudo mkdir -p "$VM_DIR"
    echo -e "${GREEN}[OK] Dependencies ready.${NC}"
    sleep 1
}

select_mode() {
    banner
    echo -e "${YELLOW}Select Virtualization Mode:${NC}"
    echo
    echo "  1) KVM Mode (Hardware Acceleration)"
    echo "  2) Non-KVM Mode (TCG Emulation)"
    echo

    read -rp "Choose mode (1-2): " MODE

    case "$MODE" in
        1)
            if [[ ! -e /dev/kvm ]]; then
                fail "KVM is not available. Select Non-KVM mode instead."
            fi
            ACCEL_ARGS=(-enable-kvm -cpu host)
            MODE_NAME="KVM"
            ;;
        2)
            ACCEL_ARGS=(-accel tcg -cpu max)
            MODE_NAME="Non-KVM"
            ;;
        *)
            fail "Invalid virtualization mode."
            ;;
    esac
}

select_resources() {
    banner
    echo -e "${YELLOW}Configure VM Resources:${NC}"
    echo

    read -rp "RAM in MB (Example: 4096): " RAM
    require_number "RAM" "$RAM"
    (( RAM >= 512 )) || fail "Minimum RAM is 512 MB."

    read -rp "CPU Cores (Example: 2): " CORES
    require_number "CPU Cores" "$CORES"
    (( CORES >= 1 )) || fail "At least 1 CPU core is required."

    read -rp "Disk Size in GB (Example: 20): " DISK_SIZE
    require_number "Disk Size" "$DISK_SIZE"
    (( DISK_SIZE >= 5 )) || fail "Minimum disk size is 5 GB."

    read -rp "SSH Host Port [2222]: " SSH_PORT
    SSH_PORT=${SSH_PORT:-2222}
    require_number "SSH Port" "$SSH_PORT"
    (( SSH_PORT >= 1024 && SSH_PORT <= 65535 )) || fail "Invalid SSH port."
}

select_os() {
    banner
    echo -e "${YELLOW}Select Operating System:${NC}"
    echo
    echo "  1) Ubuntu 22.04"
    echo "  2) Ubuntu 24.04"
    echo "  3) Debian 11"
    echo "  4) Debian 12"
    echo

    read -rp "Choose OS (1-4): " OS

    case "$OS" in
        1)
            OS_NAME="ubuntu22"
            IMAGE_URL="https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64.img"
            ;;
        2)
            OS_NAME="ubuntu24"
            IMAGE_URL="https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img"
            ;;
        3)
            OS_NAME="debian11"
            IMAGE_URL="https://cloud.debian.org/images/cloud/bullseye/latest/debian-11-generic-amd64.qcow2"
            ;;
        4)
            OS_NAME="debian12"
            IMAGE_URL="https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2"
            ;;
        *)
            fail "Invalid OS selection."
            ;;
    esac
}

configure_login() {
    echo
    echo -e "${YELLOW}Configure VM Login:${NC}"

    read -rp "Username [onion]: " VM_USER
    VM_USER=${VM_USER:-onion}

    [[ "$VM_USER" =~ ^[a-z_][a-z0-9_-]*$ ]] || fail "Invalid username."

    read -rsp "Set VM Password: " VM_PASS
    echo
    [[ -n "$VM_PASS" ]] || fail "Password cannot be empty."

    PASSWORD_HASH=$(openssl passwd -6 "$VM_PASS")
    unset VM_PASS
}

prepare_disk() {
    DISK_PATH="$VM_DIR/${OS_NAME}.qcow2"
    SEED_PATH="$VM_DIR/${OS_NAME}-seed.iso"

    if [[ ! -f "$DISK_PATH" ]]; then
        echo -e "${BLUE}[INFO] Downloading $OS_NAME image...${NC}"
        sudo wget -c --show-progress "$IMAGE_URL" -O "$DISK_PATH"

        echo -e "${BLUE}[INFO] Expanding disk to ${DISK_SIZE}GB...${NC}"
        sudo qemu-img resize "$DISK_PATH" "${DISK_SIZE}G"
    else
        echo -e "${YELLOW}[INFO] Existing VM disk found. Keeping its current size and data.${NC}"
    fi

    echo -e "${BLUE}[INFO] Creating cloud-init login configuration...${NC}"

    TMP_CONFIG=$(mktemp)
    cat > "$TMP_CONFIG" <<EOF
#cloud-config
users:
  - name: ${VM_USER}
    groups: [sudo]
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    lock_passwd: false
    passwd: '${PASSWORD_HASH}'

ssh_pwauth: true
disable_root: true
EOF

    sudo cloud-localds "$SEED_PATH" "$TMP_CONFIG"
    rm -f "$TMP_CONFIG"
}

start_vm() {
    banner

    echo -e "${GREEN}Starting ONION VM...${NC}"
    echo
    echo " OS:       $OS_NAME"
    echo " Mode:     $MODE_NAME"
    echo " RAM:      ${RAM} MB"
    echo " CPU:      $CORES Cores"
    echo " Disk:     ${DISK_SIZE} GB (new disks only)"
    echo " SSH Port: $SSH_PORT"
    echo " Username: $VM_USER"
    echo
    echo -e "${YELLOW}Stop VM: Press Ctrl+A, then X${NC}"
    echo

    sleep 2

    sudo qemu-system-x86_64 \
        "${ACCEL_ARGS[@]}" \
        -machine q35 \
        -smp "$CORES" \
        -m "$RAM" \
        -drive "file=$DISK_PATH,if=virtio,format=qcow2" \
        -drive "file=$SEED_PATH,media=cdrom,readonly=on" \
        -netdev "user,id=net0,hostfwd=tcp::${SSH_PORT}-:22" \
        -device virtio-net-pci,netdev=net0 \
        -nographic
}

main_menu() {
    banner
    echo -e "${YELLOW}Main Menu:${NC}"
    echo
    echo "  1) Create New VM"
    echo "  0) Exit"
    echo

    read -rp "Enter choice: " CHOICE

    case "$CHOICE" in
        1)
            select_mode
            select_resources
            select_os
            configure_login
            prepare_disk
            start_vm
            ;;
        0)
            echo "Thank you for using ONION VM!"
            exit 0
            ;;
        *)
            echo -e "${RED}Invalid option.${NC}"
            sleep 1
            main_menu
            ;;
    esac
}

install_dependencies
main_menu
