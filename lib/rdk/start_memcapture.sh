#!/bin/sh
##########################################################################
# If not stated otherwise in this file or this component's Licenses.txt
# file the following copyright and licenses apply:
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
##########################################################################
# Memcapture Tool Script
# Name: start_memcapture.sh
# Args: NA
# Description: The MemCapture tool can be used to produce a high-level overview of a platforms memory usage. It is designed as an initial analysis tool and for doing comparisons between builds - not for deep debugging and analysis of individual applications (better tools exist for that!). Used to trigger memcapture binary for capturing memory consumption details with below mentioned arguments
# Utiliy: MemCapture <option(s)>
#    Used to capture memory statistics
#
#    -h, --help          Print this help and exit
#    -o, --output-dir    Directory to save results in
#    -j, --json          Save data as JSON in addition to HTML report
#    -d, --duration      Amount of time (in seconds) to capture data for. Default 30 seconds
#    -p, --platform      Platform we're running on. Supported options = ['AMLOGIC', 'REALTEK', 'BROADCOM']. Defaults to Amlogic
#    -g, --groups        Path to JSON file containing the group mappings (optional)
#
#
##########################################################################
if [ -f /etc/device.properties ];then
    . /etc/device.properties
fi

if [ -f /etc/rfc.properties ];then
    . /etc/rfc.properties
fi

if [ -f /lib/rdk/utils.sh ];then
    . /lib/rdk/utils.sh
fi

# Variable
OUTFILE='/tmp/DCMSettings.conf'
MAC=`getMacAddressOnly`
REDIRECT_FILE="/dev/null"
TR181_BIN="/usr/bin/tr181 -g"
MEMCAPTURE_BIN="/usr/bin/MemCapture"
MEMCAPTURE_CONF="/etc/groups.json"
OUTPUT_DIR="/tmp/memcapture_reports"
TIMESTAMP=`date -u +%y%m%d-%H:%M:%S`
FILENAME=`basename $0`
MEMCREPORT_FILE="${MAC}_${TIMESTAMP}_MEMCAPTURE_REPORT.tgz"
PID="$$"
MEMCAPTURE_TR181_NAME='Device.DeviceInfo.X_RDKCENTRAL-COM_RFC.Feature.memcapture.Enable'
MEMCAPTURE_DURATION_TR181_NAME='Device.DeviceInfo.X_RDKCENTRAL-COM_RFC.Feature.memcapture.Duration'

# Platform argument
if [ "x$SOC" == "xBRCM" ]; then
    PLATFORM="BROADCOM"
elif [ "x$SOC" == "xRTK" ]; then
    PLATFORM="REALTEK"
else
    #default value defined for memcapture tool
    PLATFORM="AMLOGIC" 
fi

ENABLE_MEMCAPTURE=`${TR181_BIN} ${MEMCAPTURE_TR181_NAME} 2>&1 > ${REDIRECT_FILE}`
DURATION=`${TR181_BIN} ${MEMCAPTURE_DURATION_TR181_NAME} 2>&1 > ${REDIRECT_FILE}`

# Logging Format
memcLog()
{
    echo "${PID}: ${TIMESTAMP}: ${FILENAME}: $*"
}

