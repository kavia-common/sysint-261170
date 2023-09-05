#!/bin/sh
. /etc/device.properties

if [ "$DEVICE_NAME" == "XiOne" ] || [ "$DEVICE_NAME" == "XiOne-SCB" ]; then
    if [ ! -f "/opt/persistent/ip.${MOCA_INTERFACE}.0" ]; then
       exec /sbin/udhcpc -i ${MOCA_INTERFACE}:0 -V $DEFAULT_VENDOR -x hostname:$DEFAULT_HOSTNAME -p /tmp/udhcpc.${MOCA_INTERFACE}:0.pid --foreground; 
    fi
else
    /sbin/udhcpc -i ${MOCA_INTERFACE}:0 -p /tmp/udhcpc.${MOCA_INTERFACE}:0.pid --foreground
fi
