// 断点（04 §7）：< 800 移动三步流；800–1199 两栏；≥1200 三栏。
// 顶层函数便于测试（MobileFlow/DesktopShell 由 main 的 LayoutBuilder 分发）。

bool isMobileWidth(double width) => width < 800;

bool isCompactDesktop(double width) => width >= 800 && width < 1200;

bool isFullDesktop(double width) => width >= 1200;
