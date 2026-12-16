#!/bin/bash
# Fill in the MQTT login from Home Assistant's MQTT service (the Mosquitto
# app) when the user left mqtt_username empty and kept the default broker.
# Uses the Supervisor services API, which the add-on may call because
# config.yaml declares `services: mqtt:want`. Sourced by run.sh.
# Never overrides a username or a custom broker the user set.

mqtt_from_supervisor() {
    if [ -n "$MQTT_USERNAME" ] && [ "$MQTT_USERNAME" != "null" ]; then
        return 0
    fi
    case "$MQTT_BROKER" in
        ""|null|core-mosquitto) ;;
        *) return 0 ;;
    esac
    # s6-overlay (/init) does not pass the container environment to run.sh,
    # it keeps it in /run/s6/container_environment instead.
    local token="${SUPERVISOR_TOKEN:-}"
    if [ -z "$token" ] && [ -r /run/s6/container_environment/SUPERVISOR_TOKEN ]; then
        token=$(cat /run/s6/container_environment/SUPERVISOR_TOKEN)
    fi
    if [ -z "$token" ]; then
        echo "MQTT: no login set and no Supervisor token to ask Home Assistant for one"
        return 0
    fi

    local response
    response=$(curl -s --max-time 5 \
        -H "Authorization: Bearer ${token}" \
        http://supervisor/services/mqtt 2>/dev/null) || response=""

    if [ "$(echo "$response" | jq -r '.result // empty' 2>/dev/null)" != "ok" ]; then
        echo "MQTT: no login set and Home Assistant has no MQTT service to provide one;"
        echo "      set mqtt_username/mqtt_password, or install the Mosquitto broker app"
        return 0
    fi

    MQTT_BROKER=$(echo "$response" | jq -r '.data.host // "core-mosquitto"')
    MQTT_PORT=$(echo "$response" | jq -r '.data.port // 1883')
    MQTT_USERNAME=$(echo "$response" | jq -r '.data.username // empty')
    MQTT_PASSWORD=$(echo "$response" | jq -r '.data.password // empty')
    export MQTT_BROKER MQTT_PORT MQTT_USERNAME MQTT_PASSWORD
    echo "MQTT: using the login provided by Home Assistant (${MQTT_BROKER}:${MQTT_PORT})"
}
