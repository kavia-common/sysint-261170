#!/bin/sh
##############################################################################
# If not stated otherwise in this file or this component's LICENSE file the
# following copyright and licenses apply:
#
# Copyright 2020 RDK Management
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
# http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
##############################################################################

# Scripts having common utility functions
. /etc/common.properties
. /etc/include.properties
. /etc/device.properties
. /etc/env_setup.sh

if [ "$BUILD_TYPE" != "prod" ] && [ -f $PERSISTENT_PATH/rfc.properties ]; then
    . $PERSISTENT_PATH/rfc.properties
else
   . /etc/rfc.properties
fi

echo `mfr_util` | grep 'Modelname' &> /dev/null
if [ $? == 0 ]; then
   export MFR_MODEL=`mfr_util --Modelname`
   echo "$MFR_MODEL" > /tmp/.device_model_number
fi

echo `mfr_util` | grep 'Manufacturer' &> /dev/null
if [ $? == 0 ]; then
   export MFR_NAME=`mfr_util --Manufacturer`
   echo "$MFR_NAME" > /tmp/.manufacturer
fi

processCheck()
{
   count=`ps | grep $1 | grep -v grep | wc -l`
   if [ $count == 0 ]; then
        echo "1"
   else
        echo "0"
   fi
}

rebootFunc()
{
    sync
    if [[ $1 == "" ]] && [[ $2 == "" ]]; then
       process=`cat /proc/$PPID/cmdline`
       reason="Rebooting by calling rebootFunc of utils.sh script..."
    else
       process=$1
       reason=$2
    fi
    /rebootNow.sh -s $process -o $reason
}

Timestamp()
{
    date +"%Y-%m-%d %T"
}

checkProcess()
{
  ps | grep $1 | grep -v grep
}

# Last modified time
getLastModifiedTimeOfFile()
{
    if [ -f $1 ] ; then
        stat -c '%y' $1 | cut -d '.' -f1 | sed -e 's/[ :]/-/g'
    fi
}

# Set the name of the log file using SHA1
setLogFile()
{
    fileName=`basename $6`
    echo $1"_mac"$2"_dat"$3"_box"$4"_mod"$5"_"$fileName
}

# Get the MAC address of the machine
getMacAddressOnly()
{
    if [ "$DEVICE_NAME" == "XiOne-SCB" ]; then
        echo `/bin/MfrUtil devicemac | tail -n 1 | sed 's/://g'`
    else
        cat /sys/class/net/${ESTB_INTERFACE}/address | sed -e 's/://g' | tr a-z A-Z
    fi
}

# Get the SHA1 checksum
getSHA1()
{
    sha1sum $1 | cut -f1 -d" "

}

# IP address of the machine
getIPAddress()
{
    if [ "$WIFI_SUPPORT" == "true" ] && [ -f /tmp/wifi-on ]; then
        interface=$WIFI_INTERFACE
    else
        interface=$ESTB_INTERFACE
    fi

    if [ -z $IPAddress ]; then
        if [ -f /tmp/estb_ipv6 ]; then
            IPAddress=`ifconfig -a $interface | grep inet6 | tr -s " " | grep -v Link | grep -i global | cut -d " " -f4 | cut -d "/" -f1 | tail -n1`
        else
            IPAddress=`ifconfig -a $interface | grep inet | grep -v inet6 | tr -s ' ' | cut -d ' ' -f3 | sed -e 's/addr://g' | tail -n1`
        fi
    fi

    if [ "$(getModel)" = "RPI" ]; then
        if [ -f /tmp/wifi-on ]; then
            interface=`getWiFiInterface`
        else
            interface=`getMoCAInterface`
        fi
        if [ -f /tmp/estb_ipv6 ]; then
            IPAddress=`ip addr show dev $interface | grep -i global | sed -e's/^.*inet6 \([^ ]*\)\/.*$/\1/;t;d' | head -n1`
        else
            IPAddress=`ifconfig $interface | grep inet | tr -s ' ' | cut -d ' ' -f3 | sed -e 's/addr://g'`
        fi
    fi

    echo $IPAddress
}

