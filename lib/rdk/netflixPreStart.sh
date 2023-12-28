#!/bin/sh

# Get the values of APP_UID and APP_GID environment variables
netflix_app_uid="${NETFLIX_APP_UID}"
netflix_app_gid="${NETFLIX_APP_GID}"

# Check if the variables are set
if [ -n "$netflix_app_uid" ] && [ -n "$netflix_app_gid" ]; then
    echo "NETFLIX_APP_UID: $netflix_app_uid"
    echo "NETFLIX_APP_GID: $netflix_app_gid"

    # Specify the target directory
    target_directory="/opt/drm/playready/storage/sa3/"

    # Check if the target directory exists
    if [ -d "$target_directory" ]; then
        # Change ownership and group
        chown -R "$netflix_app_uid:$netflix_app_gid" "$target_directory"
        echo "Ownership and group changed successfully for $target_directory."
    else
        echo "Error: The specified directory does not exist."
    fi
else
    echo "Error: APP_UID or APP_GID environment variables not set."
fi

