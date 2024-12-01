#!/bin/sh
##
# If not stated otherwise in this file or this component's LICENSE file the
# following copyright and licenses apply:
#
# Copyright 2020 RDK Management
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
# http:##www.apache.org#licenses#LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
##
#

. /etc/include.properties
. /etc/device.properties

if [ ! "$DEVICE_NAME" == "XiOne" ]||[ ! "$DEVICE_NAME" == "ES1" ]; then
    export PATH=$PATH:/usr/bin:/bin:/usr/local/bin:/sbin:/usr/local/lighttpd/sbin:/usr/local/sbin
    export LD_LIBRARY_PATH=$LD_LIBRARY_PATH:/usr/local/Qt/lib:/usr/local/lib
fi

# input arguments
PROTO=$1
CLOUD_LOCATION=$2
DOWNLOAD_LOCATION=$3
UPGRADE_FILE=$4
REBOOT_FLAG=$5
PDRI_UPGRADE=$6

if [ ! $PROTO ];then echo "Missing the upgrade proto..!"; exit -2;fi
if [ ! $CLOUD_LOCATION ];then echo "Missing the cloud image location..!"; exit -2;fi
if [ ! $DOWNLOAD_LOCATION ];then echo "Missing the local download image location..!"; exit -2;fi
if [ ! $UPGRADE_FILE ];then echo "Missing the image file..!"; exit -2;fi
if [ ! $REBOOT_FLAG ] && [  "$DEVICE_TYPE" != "mediaclient" ];then echo "Missing the reboot flag..!"; exit -2;fi

LOG_FILE="$LOG_PATH/swupdate.log"
ret=1

if [ "$DEVICE_TYPE" == "mediaclient" ]; then
    if [ -f /usr/bin/FlashApp ];then
        # Flashing the image
        # XiOne Specific Flashing
	if [ "${SOC}" == "RTK" ] && ([ "$DEVICE_NAME" == "XiOne" ]||[ "$DEVICE_NAME" == "ES1" ]) ; then
            echo "/usr/bin/FlashApp $DOWNLOAD_LOCATION/$UPGRADE_FILE"
            /usr/bin/FlashApp "$DOWNLOAD_LOCATION/$UPGRADE_FILE" >> $LOG_FILE 2>&1
            ret=$?
        elif [ "${SOC}" == "BRCM" ] && ([ "$DEVICE_NAME" == "XiOne-SCB" ]||[ "$DEVICE_NAME" == "ES1" ]) ; then
            MAX_RETRY=15  # Max timeout is 15 Seconds
            retry=0

            while [ $retry -le $MAX_RETRY ]
            do
                #Need sleep only before retries
                if [ $retry -ne 0 ]; then
                    SLEEP=1
                    echo "FlashApp was busy and locked. Retry $retry to be attempted after $SLEEP seconds" | tee -a $LOG_FILE
                    sleep $SLEEP
                fi

                #Flashing XiOne/ES1
                echo "/usr/bin/FlashApp $DOWNLOAD_LOCATION/$UPGRADE_FILE"
                /usr/bin/FlashApp "$DOWNLOAD_LOCATION/$UPGRADE_FILE" >> $LOG_FILE 2>&1
                ret=$?

                #Need to retry only if FlashApp is busy locked by another execution
                [ $ret -eq 0 ] && break

                retry=$((retry+1))
            done
        else
            echo "/usr/bin/FlashApp $DOWNLOAD_LOCATION $UPGRADE_FILE"
            /usr/bin/FlashApp $DOWNLOAD_LOCATION $UPGRADE_FILE
            ret=$?
        fi
    else
        echo "FlashApp Utility is missing"
        ret=1
    fi
    exit $ret
fi
