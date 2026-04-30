#!/bin/bash

IMAGE="${1:-objc-dev}"

RESULT=$(docker run --rm -i "$IMAGE" bash -s <<'EOF' 2>/dev/null
    cat <<'OBJC' > test.m
#import <Foundation/Foundation.h>

int main(int argc, const char * argv[]) {
    @autoreleasepool {
        NSString *s = @"Hello, world!";
        printf("%s\n", [s UTF8String]);
    }
    return 0;
}
OBJC
    objc test.m -o test >/dev/null 2>&1
    ./test
EOF
)

if [ "$RESULT" = "Hello, world!" ]; then
    echo "PASSED"
else
    echo "FAILED"
    exit 1
fi