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
## Script to start uploadSTBLogs script.
##################################################################

. /etc/include.properties
. /etc/device.properties

IARM_EVENT_BINARY_LOCATION=/usr/bin
if [ ! -f /etc/os-release ]; then
    IARM_EVENT_BINARY_LOCATION=/usr/local/bin
fi

if [ "$BUILD_TYPE" != "prod" ] && [ -f /opt/dcm.properties ]; then
      . /opt/dcm.properties
else
      . /etc/dcm.properties
fi

. /lib/rdk/utils.sh

export PATH=$PATH:/usr/bin:/bin:/usr/local/bin:/sbin:/usr/local/lighttpd/sbin:/usr/local/sbin
export LD_LIBRARY_PATH=$LD_LIBRARY_PATH:/usr/local/Qt/lib:/usr/local/lib
 
TriggerType=$1
ON_DEMAND_LOG_UPLOAD=5

LOGUPLOAD_LOG_FILE="$LOG_PATH/dcmscript.log"

logUploadLog()
{
    echo "`/bin/timestamp` : $0: $*" >> $LOGUPLOAD_LOG_FILE
}

#--------------------------------------------------------------------------------------------
# Arguments 
#--------------------------------------------------------------------------------------------

#if any arguments can be added here

#---------------------------------------------------------------------------------------------
# Variables
#---------------------------------------------------------------------------------------------
useXpkiMtlsLogupload=false

reboot_flag=0  # same as dcm log service
tftp_server=$LOG_SERVER # from dcm.properties

#---------------------------------------------------------------------------------------------
# Functions
#---------------------------------------------------------------------------------------------
checkXpkiMtlsBasedLogUpload()
{
    if [ "$DEVICE_TYPE" = "broadband" ]; then
        dycredpath="/nvram/lxy"
    else
        dycredpath="/opt/lxy"
    fi

    if [ -d $dycredpath ] && [ -f /usr/bin/rdkssacli ] && [ -f /opt/certs/devicecert_1.pk12 -o -f /etc/ssl/certs/staticXpkiCrt.pk12 ]; then
        useXpkiMtlsLogupload="true"
    else
        useXpkiMtlsLogupload="false"
    fi
    logUploadLog "xpki based mtls support = $useXpkiMtlsLogupload"
}

eventSender() {
    if [ -f $IARM_EVENT_BINARY_LOCATION/IARM_event_sender ]; then
        $IARM_EVENT_BINARY_LOCATION/IARM_event_sender $1 $2
    fi
}

MAINT_LOGUPLOAD_COMPLETE=4
MAINT_LOGUPLOAD_ERROR=5
MAINT_LOGUPLOAD_INPROGRESS=16

#--------------------------------------------------------------------------------------------
# Main App
#--------------------------------------------------------------------------------------------
 upload_protocol=`cat /tmp/DCMSettings.conf | grep 'LogUploadSettings:UploadRepository:uploadProtocol' | cut -d '=' -f2 | sed 's/^"//' | sed 's/"$//'`
 if [ -n "$upload_protocol" ]; then
     logUploadLog "upload_protocol: $upload_protocol"
 else
     upload_protocol='HTTP'
     logUploadLog "'urn:settings:LogUploadSettings:Protocol' is not found in DCMSettings.conf"
 fi


 if [ "$upload_protocol" == "HTTP" ]; then
     httplink=`cat /tmp/DCMSettings.conf | grep 'LogUploadSettings:UploadRepository:URL' | cut -d '=' -f2 | sed 's/^"//' | sed 's/"$//'`
     if [ -z "$httplink" ]; then
         logUploadLog "'LogUploadSettings:UploadRepository:URL' is not found in DCMSettings.conf, upload_httplink is '$upload_httplink'"
     else
         upload_httplink=$httplink
         logUploadLog "upload_httplink is $upload_httplink"
     fi
     logUploadLog "MTLS preferred"
     checkXpkiMtlsBasedLogUpload
     if [ "$BUILD_TYPE" != "prod" ] && [ -f /opt/dcm.properties ]; then
        logUploadLog "opt override is present. Ignore settings from Bootstrap config"
     else
        logUploadEndpointUrl=$(tr181 -g Device.DeviceInfo.X_RDKCENTRAL-COM_RFC.Feature.LogUploadEndpoint.URL 2>&1 > /dev/null)

        if [ "$logUploadEndpointUrl" ]; then
            upload_httplink="$logUploadEndpointUrl"
            logUploadLog "Setting upload_httplink to $upload_httplink from Bootstrap config logUploadEndpointUrl:$logUploadEndpointUrl"
        fi
     fi
     logUploadLog "upload_httplink is $upload_httplink"
 fi

 uploadOnReboot=0
 uploadCheck=`cat /tmp/DCMSettings.conf | grep 'urn:settings:LogUploadSettings:UploadOnReboot' | cut -d '=' -f2 | sed 's/^"//' | sed 's/"$//'`
 if [ "$uploadCheck" == "true" ] && [ "$reboot_flag" == "0" ]; then
     # Execute /sysint/uploadSTBLogs.sh with arguments $tftp_server and 1
     logUploadLog "The value of 'UploadOnReboot' is 'true', executing script uploadSTBLogs.sh"
     uploadOnReboot=1    
 elif [ "$uploadCheck" == "false" ] && [ "$reboot_flag" == "0" ]; then
     # Execute /sysint/uploadSTBLogs.sh with arguments $tftp_server and 1
     logUploadLog "The value of 'UploadOnReboot' is 'false', executing script uploadSTBLogs.sh"    
 else 
     logUploadLog "Nothing to do here for uploadCheck value = $uploadCheck" 
 fi

if [ ! -z "$TriggerType" ] && [ $TriggerType -eq $ON_DEMAND_LOG_UPLOAD ]; then
    # Appp triggered log upload call waits for return status to determine SUCCESS or FAILURE
    # Run with priority in foreground as UI will be waiting for further steps
    logUploadLog "Application triggered on demand log upload"
    /bin/busybox sh $RDK_PATH/uploadSTBLogs.sh $tftp_server 1 1 $uploadOnReboot $upload_protocol $upload_httplink $TriggerType 2> /dev/null
    result=$?
else
    logUploadLog "Log upload triggered from regular execution"
    nice -n 19 /bin/busybox sh $RDK_PATH/uploadSTBLogs.sh $tftp_server 1 1 $uploadOnReboot $upload_protocol $upload_httplink &
    result=$?
fi

if [ $result -ne 0 ] && [ $result -ne 1 ]; then
    eventSender "MaintenanceMGR" $MAINT_LOGUPLOAD_ERROR
fi

logUploadLog "Log Upload execution done"
