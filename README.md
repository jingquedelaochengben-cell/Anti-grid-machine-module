AntiLockModule - Magisk Module for Anti-locking and Formatting Devices
AntiLockModule is a system protection module based on Magisk that monitors and blocks lock software, malicious lock screen programs, and formatting scripts in real time. Through dual mechanisms of file monitoring and dangerous command blocking, it protects device data security and prevents device lockout or data loss caused by malware.
I. Module Functionality
Real-time File Monitoring
Monitors dangerous files such as the lock screen password database (e.g., locksettings.db) and malicious APK paths (e.g., /data/local/tmp/lock.apk), intercepting creation, modification, and deletion operations and automatically deleting malicious files.
Dangerous Command Blocking
Scans and terminates formatting/destructive commands such as rm -rf /data/* (recursively delete data) and dd if=/dev/zero of=/dev/block (wipe partitions) to prevent malicious scripts from executing.
Whitelisting
Supports custom whitelists to prevent the inadvertent blocking of normal system operations (e.g., system settings to modify the lock screen password and legitimate app installations). Logging
Detailed records of protection events (interception time, operation type, and processing results) facilitate troubleshooting and functional verification.
II. Applicable Environment
Device Requirements: Rooted and Magisk installed (version ≥ 24.0, or KernelSU with Magisk support).
System Requirements: Android 9.0 and above (different versions require the inotifywait tool).
Testing Recommendations: For first-time users, it is recommended to verify the system on a test device without critical data to avoid accidental interceptions that could affect normal use. III. File Structure
plaintext
AntiLockModule/
├── META-INF/ # Installation and Configuration Directory
│ └── com/google/android/
│ ├── update-binary # Core Installation Script (Copy Files, Set Permissions)
│ └── updater-script # TWRP Compatibility Script (Displays Installation Instructions)
├── module.prop # Module Information (Name, Version, Author, etc.)
├── service.sh # Core Monitoring Script (File/Command Monitoring Logic)
├── config/ # Signature Library and Configuration Directory
│ ├── danger_files.txt # Dangerous File Path List (Files/Directories to be Monitored)
│ ├── danger_commands.txt # Dangerous Command Signature List (Commands to be Blocked)
│ └── whitelist.txt # Whitelist (Files/Commands to be Excluded from Blocking)
├── bin/ # Tool Directory
│ └── inotifywait # File Monitoring Tool (ARM architecture, must be obtained separately)
└── logs/ # Log directory (protection event logs, automatically generated after installation)
IV. Installation Steps
1. File Preparation
Download or compile all module files yourself, ensuring the bin/inotifywait tool is correctly added (see "Tool Dependencies" below for how to obtain it).
Arrange the files according to the above structure, ensuring no files are missing or paths are incorrect.
2. Package the Module
Select all files in the AntiLockModule root directory (META-INF/, module.prop, service.sh, config/, bin/).
Compress them into a ZIP format (excluding the outer AntiLockModule folder) and name it AntiLockModule.zip.
3. Flash the Module
Open Magisk Manager on your phone → Go to the "Modules" page.
Click the "+" sign at the bottom and select the packaged AntiLockModule.zip.
Wait for the installation to complete and restart your phone for the module to take effect. 5. Tool Dependencies
The module relies on the inotifywait tool for real-time file monitoring. You need to manually obtain it and place it in the bin/ directory:
To obtain it on your mobile device using Termux:
Install Termux (download from the official website).
Run the command to install the tool: pkg install inotify-tools
Check the tool path: which inotifywait (usually /data/data/com.termux/files/usr/bin/inotifywait).
Copy it to your computer:
Pull the file using ADB: adb pull /data/data/com.termux/files/usr/bin/inotifywait your module path: /bin/
Set permissions:
In Linux/Git Bash, execute: chmod 755 your module path: /bin/inotifywait to ensure the tool is executable. VI. Testing Method
After installation, verify the module's functionality by following these steps:
1. Basic Verification (Confirming Module Loading)
Check the module status: Magisk Manager → Modules, and confirm that Anti-Lock & Wipe Protector is enabled.
Check the log: Execute adb shell cat /data/adb/modules/anti_lock_module/logs/protection.log. If it displays "=== Anti-lock module successfully started ==", the module is functioning properly.
2. File Monitoring Test
Push the test file to the dangerous directory:
bash
echo "" > test_lock.apk
adb push test_lock.apk /data/local/tmp/lock.apk # The path is defined in danger_files.txt
Verification Result:
Execute adb shell ls /data/local/tmp/lock.apk. It should display "No such file or directory" (the module has been deleted).
Check the log: "Dangerous file operation detected: CREATE /data/local/tmp/lock.apk" should be recorded.
3. Command Interception Test
Execute a simulated dangerous command:
bash
adb shell "rm -rf /data/*" # Command defined in danger_commands.txt
Verification Result:
The command was terminated without data loss.
Check the log, which should record "Dangerous command execution detected: rm -rf /data/*" and "Dangerous process terminated."

VII. Configuration Customization
You can modify the files in the config/ directory to suit your needs:

1. Adding Dangerous Files/Commands
Edit danger_files.txt: Add one file/directory to monitor per line (e.g., /storage/emulated/0/maliciouslockscreen.apk).
Edit danger_commands.txt: Add one command signature to intercept per line (e.g., fastboot erase system). 2. Add to whitelist (to avoid accidental blocking)
Edit whitelist.txt: Add file paths (e.g., /storage/emulated/0/Download/WeChat.apk) or commands (e.g., rm -rf /cache/*) that do not need to be blocked.
After making these changes, you need to repackage the module and flash the update.
VIII. Frequently Asked Questions
1. Module installation not working?
Check whether the inotifywait tool exists and has 755 permissions.
Check the log for "signature library file missing" errors and confirm that the files in the config/ directory are complete.
Confirm that the Magisk version is ≥ 24.0 and the module is enabled, and restart your phone.
2. Is a normal operation being mistakenly blocked?
Check the log for blocked paths/commands, add them to whitelist.txt, and repackage and install.
3. Is phone battery consumption increasing?
Reduce command monitoring frequency: Edit service.sh and change sleep 1 in monitor_commands to sleep 2 (scan every 2 seconds).
IX. Precautions
Data Backup: It is recommended to back up device data before first use to avoid errors caused by configuration errors.
Legal Use: The module is intended for personal device protection only and must not be used to illegally monitor or damage other people's devices.
Signature Library Updates: Regularly update danger_files.txt and danger_commands.txt to add signatures of newly discovered malicious files and commands.
Core Script Modifications Prohibited: Non-developers are prohibited from modifying the core logic of update-binary or service.sh to avoid module failure or system anomalies.
