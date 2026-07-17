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

puts "+ creating spad-app project..."

# Create main app project (automatically creates system project)
# This project runs on cortexa53 core_0
app create \
    -name "spad-app" \
    -sysproj "spad-system" \
    -platform "spad-platform" \
    -template "Empty Application(C)"

app config -name spad-app -set build-config $build_config

# Set include paths
app config -name "spad-app" include-path "\${workspace_loc:/\${ProjName}/src}"
app config -name "spad-app" include-path "\${workspace_loc:/\${ProjName}/src/include}"
app config -name "spad-app" include-path "\${workspace_loc:/\${ProjName}/src/shared}"
app config -name spad-app include-path \
    {${workspace_loc:/${ProjName}/src/lwip/src/lwip-2.2.0/src/include}}
app config -name spad-app include-path \
    {${workspace_loc:/${ProjName}/src/lwip/src/lwip-2.2.0/contrib/ports/xilinx/include}}

# Add libraries for the linker
app config -name "spad-app" libraries "m"

# Set linker script
app config -name "spad-app" linker-script \
    {${workspace_loc}/${ProjName}/src/custom_lscript.ld}

puts "+ creating real-time project..."

# Create a project for real-time stuff.
app create \
    -name real-time \
    -platform spad-platform \
    -domain real_time \
    -sysproj spad-system \
    -template "Empty Application(C)"

app config -name real-time -set build-config $build_config

app config -name real-time include-path {${workspace_loc:/${ProjName}/src/shared}}

app config -name real-time libraries m

app config -name real-time \
    linker-script {${workspace_loc}/${ProjName}/src/custom_lscript.ld}

puts "+ creating spad-probing-app project..."

# Create app for cortexa53 core_1
app create \
    -name "spad-probing-app" \
    -sysproj "spad-system" \
    -platform "spad-platform" \
    -domain "psu_cortexa53_1" \
    -template "Empty Application(C)"

app config -name spad-probing-app -set build-config $build_config

# Set include paths
app config -name "spad-probing-app" include-path "\${workspace_loc:/\${ProjName}/src}"
app config -name "spad-probing-app" include-path "\${workspace_loc:/\${ProjName}/src/include}"
app config -name "spad-probing-app" include-path "\${workspace_loc:/\${ProjName}/src/shared}"

# Add libraries for the linker
app config -name "spad-probing-app" libraries "m"

# Set linker script
app config -name "spad-probing-app" linker-script \
    {${workspace_loc}/${ProjName}/src/custom_lscript.ld}

puts "+ creating spad-data-process-app project..."

# Create app for cortexa53 core_2
app create \
    -name "spad-data-process-app" \
    -sysproj "spad-system" \
    -platform "spad-platform" \
    -domain "psu_cortexa53_2" \
    -template "Empty Application(C)"

app config -name spad-data-process-app -set build-config $build_config

# Set include paths
app config -name "spad-data-process-app" include-path "\${workspace_loc:/\${ProjName}/src}"
app config -name "spad-data-process-app" include-path "\${workspace_loc:/\${ProjName}/src/include}"
app config -name "spad-data-process-app" include-path "\${workspace_loc:/\${ProjName}/src/shared}"

# Add libraries for the linker
app config -name "spad-data-process-app" libraries "m"

# Set linker script
app config -name "spad-data-process-app" linker-script \
    {${workspace_loc}/${ProjName}/src/custom_lscript.ld}

# Version 11 of the compiler which comes with version 2022.1 of the IDE does not
# have the bool keyword even with the std flag supplied.
foreach app_name {spad-app real-time spad-probing-app spad-data-process-app} {
    app config -name $app_name -add -- compiler-misc {-std=gnu2x -include stddef.h -Dnullptr=NULL -Dauto=__auto_type -include stdbool.h}
}

# Fix the symbol links to shared directories
set os_platform $tcl_platform(platform)

if { $os_platform == "windows" } {
  exec python scripts/link_directories.py
} else {
  exec python3 scripts/link_directories.py
}

# Build the system project and generate BOOT.BIN
sysproj build -all
