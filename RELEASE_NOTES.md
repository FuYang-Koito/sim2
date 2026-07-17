# Release Notes for Tera

## Notes for automatic versioning
Please be aware this file is used to automatically generate versions for the build. A fixed parser will find the first matching line of `/^### Version (\d+)\.(\d+).(\d+)/` to figure out the major/minor/patch versions. The build segment is derived by counting git revisions since this.

If the version based on RELEASE_NOTES.md does not match `release-*.*.*` tag, a new release tag will need to be pushed to the main or release branches. Since we are doing work through PR. The tag update happens during automated build.

# Releases

## **cepton-core-program**

### Version 5.0.1
* Too many commits were added when we merged the 2 branches.  We bumped
  the number.

### Version 5.0.0
* Cepton Core Program

## **X120Ultra-B3**

### Version 2.0.0
* Release for the new hardware from Dec 2024.

## **X120Ultra-B2**

### Version 1.1.0
* Release for new B2 HW (including 2 laser columns mode for probing and main pixels)
* Support IMX479 context switching feature
* Multi-core architecture to improving MIPI CSI2 processing time
* Retro blooming mitigation power control loop
* More improvements to system diagnostics

### Version 1.0.0
* Initial build for X120Ultra B2 with IMX479 chip

## **X120Ultra**

### Version 0.3.0
* Support power control for blooming mitigation
* Support persistent register post initialization (register init data stored in flash)
* Improved ethernet packet transmission

### Version 0.2.0
* Initial SW release for X120Ultra B1
