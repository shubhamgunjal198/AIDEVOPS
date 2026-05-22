#!/bin/bash

################################################################################
# VM Health Check Script
# Description: Analyzes the health of a virtual machine based on CPU, memory,
#              and disk space utilization. Supports an 'explain' argument to
#              provide detailed reasoning for the health status.
# Target OS: Ubuntu
# Usage: ./vm_health_check.sh [explain]
################################################################################

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Threshold for health status (percent)
HEALTH_THRESHOLD=60

# Flag to enable detailed explanation
EXPLAIN_MODE=false

# Check for command line arguments
if [ "$1" == "explain" ] || [ "$1" == "--explain" ]; then
    EXPLAIN_MODE=true
fi

################################################################################
# Function: Get CPU Utilization
# Returns: Average CPU utilization percentage over the last minute
################################################################################
get_cpu_utilization() {
    # Get the average load and convert to percentage
    # This uses the 1-minute load average divided by number of CPUs
    local load_avg=$(awk '{print $1}' /proc/loadavg)
    local cpu_count=$(nproc)
    local cpu_usage=$(echo "scale=2; ($load_avg / $cpu_count) * 100" | bc)
    
    # Cap at 100% if it exceeds
    if (( $(echo "$cpu_usage > 100" | bc -l) )); then
        cpu_usage=100
    fi
    
    echo "$cpu_usage"
}

################################################################################
# Function: Get Memory Utilization
# Returns: Memory utilization percentage
################################################################################
get_memory_utilization() {
    # Extract memory information from /proc/meminfo
    local mem_info=$(cat /proc/meminfo | grep -E '^MemTotal|^MemAvailable')
    local mem_total=$(echo "$mem_info" | grep MemTotal | awk '{print $2}')
    local mem_available=$(echo "$mem_info" | grep MemAvailable | awk '{print $2}')
    
    # Calculate used memory
    local mem_used=$((mem_total - mem_available))
    local mem_usage=$(echo "scale=2; ($mem_used / $mem_total) * 100" | bc)
    
    echo "$mem_usage"
}

################################################################################
# Function: Get Disk Space Utilization
# Returns: Disk utilization percentage for root filesystem
################################################################################
get_disk_utilization() {
    # Get disk usage for root filesystem (/)
    local disk_usage=$(df / | tail -1 | awk '{print $5}' | sed 's/%//')
    echo "$disk_usage"
}

################################################################################
# Function: Determine Health Status
# Parameters: CPU%, Memory%, Disk%
# Returns: 0 for healthy, 1 for not healthy
################################################################################
determine_health_status() {
    local cpu=$1
    local memory=$2
    local disk=$3
    
    # Check if any parameter exceeds the threshold
    if (( $(echo "$cpu > $HEALTH_THRESHOLD" | bc -l) )) || \
       (( $(echo "$memory > $HEALTH_THRESHOLD" | bc -l) )) || \
       (( $(echo "$disk > $HEALTH_THRESHOLD" | bc -l) )); then
        return 1  # Not healthy
    else
        return 0  # Healthy
    fi
}

################################################################################
# Function: Print Health Status
# Parameters: CPU%, Memory%, Disk%, Health Status (0 or 1)
################################################################################
print_health_status() {
    local cpu=$1
    local memory=$2
    local disk=$3
    local is_healthy=$4
    
    echo ""
    echo "╔════════════════════════════════════════════════════════════════╗"
    
    if [ $is_healthy -eq 0 ]; then
        echo -e "║ VM Status: ${GREEN}HEALTHY${NC}                                    ║"
    else
        echo -e "║ VM Status: ${RED}NOT HEALTHY${NC}                                  ║"
    fi
    
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "System Resource Utilization:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    
    printf "CPU Utilization:     %6.2f%% ", $cpu
    if (( $(echo "$cpu > $HEALTH_THRESHOLD" | bc -l) )); then
        echo -e "${RED}[CRITICAL]${NC}"
    else
        echo -e "${GREEN}[OK]${NC}"
    fi
    
    printf "Memory Utilization:  %6.2f%% ", $memory
    if (( $(echo "$memory > $HEALTH_THRESHOLD" | bc -l) )); then
        echo -e "${RED}[CRITICAL]${NC}"
    else
        echo -e "${GREEN}[OK]${NC}"
    fi
    
    printf "Disk Utilization:    %6.2f%% ", $disk
    if (( $(echo "$disk > $HEALTH_THRESHOLD" | bc -l) )); then
        echo -e "${RED}[CRITICAL]${NC}"
    else
        echo -e "${GREEN}[OK]${NC}"
    fi
    
    echo ""
}