# Upload to S3 server
upload_function()
{
    if [ "$BUILD_TYPE" = "dev" ]; then
        LOG_SERVER="10.253.97.249"
    else
        if [ "$BUILD_TYPE" != "prod" ] && [ -f /opt/dcm.properties ]; then
            memcLog "Configurable service end-points will not be used for $BUILD_TYPE Builds due to overriden /opt/dcm.properties!!!"
        else
            #Fetch Upload LogUrl information
            LOG_SERVER=$(tr181 -g Device.DeviceInfo.X_RDKCENTRAL-COM_RFC.LogUpload.LogServerUrl 2>&1)
            #Fetch Upload HttpLink information
            if [ -f $OUTFILE ]; then
                HTTP_UPLOAD_LINK=`cat $OUTFILE | grep 'LogUploadSettings:UploadRepository:URL' | cut -d '=' -f2 | sed 's/^"//' | sed 's/"$//'`
            fi
            if [ -z "$HTTP_UPLOAD_LINK" ]; then
                UPLOAD_HTTPLINK_URL=$(tr181 -g Device.DeviceInfo.X_RDKCENTRAL-COM_RFC.LogUpload.SsrUrl 2>&1)
                if [ ! -z "$UPLOAD_HTTPLINK_URL" ]; then
                    HTTP_UPLOAD_LINK=${UPLOAD_HTTPLINK_URL}/cgi-bin/S3.cgi
                fi
            fi
            #Fetch Upload Protocol information
            UPLOAD_PROTOCOL=`cat $OUTFILE | grep 'LogUploadSettings:UploadRepository:uploadProtocol' | cut -d '=' -f2 | sed 's/^"//' | sed 's/"$//'`
            if [ -z "$UPLOAD_PROTOCOL" ]; then
                UPLOAD_PROTOCOL="HTTP"
            fi
        fi
    fi

    if [[ -z $LOG_SERVER || -z $HTTP_UPLOAD_LINK ]]; then
        if [ "$BUILD_TYPE" != "prod" ] && [ -f /opt/dcm.properties ]; then
            . /opt/dcm.properties
        else
            . /etc/dcm.properties
        fi
    fi

    memcLog "Uploading Memcapture report from ${OUTPUT_DIR} folder"
    if [ -d $OUTPUT_DIR ] && [ "$(ls -A $OUTPUT_DIR)" ]; then
        cd $OUTPUT_DIR
        memcLog "Creating $MEMCREPORT_FILE tarfile from output"
        tar -zcf $MEMCREPORT_FILE -C $OUTPUT_DIR . 2>&1
        memcLog "Invoking uploadSTBLogs script to upload $MEMCREPORT_FILE file"
        memcLog "$RDK_PATH/uploadSTBLogs.sh $LOG_SERVER 1 1 0 $UPLOAD_PROTOCOL $HTTP_UPLOAD_LINK 1 1 $OUTPUT_DIR/$MEMCREPORT_FILE"
        sh $RDK_PATH/uploadSTBLogs.sh "$LOG_SERVER" 1 1 0 "$UPLOAD_PROTOCOL" "$HTTP_UPLOAD_LINK" 1 1 "$OUTPUT_DIR/$MEMCREPORT_FILE"
        retval=$?
        if [ $retval -ne 0 ];then
            memcLog "Memcapture Report upload Failed!!!"
        else
            memcLog "Memcapture Report upload Success"
            memcLog "Removing uploaded report $MEMCREPORT_FILE"
            rm -rf $OUTPUT_DIR/*
        fi
    else
        memcLog "$OUTPUT_DIR is Empty, Exiting!!!"
    fi
}

if [ "x$ENABLE_MEMCAPTURE" != "xtrue" ]; then
    memcLog "RFC value for ${MEMCAPTURE_TR181_NAME} is $ENABLE_MEMCAPTURE"
    memcLog "Disable MemCapture on RDK Platforms!!!"
    memcLog "Please set following RFC once enabled to start the MemCapture on RDK Platforms!!!"
    memcLog "${MEMCAPTURE_DURATION_TR181_NAME}: Time in seconds for the duration to run"

    isActive=`systemctl is-active memcapture`
    if [ $isActive == "active" ];then
        memcLog "Stopping active Memcapture service!!!"
        systemctl stop memcapture
        systemctl reset-failed memcapture
    fi
    memcLog "Memcapture service is stopped!!!"
    rm -rf ${OUTPUT_DIR}/*
else
    memcLog "RFC value for ${MEMCAPTURE_TR181_NAME} is $ENABLE_MEMCAPTURE"
    memcLog "RFC value for ${MEMCAPTURE_DURATION_TR181_NAME} is $DURATION"
    memcLog "Enable MemCapture on RDK Platforms..."
    ${MEMCAPTURE_BIN} -d ${DURATION} -g ${MEMCAPTURE_CONF} -p ${PLATFORM} -j -o ${OUTPUT_DIR}
    memcret=$?
    if [ $memcret != 1 ]; then
       memcLog "Memcapture Report generation Success, Trigger report upload..."
       upload_function
    else
       memcLog "Memcapture Report generation Failed!!!, No uploaded needed"
       rm -rf ${OUTPUT_DIR}/*
    fi
fi