getEstbMacAddress()
{
    if [ "$DEVICE_NAME" == "XiOne-SCB" ]; then
        echo `/bin/MfrUtil devicemac | tail -n 1`
    else
        ifconfig -a $ESTB_INTERFACE | grep $ESTB_INTERFACE | tr -s ' ' | cut -d ' ' -f5 | tr -d '\r\n'
    fi
}

getMigrationReadyStatus()
{
    MigrationReady=$(tr181 -g Device.DeviceInfo.MigrationPreparer.MigrationReady 2>&1 > /dev/null)
    echo $MigrationReady
}

# Return system uptime in seconds
Uptime()
{
     cat /proc/uptime | awk '{ split($1,a,".");  print a[1]; }'
}

getMoCAInterface()
{
        if [ -f $PERSISTENT_PATH/moca_interface ] && [ "$BUILD_TYPE" != "prod" ] ; then
                interface=`cat $PERSISTENT_PATH/moca_interface`
        else
                interface=$MOCA_INTERFACE
                if [ ! "$interface" ]; then
                     interface=eth0
                fi

                if [[ "$MOCA_SUPPORT" == "true" ]]; then
                    interface=$MOCA_INTERFACE
                fi
        fi
        echo $interface
}

getWiFiInterface()
{
        if [ -f $PERSISTENT_PATH/wifi_interface ] && [ "$BUILD_TYPE" != "prod" ] ; then
                interface=`cat $PERSISTENT_PATH/wifi_interface`
        else
                interface=$WIFI_INTERFACE
        fi
        if [ ! "$interface" ]; then
                interface=wlan0
        fi
        echo $interface
}

getModel()
{
    if [ "$DEVICE_TYPE" = "hybrid" ] ; then
        model=`sh $RDK_PATH/getDeviceDetails.sh read model`
        echo $model
    elif [ ! -z "$MFR_MODEL" ]; then
	echo "$MFR_MODEL"
    else
        echo "$MODEL_NUM"
    fi
}

getECMMac()
{
  snmpCommunityVal=`head -n 1 /tmp/snmpd.conf | awk '{print $4}'`
  snmpwalk -O0Q -v 2c -c "$snmpCommunityVal" 192.168.100.1 -m IF-MIB IF-MIB::ifPhysAddress.2 | cut -d "=" -f2
}

checkWiFiModule()
{
    if [ -f $RDK_PATH/checkWifiModule.sh ]; then
        sh $RDK_PATH/checkWifiModule.sh
    elif [ -f "/tmp/wifi-on" ]; then
        echo 1
    else
        echo 0
    fi
}

checkAutoIpDefaultRoute()
{
    gwIpv6Moca=`ip -6 route | grep $MOCA_INTERFACE | awk '/default/ { print $3 }'`
    if [ ! -z "$gwIpv6Moca" ]; then
        echo "`/bin/timestamp` $gwIpv6Moca auto ip route is there" >> /opt/logs/gwSetupLogs.txt
        return 1
    else
        gwIpv4Moca=`route -n | grep 'UG[ \t]' | grep $MOCA_INTERFACE | awk '{print $2}' | grep 169.254`
        if [ ! -z "$gwIpv4Moca" ]; then
            echo "`/bin/timestamp` $gwIpv4Moca auto ip route is there" >> /opt/logs/gwSetupLogs.txt
            return 1
        else
            if [ ! -z "$WIFI_INTERFACE" ]; then
                gwIpv6Wifi=`ip -6 route | grep $WIFI_INTERFACE | awk '/default/ { print $3 }'`
            else
                echo "`/bin/timestamp` no wifi interface to continue checking for auto ip route" >> /opt/logs/gwSetupLogs.txt
                return 0
            fi
            if [ !  -z "$gwIpv6Wifi" ]; then
                echo "`/bin/timestamp` $gwIpv6Wifi auto ip route is there" >> /opt/logs/gwSetupLogs.txt
                return 1
            else                    
                gwIpv4Wifi=`route -n | grep 'UG[ \t]' | grep $WIFI_INTERFACE | awk '{print $2}' | grep 169.254`
                if [ !  -z "$gwIpv4Wifi" ]; then
                    echo "`/bin/timestamp` $gwIpv6Wifi auto ip route is there" >> /opt/logs/gwSetupLogs.txt
                    return 1
                else
                    echo "`/bin/timestamp` auto ip route is not there " >> /opt/logs/gwSetupLogs.txt
                    return 0
                fi
            fi
        fi
    fi
}

