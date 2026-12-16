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
    if [ -z "$SUPERVISOR_TOKEN" ]; then
        return 0
    fi

    local response
    response=$(curl -s --max-time 5 \
        -H "Authorization: Bearer ${SUPERVISOR_TOKEN}" \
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