################################################################################
# Function: Print Detailed Explanation
# Parameters: CPU%, Memory%, Disk%
################################################################################
print_explanation() {
    local cpu=$1
    local memory=$2
    local disk=$3
    
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "Detailed Health Analysis:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    
    echo "📊 CPU Utilization: ${cpu}%"
    if (( $(echo "$cpu > $HEALTH_THRESHOLD" | bc -l) )); then
        echo -e "   ${RED}Status: CRITICAL${NC}"
        echo "   Reason: CPU utilization exceeds the healthy threshold of ${HEALTH_THRESHOLD}%"
        echo "   Action: Consider investigating running processes, stopping unnecessary"
        echo "           services, or upgrading VM resources."
    else
        echo -e "   ${GREEN}Status: NORMAL${NC}"
        echo "   Reason: CPU utilization is within healthy limits (below ${HEALTH_THRESHOLD}%)"
    fi
    echo ""
    
    echo "💾 Memory Utilization: ${memory}%"
    if (( $(echo "$memory > $HEALTH_THRESHOLD" | bc -l) )); then
        echo -e "   ${RED}Status: CRITICAL${NC}"
        echo "   Reason: Memory utilization exceeds the healthy threshold of ${HEALTH_THRESHOLD}%"
        echo "   Action: Check for memory leaks, terminate unnecessary processes, or"
        echo "           increase VM RAM allocation."
    else
        echo -e "   ${GREEN}Status: NORMAL${NC}"
        echo "   Reason: Memory utilization is within healthy limits (below ${HEALTH_THRESHOLD}%)"
    fi
    echo ""
    
    echo "💿 Disk Space Utilization: ${disk}%"
    if (( $(echo "$disk > $HEALTH_THRESHOLD" | bc -l) )); then
        echo -e "   ${RED}Status: CRITICAL${NC}"
        echo "   Reason: Disk utilization exceeds the healthy threshold of ${HEALTH_THRESHOLD}%"
        echo "   Action: Clean up unnecessary files, remove old logs, expand disk space,"
        echo "           or archive older data."
    else
        echo -e "   ${GREEN}Status: NORMAL${NC}"
        echo "   Reason: Disk space is within healthy limits (below ${HEALTH_THRESHOLD}%)"
    fi
    echo ""
    
    echo "ℹ️  Health Threshold: ${HEALTH_THRESHOLD}%"
    echo "   Definition: VM is considered HEALTHY if all metrics are below ${HEALTH_THRESHOLD}%"
    echo "              and NOT HEALTHY if any metric exceeds ${HEALTH_THRESHOLD}%"
    echo ""
}

################################################################################
# Main Script Execution
################################################################################
main() {
    echo ""
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║          VM Health Check Script - Ubuntu System                 ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    
    # Collect system metrics
    CPU=$(get_cpu_utilization)
    MEMORY=$(get_memory_utilization)
    DISK=$(get_disk_utilization)
    
    # Determine health status
    determine_health_status "$CPU" "$MEMORY" "$DISK"
    HEALTH_STATUS=$?
    
    # Print health status
    print_health_status "$CPU" "$MEMORY" "$DISK" "$HEALTH_STATUS"
    
    # Print explanation if requested
    if [ "$EXPLAIN_MODE" = true ]; then
        print_explanation "$CPU" "$MEMORY" "$DISK"
    fi
    
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    
    # Exit with appropriate code
    exit $HEALTH_STATUS
}

# Run main function
main