checkIpDefaultRoute()
{
    gwIpv6Moca=`ip -6 route | grep $MOCA_INTERFACE | awk '/default/ { print $3 }'`
    if [ ! -z “$gwIpv6Moca” ]; then
        echo “`/bin/timestamp` $gwIpv6Moca  ip route is there” >> /opt/logs/tr69agent.log
        return 1
    else
        gwIpv4Moca=`route -n | grep 'UG[ \t]' | grep $MOCA_INTERFACE | awk '{print $2}'`
       if [ ! -z “$gwIpv4Moca” ]; then
            echo “`/bin/timestamp` $gwIpv4Moca ip route is there” >> /opt/logs/tr69agent.log
            return 1
        else
            if [ ! -z “$WIFI_INTERFACE” ]; then
                gwIpv6Wifi=`ip -6 route | grep $WIFI_INTERFACE | awk '/default/ { print $3 }'`
           else
                echo “`/bin/timestamp` no wifi interface to continue checking for auto ip route” >> /opt/logs/tr69agent.log
                return 0
            fi
            if [ !  -z “$gwIpv6Wifi” ]; then
                echo “`/bin/timestamp` $gwIpv6Wifi  ip route is there” >> /opt/logs/tr69agent.log
                return 1
            else
               gwIpv4Wifi=`route -n | grep 'UG[ \t]' | grep $WIFI_INTERFACE | awk '{print $2}'`
               if [ !  -z “$gwIpv4Wifi” ]; then
                    echo “`/bin/timestamp` $gwIpv6Wifi  ip route is there” >> /opt/logs/tr69agent.log
                    return 1
                else
                    echo “`/bin/timestamp`  ip route is not there ” >> /opt/logs/tr69agent.log
                    return 0
                fi
            fi
        fi
    fi
}

getDeviceBluetoothMac()
{
    if [ "$DEVICE_NAME" == "XiOne" ]; then
        bluetooth_mac=`emmc_read_util bluetoothmac | awk 'NR==4'`
    elif [ "$DEVICE_NAME" == "XiOne-SCB" ]; then
        bluetooth_mac=`/bin/MfrUtil bluetoothmac | tail -n 1`
    else
        bluetooth_mac="00:00:00:00:00:00"
        hash hcitool >/dev/null 2>&1
        if [ $? -eq 0 ] ; then
            bluetooth_mac=`hcitool dev |grep hci |cut -d$'\t' -f3|tr -d '\r\n'`
        fi
    fi
    echo $bluetooth_mac
}

getRFCValueForTR181Param()
{
    tr181_status='false'
    TR181_PARAM_NAME=$1
    tr181_status=`/usr/bin/tr181Set  ${TR181_PARAM_NAME}  2>&1 > /dev/null`
    if [ $? -ne 0 ];then
        if [ -f ${TR181_STORE_FILENAME} ]; then
            echo "tr181Set doesnt work get TR181_PARAM_NAME from ${TR181_STORE_FILENAME} file" >&2
            tr181_status=`grep ${TR181_PARAM_NAME}'=' ${TR181_STORE_FILENAME} | cut -d "=" -f2`
        else
            echo "Error - ${TR181_STORE_FILENAME} file not available" >&2
            tr181_status='false'
        fi
    fi
    echo $tr181_status
}

# Flush the logger daemon buffers to the file
flushLogger()
{
    echo "[PID:$$ $(date -u +%Y/%m/%d-%H:%M:%S)]: [utils.sh] flushLogger is called" >> /opt/logs/core_log.txt
    # Flush journald buffers
    test -f '/etc/os-release' && which journalctl && journalctl --sync --flush
    if [ "$SYSLOG_NG_ENABLED" != "true" ] ; then
        # Separate journald logs to files
        nice -n 19 /lib/rdk/dumpLogs.sh
    fi
}

