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

##################################################################
## Script to start RFCbase.sh script.
##################################################################

. /etc/include.properties
. /etc/device.properties

IARM_EVENT_BINARY_LOCATION=/usr/bin
if [ ! -f /etc/os-release ]; then
    IARM_EVENT_BINARY_LOCATION=/usr/local/bin
fi

if [ -z $LOG_PATH ]; then
    if [ "$DEVICE_TYPE" = "broadband" ]; then
        LOG_PATH="/rdklogs/logs"
    else
        LOG_PATH="/opt/logs"
    fi
fi

if [ "$DEVICE_TYPE" = "broadband" ]; then
    RFC_LOG_FILE="$LOG_PATH/dcmrfc.log"
else
    RFC_LOG_FILE="$LOG_PATH/rfcscript.log"
fi

if [ -z $RDK_PATH ]; then
    RDK_PATH="/lib/rdk"
fi

MAINT_RFC_COMPLETE=2
MAINT_RFC_ERROR=3
MAINT_RFC_INPROGRESS=14

RFC_SCRIPT_FUNC="sh $RDK_PATH/RFCbase.sh"

rfcLog ()
{
    echo "`/bin/timestamp` : $0: $*" >> $RFC_LOG_FILE
}

rfcLog "Starting RFC script"

$RFC_SCRIPT_FUNC
result=$?

if [ $result -ne 0 ] && [ $result -ne 1 ]; then
    eventSender "MaintenanceMGR" $MAINT_RFC_ERROR
fi

rfcLog "RFC script execution done"
