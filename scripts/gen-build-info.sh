#!/bin/bash
# Run after every code change to stamp the build.
# Usage: ./scripts/gen-build-info.sh

TIMESTAMP=$(date +"%m%d%H%M%S")
OUTPUT="Sources/OpenClawApp/BuildInfo.swift"

cat > "$OUTPUT" <<EOF
// Auto-generated — do not edit. Run scripts/gen-build-info.sh to update.
enum BuildInfo {
    static let tag = "BUILD${TIMESTAMP}"
}
EOF

echo "✅ BuildInfo.swift updated: BUILD${TIMESTAMP}"
