# This script builds the final boot image
# Check out README.md of this repo to see how to use it

# Set current dir and workspace dir relative to the script's dir
cd [file dirname [file normalize $argv0]]
setws [pwd]

app build -name real-time
app build -name spad-probing-app
app build -name spad-app