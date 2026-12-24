#!/bin/sh
# Approver for the @inspectFile verdict tests. The verdict is the first
# byte of the output.

case "$1" in
    reject)
        echo "0 rejected"
        exit 0
        ;;
    no-output)
        exit 0
        ;;
    slow)
        sleep 4
        echo "1 approved"
        exit 0
        ;;
esac

echo "1 approved"
exit 0
