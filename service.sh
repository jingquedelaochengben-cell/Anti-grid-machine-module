#!/system/bin/sh
# 声明脚本用/system/bin/sh解释器执行（Android系统的默认shell）

# 等待系统完全启动（sys.boot_completed=1表示启动完成）
# 避免在系统未就绪时执行命令导致失败
until [ "$(getprop sys.boot_completed)" = "1" ]; do
    sleep 2  # 每2秒检查一次
done

# 定义路径变量（方便后续修改）
MODPATH="/data/adb/modules/anti_lock_module"  # 模块安装路径（必须与实际一致）
LOG_FILE="$MODPATH/logs/protection.log"       # 日志文件路径
DANGER_FILES="$MODPATH/config/danger_files.txt"  # 危险文件列表
DANGER_CMDS="$MODPATH/config/danger_commands.txt"# 危险命令列表
WHITELIST="$MODPATH/config/whitelist.txt"     # 白名单路径
INOTIFY="$MODPATH/bin/inotifywait"            # 文件监控工具路径

# 日志函数：在日志中记录信息，带时间戳
log() {
    # date +'%Y-%m-%d %H:%M:%S' 生成当前时间，格式如2023-10-01 12:34:56
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $1" >> "$LOG_FILE"
}

# 初始化日志（记录模块启动信息）
log "=== 防锁机模块启动成功 ==="
log "模块安装路径: $MODPATH"

# 检查关键文件是否存在（如果特征库缺失，模块无法工作）
if [ ! -f "$DANGER_FILES" ] || [ ! -f "$DANGER_CMDS" ]; then
    log "❌ 错误：危险文件列表或命令列表缺失，模块停止运行"
    exit 1  # 退出脚本
fi

# 发送通知函数：通过系统广播发送通知（需配合通知接收器，如模块APP）
send_notification() {
    # am broadcast：发送系统广播
    # -a com.antilockscreen.NOTIFY：自定义广播动作（可被APP接收）
    # --es message "$1"：传递字符串参数（通知内容）
    # --ei priority 2：设置通知优先级（2为高优先级）
    am broadcast -a com.antilockscreen.NOTIFY \
        --es message "$1" \
        --ei priority 2
    log "📢 已发送通知：$1"  # 同时记录到日志
}

# 1. 文件监控函数：使用inotifywait监控危险文件的创建/修改/删除
monitor_files() {
    log "🔍 开始监控危险文件..."
    
    # 循环读取danger_files.txt中的每一行（监控目标）
    while IFS= read -r path; do
        # 跳过空行（IFS=确保空行被正确处理）
        [ -z "$path" ] && continue
        # 跳过注释行（以#开头的行）
        [ "${path:0:1}" = "#" ] && continue
        
        # 检查监控目标是否存在（不存在则跳过）
        if [ -e "$path" ]; then
            log "✅ 开始监控：$path"
            
            # inotifywait参数说明：
            # -m：持续监控（不退出）
            # -r：递归监控子目录
            # -e create,modify,delete：监控创建、修改、删除事件
            # "$path"：监控的目标路径
            # 管道后的while循环处理监控到的事件
            $INOTIFY -m -r -e create,modify,delete "$path" | while read -r dir event file; do
                full_path="$dir$file"  # 拼接完整路径（dir是目录，file是文件名）
                
                # 检查是否在白名单（白名单中的文件不拦截）
                if grep -qxF "$full_path" "$WHITELIST"; then
                    continue  # 跳过白名单文件
                fi
                
                # 检测到危险文件操作，记录日志并通知
                log "⚠️ 检测到危险文件操作：$event $full_path"
                send_notification "拦截危险文件操作：$event $full_path"
                
                # 如果是文件，尝试删除（防止恶意文件生效）
                if [ -f "$full_path" ]; then
                    rm -f "$full_path"  # -f强制删除，忽略不存在的文件
                    if [ $? -eq 0 ]; then  # $?是上一条命令的返回值（0表示成功）
                        log "✅ 已删除恶意文件：$full_path"
                    else
                        log "❌ 无法删除恶意文件：$full_path"
                    fi
                fi
                
                # 终止操作该文件的进程（通过文件名模糊匹配）
                pkill -f "$full_path" 2>/dev/null  # 2>/dev/null忽略错误输出
                if [ $? -eq 0 ]; then
                    log "✅ 已终止操作$full_path的进程"
                fi
            done &  # &表示后台运行该监控任务
        else
            log "⚠️ 监控目标不存在：$path（可能已被删除或路径错误）"
        fi
    done < "$DANGER_FILES"  # 从danger_files.txt读取监控目标
}

# 2. 命令监控函数：扫描进程中的危险命令
monitor_commands() {
    log "🔍 开始监控危险命令..."
    
    # 无限循环（持续监控）
    while true; do
        # ps -A -o cmd=：列出所有进程的命令行（-o cmd=表示只显示命令，不带标题）
        ps -A -o cmd= | while read -r cmd; do
            [ -z "$cmd" ] && continue  # 跳过空行
            
            # 检查命令是否在白名单（白名单命令不拦截）
            if echo "$cmd" | grep -q -f "$WHITELIST"; then
                continue  # 跳过白名单命令
            fi
            
            # 检查命令是否匹配危险命令特征（danger_commands.txt中的内容）
            if echo "$cmd" | grep -q -f "$DANGER_CMDS"; then
                log "⚠️ 检测到危险命令执行：$cmd"
                send_notification "拦截危险命令：$cmd"
                
                # 查找危险命令对应的进程ID（PID）
                # ps -A | grep "$cmd"：找到包含该命令的进程
                # awk '{print $2}'：提取第二列（PID）
                # head -n 1：只取第一个结果
                pid=$(ps -A | grep "$cmd" | awk '{print $2}' | head -n 1)
                
                # 如果找到PID，终止进程（kill -9强制杀死）
                if [ -n "$pid" ]; then  # -n表示变量非空
                    kill -9 "$pid"
                    if [ $? -eq 0 ]; then
                        log "✅ 已终止危险进程（PID：$pid）"
                    else
                        log "❌ 无法终止危险进程（PID：$pid）"
                    fi
                fi
            fi
        done
        
        sleep 1  # 每1秒扫描一次（可调整，值越小越实时，但耗电）
    done &  # 后台运行该监控任务
}

# 启动监控功能
monitor_files  # 启动文件监控
monitor_commands  # 启动命令监控

# 保持脚本运行（防止被系统的进程管理杀死）
while true; do
    sleep 3600  # 每小时循环一次（不消耗资源）
done