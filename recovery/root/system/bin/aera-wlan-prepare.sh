#!/system/bin/sh

socket_dir=/data/vendor/wifi/sockets
runtime_socket_dir=/tmp/aera-cnss-sockets

data_partition_mounted() {
    grep -qE '^[^ ]+ /data (ext4|f2fs) ' /proc/mounts
}

wifi_data_ready() {
    if data_partition_mounted; then
        [ -d /data/vendor/wifi ]
    else
        return 0
    fi
}

socket_mount_ready() {
    grep -q " $socket_dir " /proc/mounts || return 1
    source_id=$(stat -Lc '%d:%i' "$runtime_socket_dir") || return 1
    target_id=$(stat -Lc '%d:%i' "$socket_dir") || return 1
    [ "$source_id" = "$target_id" ]
}

remove_socket() {
    if [ -L "$1" ]; then
        echo "AERA WLAN: refusing symlink socket: $1" >&2
        return 1
    fi
    if [ -S "$1" ]; then
        rm -f "$1"
    elif [ -e "$1" ]; then
        echo "AERA WLAN: refusing non-socket file: $1" >&2
        return 1
    fi
}

prepare_sockets() {
    wifi_data_ready || return 1
    [ ! -L "$socket_dir" ] && [ ! -L "$runtime_socket_dir" ] || return 1
    mkdir -p "$socket_dir" "$runtime_socket_dir" || return 1
    chmod 0770 "$runtime_socket_dir" || return 1

    if ! socket_mount_ready; then
        if grep -q " $socket_dir " /proc/mounts; then
            echo "AERA WLAN: unexpected socket mount" >&2
            return 1
        fi
        remove_socket "$socket_dir/cnss_user_server" || return 1
        remove_socket "$socket_dir/cnss_user_client" || return 1
        mount -o bind "$runtime_socket_dir" "$socket_dir" || return 1
    fi

    socket_mount_ready
}

if [ "$1" = "cnss" ]; then
    prepare_sockets || exit 1
    remove_socket "$runtime_socket_dir/cnss_user_server" || exit 1
    remove_socket "$runtime_socket_dir/cnss_user_client" || exit 1
    socket_mount_ready || exit 1
    exec /vendor/bin/cnss-daemon -n -l
fi

if [ "$1" = "load" ]; then
    attempt=0
    while ! wifi_data_ready && [ "$attempt" -lt 15 ]; do
        sleep 1
        attempt=$((attempt + 1))
    done
    prepare_sockets || exit 1
    if [ "$(getprop sys.aera.cnss.data_ready)" != "1" ]; then
        setprop sys.aera.cnss.data_ready 1
    elif [ "$(getprop init.svc.cnss-daemon)" != "running" ]; then
        setprop ctl.start cnss-daemon
    fi
    exit 0
fi

echo "Usage: $0 load|cnss" >&2
exit 1