getWiFiMacAddress()
{
    if [ "$DEVICE_NAME" == "XiOne" ]; then
        WiFiMac=`emmc_read_util wifimac | awk 'NR==4'`
    elif [ "$DEVICE_NAME" == "XiOne-SCB" ]; then
        WiFiMac=`/bin/MfrUtil wifimac | tail -n 1`
    fi
    echo $WiFiMac
}

getMacAddress()
{
    if [ "$DEVICE_NAME" == "XiOne" ]; then
        MacAddress=`emmc_read_util devicemac | awk 'NR==4'`
    elif [ "$DEVICE_NAME" == "XiOne-SCB" ]; then
        MacAddress=`/bin/MfrUtil devicemac | tail -n 1`
    fi
    echo $MacAddress
}

getRf4ceMacAddress()
{
    if [ "$DEVICE_NAME" == "XiOne"  ]; then
        rf4ce_mac=`emmc_read_util rf4cemac | awk 'NR==4'`
    elif [ "$DEVICE_NAME" == "XiOne-SCB" ]; then
         rf4ce_mac=`/bin/MfrUtil rf4cemac | tail -n 1`
    fi
    echo $rf4ce_mac
}

getRawMac()
{
    F=/proc/device-tree$(cat /proc/device-tree/aliases/eth0)/local-mac-address
    echo $(( 0x$(od -An -t x1 ${F} | sed 's/ //g')+${1}))
}

getEstbMacAddressWithoutColon()
{
    echo `/bin/MfrUtil devicemac | tail -n 1 | sed -e 's/://g'`
}


#getPrivacyControlMode is implemented to get the privicyMode settings from the Thunder API
#it tages any logger function as argument, if none is given then it will use echo to print
#it returns SHARE / DO_NOT_SHARE based on the API the default value is SHARE

getPrivacyControlMode() {
    local logger_local="echo"
    [ -n "$1" ] && logger_local=$1
    $logger_local "[INFO] : getPrivacyControlMode : Entering"
    local FUNCTION_NAME="getPrivacyControlMode"
    local DEFAULT_VALUE="SHARE"
    local PRIVACY_MODE_JSON='{"jsonrpc":"2.0","id":"3","method": "org.rdk.System.getPrivacyMode" }'
    local CMDS=''
    local execStat=''
    local TOKEN=''
    local CURL_HEADER=''
    local CURL_URL="http://127.0.0.1:9998/jsonrpc"
    local CURL_CMD=''
    local ret=$DEFAULT_VALUE

    CMDS=$(WPEFrameworkSecurityUtility)
    execStat=$?

    TOKEN=$(echo "$CMDS" | cut -d '"' -f 4)

    if [ "$execStat" -ne 255 ]; then
        $logger_local "[WARN] : $FUNCTION_NAME : WPEFrameworkSecurityUtility failed to get token; status = $execStat"
        TOKEN=''  # Ensuring TOKEN is empty since execStat was non-zero
    fi

    if [ -z "$TOKEN" ]; then
        $logger_local "[WARN] : $FUNCTION_NAME : WPEFrameworkSecurityUtility Token is empty"
        CURL_CMD=$(curl -s -d "$PRIVACY_MODE_JSON" -H "Content-Type: application/json" "$CURL_URL")
        execStat=$?
    else
        CURL_HEADER="Authorization: Bearer $TOKEN"
        CURL_CMD=$(curl -s -d "$PRIVACY_MODE_JSON" -H "$CURL_HEADER" -H "Content-Type: application/json" "$CURL_URL")
        execStat=$?
    fi

    if [ "$execStat" -ne 0 ]; then
        $logger_local "[ERROR] : $FUNCTION_NAME : curl command failed; status = $execStat"
        $logger_local "[INFO] : getPrivacyControlMode : END : $ret"
        echo "$ret"
        return 0
    fi

    # using shell string manipulations to extract the value of the privacy mode
    local result_part=""
    local first_pair=""
    local value_part=""

    result_part="${CURL_CMD#*\"result\":\{}"
    result_part="${result_part%%\}*}"
    first_pair="${result_part%%,*}"
    value_part="${first_pair#*:}"
    value_part="${value_part#\"}"
    ret="${value_part%\"}"

    $logger_local "[INFO] : getPrivacyControlMode : END : $ret"
    echo "$ret"
}

