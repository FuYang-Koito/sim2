# This script recreates Vitis projects from the source code
# Check out README.md of this repo to see how to use it

# Set current dir and workspace dir relative to the script's dir
cd [file dirname [file normalize $argv0]]
setws [pwd]

set build_config "debug"

if {$argc > 0 && [lindex $argv 0] == "release"} {
  set build_config "release"
}

puts "> using build config: $build_config"

# A platform must be active before projects can be created
platform active {spad-platform}

# Create main app project (automatically creates system project)
app create \
    -name "ssbl" \
    -sysproj "ssbl-system" \
    -platform "spad-platform" \
    -template "Empty Application(C)" \

app config -name ssbl -set build-config $build_config

# Set include paths
app config -name "ssbl" include-path "\${workspace_loc:/\${ProjName}/src}"
app config -name "ssbl" include-path "\${workspace_loc:/\${ProjName}/src/include}"

# Set linker script
app config -name "ssbl" linker-script \
    {${workspace_loc}/${ProjName}/src/custom_lscript.ld}