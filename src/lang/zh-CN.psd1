# 简体中文
@{
    AppName  = '下载整理器'

    Folders  = @{
        firmware      = '固件'
        executables   = '可执行文件'
        unversioned   = '_其他'
        images        = '图片'
        productPhotos = '产品图库'
        documents     = '文档'
        spreadsheets  = '电子表格'
        presentations = '演示文稿'
        archives      = '压缩文件'
        installers    = '安装程序'
        videos        = '视频'
        audio         = '音频'
        emails        = '邮件'
        cad           = 'CAD 与 3D'
        code          = '代码'
        otherTypes    = '其他'
        noExtension   = '无扩展名'
    }

    Messages = @{
        Started           = '已启动。正在监视 {0}'
        Moved             = '{0}  ->  {1}'
        PreviewHeader     = '预览模式：不会移动任何文件。'
        PreviewMove       = '[预览] {0}  ->  {1}'
        Duplicate         = '与 {0} 重复，已移至回收站：{1}'
        Error             = '处理 {0} 时出错：{1}'
        InstallDone       = '下载整理器已安装并正在运行。'
        InstallAppPath    = '程序：{0}'
        InstallConfigPath = '设置：{0}'
        InstallLogPath    = '日志：{0}'
        InstallAutostart  = '每次登录 Windows 时都会自动启动。'
        UninstallDone     = '下载整理器已停止，并已从开机启动中移除。'
        UninstallKept     = '已整理的文件夹、设置和日志均已保留。'
        UninstallRemoved  = '程序、设置和日志已删除。已整理的文件夹均已保留。'
    }
}
